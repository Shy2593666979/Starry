const one = selector => document.querySelector(selector);
const all = selector => [...document.querySelectorAll(selector)];
const menu = one('.menu');
function toggleMenu(open) {
  menu.setAttribute('aria-expanded', String(open));
  one('nav').classList.toggle('open', open);
}
menu.onclick = () => toggleMenu(menu.getAttribute('aria-expanded') !== 'true');
document.addEventListener('click', e => { if (!menu.contains(e.target)) toggleMenu(false); });
document.addEventListener('keydown', e => { if (e.key === 'Escape') toggleMenu(false); });

function select(buttons, index) {
  buttons.forEach((b,i) => b.setAttribute('aria-pressed',String(i === index)));
}

const people = all('[data-who]');
const input = one('#question'), send = one('#send'), thread = one('#thread');
const singleReply = thread.hasAttribute('data-single-reply');
const clearButton = one('#clear');
const greetings = [
  '嗨，我是甜甜。今天有没有一件小事，想找个人说说？',
  '我叫暖暖。慢慢来，想到哪儿就聊到哪儿。',
  '我是一二！今天看到一朵像饭团的云。你呢，有什么小开心？',
  '我是布布，给你留了个靠窗的位置。你慢慢说，我听着呢。'
];
const chats = people.map((button,i) => ({
  name:button.querySelector('b').textContent,
  code:['girlfriend','boyfriend','yier','bubu'][i],
  image:button.querySelector('img')?.src,
  greeting:button.dataset.greeting || greetings[i], lines:[], history:[], draft:'', job:null
}));
let current = chats[0];
const reduced = matchMedia('(prefers-reduced-motion: reduce)');
const pause = ms => new Promise(resolve => setTimeout(resolve,ms));
// Keep the newest bubble in view when a narrow viewport wraps existing text.
let followLatest = true;
thread.addEventListener('scroll', () => {
  followLatest = thread.scrollHeight-thread.scrollTop-thread.clientHeight < 48;
});
new ResizeObserver(() => {
  if (followLatest) thread.scrollTop = thread.scrollHeight;
}).observe(thread);

function controls() {
  const busy = !!current.job;
  send.disabled = !busy && !input.value.trim();
  send.classList.toggle('busy',busy);
  send.setAttribute('aria-label',busy ? '停止回复' : '发送');
  one('.questions').hidden = current.lines.length > 0;
  if (!singleReply) one('#presence').textContent = busy ? '正在输入…' : 'AI 搭子';
  if (clearButton) clearButton.disabled = !busy && !current.lines.length;
}
function resize() {
  input.style.height = 'auto';
  input.style.height = input.scrollHeight+'px';
}
function render() {
  if (singleReply) thread.setAttribute('aria-label', current.name+'的当前回复');
  else one('#who').textContent = current.name;
  one('#announce').textContent = '';
  if (current.image) one('#portrait').src = current.image;
  input.placeholder = '和'+current.name+'说点什么…';
  input.value = current.draft;
  resize();
  controls();
  thread.replaceChildren();
  const visible = singleReply && current.lines.length
    ? current.lines : [{text:current.greeting}, ...current.lines];
  for (const line of visible) {
    const bubble = document.createElement('div');
    bubble.className = 'bubble' + (line.mine ? ' mine' : '');
    bubble.textContent = line.text;
    if (line === current.job?.line) {
      if (!line.text) {
        bubble.classList.add('waiting');
        bubble.append(...[1,2,3].map(()=>document.createElement('i')));
      } else bubble.classList.add('typing');
    }
    thread.append(bubble);
    if (line.retry && line === current.lines.at(-1)) {
      const again = document.createElement('button');
      again.className='retry';
      again.textContent='重新发送 ↻';
      again.onclick=()=>{current.lines.splice(-2); ask(line.retry);};
      thread.append(again);
    }
  }
  thread.scrollTop = thread.scrollHeight;
  followLatest = true;
}
function display(chat,line,text) {
  line.text = text;
  if (chat !== current) return;
  const bubble = thread.lastElementChild;
  bubble.className = 'bubble typing';
  bubble.textContent = text;
  if (followLatest) thread.scrollTop = thread.scrollHeight;
}

async function ask(text) {
  const chat = current;
  if (!text || chat.job) return;
  const controller = new AbortController();
  const line = {text:''};
  const job = {controller,line};
  chat.job = job;
  if (singleReply) chat.lines = [line];
  else chat.lines.push({text,mine:true},line);
  chat.draft = '';
  render();
  if (one('#composer').getBoundingClientRect().bottom + 120 > innerHeight)
    one('.talk').scrollIntoView({block:'center'});
  const timeout = setTimeout(()=>controller.abort('timeout'),45000);
  let response = '', done = false;
  try {
    const res = await fetch('./official/chat',{
      method:'POST', headers:{'Content-Type':'application/json'},signal:controller.signal,
      body:JSON.stringify({person:chat.code,text,history:chat.history})
    });
    if (!res.ok) throw new Error(String(res.status));
    const reader = res.body.pipeThrough(new TextDecoderStream()).getReader();
    let buffer = '';
    while (!done) {
      const chunk = await reader.read();
      if (chunk.done) break;
      buffer += chunk.value;
      const frames = buffer.split('\n');
      buffer = frames.pop();
      for (const row of frames) {
        if (!row) continue;
        const event = JSON.parse(row);
        if (event.error) throw new Error('model');
        if (event.done) { done=true; break; }
        if (!event.delta) continue;
        for (const glyph of event.delta) {
          controller.signal.throwIfAborted();
          response += glyph;
          if (chat === current && !reduced.matches) {
            display(chat,line,response);
            await pause(/[。！？…]/.test(glyph) ? 125 : /[，、]/.test(glyph) ? 70 : 34);
          } else line.text = response;
        }
      }
    }
    controller.signal.throwIfAborted();
    if (!done || !response.trim()) throw new Error('empty');
    chat.history.push({question:text, answer:response});
    chat.history=chat.history.slice(-4);
  } catch(error) {
    if (chat.job !== job) return;
    if (controller.signal.reason === 'stop') line.text=response || '已停止回复';
    else {
      line.text=error.message==='429' ? '消息有点多，稍等一下再聊吧。'
        : '这次没连上，稍后再试一下吧。';
    }
    line.retry = text;
  } finally {
    clearTimeout(timeout);
    if (chat.job === job) {
      chat.job=null;
      if (chat === current) {
        render();
        one('#announce').textContent=chat.name+'：'+line.text;
      }
    }
  }
}
people.forEach((button,i)=>button.onclick=()=>{
  current=chats[i];
  select(people,i);
  render();
  if (one('#composer').getBoundingClientRect().bottom > innerHeight)
    (button.closest('.console') || one('.talk')).scrollIntoView({
      block:button.closest('.console') ? 'start' : 'center'
    });
});
if (clearButton) clearButton.onclick=()=>{
  current.job?.controller.abort('clear');
  current.job=null;
  current.lines=[];
  current.history=[];
  current.draft='';
  one('#announce').textContent='';
  render();
};
input.oninput=()=>{current.draft=input.value; resize(); controls();};
input.onkeydown=e=>{
  if(e.key==='Enter' && !e.shiftKey && !e.isComposing && e.keyCode!==229){
    e.preventDefault();
    if(!current.job) one('#composer').requestSubmit();
  }
};
one('#composer').onsubmit=e=>{
  e.preventDefault();
  if (current.job) current.job.controller.abort('stop');
  else ask(input.value.trim());
};
all('.questions button').forEach(button=>button.onclick=()=>ask(button.textContent));
render();

const screens = all('[data-screen]');
screens.forEach((b,i) => b.onclick = () => {
  select(screens,i);
  one('#screen').src = 'assets/' + b.dataset.screen;
  one('#screen').alt = ['单聊界面','群聊界面','社区搭子列表'][i];
});
const dialog = one('dialog');
all('[data-image]').forEach(b => b.onclick = () => {
  const media = document.createElement('img');
  media.src = 'assets/' + b.dataset.image;
  media.alt = b.dataset.label || b.querySelector('b').textContent;
  one('#caption').textContent = media.alt + ' · 应用界面预览';
  one('#media').replaceChildren(media);
  dialog.showModal();
});
one('.close').onclick = () => dialog.close();
dialog.onclick = e => { if (e.target === dialog) dialog.close(); };
dialog.onclose = () => one('#media').replaceChildren();

async function configureDownload() {
  if (location.protocol !== 'file:' && location.hostname !== '127.0.0.1') return;
  if (location.hostname === '127.0.0.1') {
    try {
      const response = await fetch('./official/local.apk/info', {cache:'no-store'});
      if (response.ok) {
        const {filename, size} = await response.json();
        const apk = one('#apk');
        apk.href = './official/local.apk';
        apk.textContent = '下载 Android 版';
        one('#status').textContent = filename+' · '+(size/1048576).toFixed(1)+' MiB';
        return;
      }
    } catch {
      // Fall back to the public release.
    }
  }
  one('#apk').href = 'https://starry.agentchat.cloud/download/android';
}
configureDownload();
if (location.protocol === 'file:') {
  const link = document.createElement('a');
  link.className='btn';
  link.href='http://127.0.0.1:8000/' + (location.pathname.endsWith('v2.html')?'v2.html':'') + '#friends';
  link.textContent='打开星语，开始聊天';
  one('.talk').replaceChildren(link);
}
