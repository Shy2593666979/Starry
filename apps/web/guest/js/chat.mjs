const $ = selector => document.querySelector(selector)
const input = $('#draft'), log = $('#messages'), notice = $('#notice')
const portrait = $('#portrait'), emoji = $('#emoji'), mic = $('#mic')
const token = location.hash.slice(1), key = 'xingyu.guest.' + token
const ttl = 30 * 86400000
let state = {lines:[],summary:'',start:0}, busy = false, ready = false, voiceMode = false
let lastTime = 0

async function api(path, body) {
  const headers = {'X-Guest':token}
  if (body) headers['Content-Type'] = body instanceof Blob ? 'audio/wav' : 'application/json'
  const response = await fetch('../guest/' + path, {
    method: body ? 'POST':'GET', headers, body, cache:'no-store', credentials:'omit'
  })
  if (response.status === 404) throw Error('分享链接已失效')
  if (response.status === 429) throw Error('消息太快啦，请稍后再试')
  if (!response.ok) throw Error(path === 'voice'?'没听清，请再说一次或打字':'连接失败，请稍后重试')
  return (await response.json()).data
}

function line(role, text, at, clip) {
  if (at && at-lastTime > 300000) {
    const stamp = document.createElement('time')
    stamp.textContent = new Date(at).toLocaleString('zh-CN',{month:'numeric',day:'numeric',hour:'2-digit',minute:'2-digit'})
    log.append(stamp)
  }
  if (at) lastTime = at
  const row = document.createElement('article')
  row.className = role
  if (role === 'assistant') {
    const img = new Image()
    img.src = portrait.src
    img.alt = ''
    row.append(img)
  }
  const bubble = document.createElement('p')
  if (clip) voiceBar(bubble, clip, text)
  else richText(bubble, text)
  row.append(bubble)
  log.append(row)
  log.scrollTop = log.scrollHeight
  return row
}

const catalog = new Map(), hold = $('#hold'), panel = $('#record'), review = $('#review')
let selected = '全部', caret
function art(tag) {
  const item = catalog.get(tag), img = new Image()
  img.className = 'face'
  img.alt = tag
  img.src = 'assets/emoji/'+item.id+'.webp'
  img.draggable = false
  return img
}
function richText(el, text) {
  for(const part of text.split(/(\[表情：[^\]\n]{1,30}\])/g))
    if(part) el.append(catalog.has(part) ? art(part) : part)
}
function plain(node) {
  if(node.nodeType === 3) return node.data
  if(node.nodeName === 'IMG') return node.alt
  if(node.nodeName === 'BR') return '\n'
  return Array.from(node.childNodes,plain).join('')
}
function resize(){
  $('#send').hidden = voiceMode || !plain(input).trim()
  if(!plain(input).trim() && input.innerHTML==='<br>') input.replaceChildren()
}
function setupTabs(){
  for(const name of new Set(['全部','最近',...Array.from(catalog.values(),v=>v.category)])){
    const b = document.createElement('button')
    b.textContent = name
    b.onclick = () => drawGrid(name)
    $('#emoji nav').append(b)
  }
}
function drawGrid(name){
  selected = name
  for(const b of $('#emoji nav').children) b.setAttribute('aria-pressed',b.textContent===name)
  const grid = $('#grid')
  grid.replaceChildren()
  const tags = name==='最近' ? state.recent||[] : [...catalog.keys()]
  for(const tag of tags){
    const item=catalog.get(tag)
    if(!item) continue
    if(name!=='最近' && name!=='全部' && item.category!==name) continue
    const b=document.createElement('button')
    b.title=item.label
    b.setAttribute('aria-label',item.label)
    const img=art(tag)
    img.loading='lazy'
    b.append(img)
    b.onclick=()=>insert(art(tag))
    grid.append(b)
  }
  if(!grid.childElementCount) grid.textContent='发送过的表情会出现在这里'
  grid.scrollTop=0
}
function rememberCaret(){
  const sel=getSelection()
  if(sel.rangeCount && input.contains(sel.anchorNode) && input.contains(sel.focusNode))
    caret=sel.getRangeAt(0).cloneRange()
}
document.addEventListener('selectionchange',rememberCaret)
function insert(node){
  if(busy || !ready) return
  if(!caret || !input.contains(caret.commonAncestorContainer)){
    caret=document.createRange()
    caret.selectNodeContents(input)
    caret.collapse(false)
  }
  if(plain(input).length+plain(node).length>1000) return
  caret.deleteContents()
  caret.insertNode(node)
  caret.setStartAfter(node)
  caret.collapse(true)
  if(document.activeElement===input){
    getSelection().removeAllRanges()
    getSelection().addRange(caret)
  }
  resize()
  input.scrollTop=input.scrollHeight
}
$('#erase').onclick=()=>{
  if(busy)return
  const r=caret && input.contains(caret.commonAncestorContainer)?caret:document.createRange()
  if(r!==caret){r.selectNodeContents(input);r.collapse(false)}
  if(!r.collapsed) r.deleteContents()
  else {
    const before=r.cloneRange()
    before.setStart(input,0)
    const tokens=plain(before.cloneContents()).match(/\[表情：[^\]\n]{1,30}\]|[\s\S]/gu)||[]
    if(!tokens.length)return
    const after=r.cloneRange()
    after.setEnd(input,input.childNodes.length)
    const suffix=plain(after.cloneContents())
    tokens.pop()
    input.replaceChildren()
    richText(input,tokens.join(''))
    r.setStart(input,input.childNodes.length)
    r.collapse(true)
    richText(input,suffix)
  }
  caret=r
  resize()
}
input.oninput=resize
input.onfocus=()=>emoji.hidden=true
input.onpaste=e=>{e.preventDefault();rememberCaret();insert(document.createTextNode(e.clipboardData.getData('text/plain')))}
input.ondrop=e=>e.preventDefault()
input.onkeydown=e=>{
  if(e.key==='Enter' && !e.shiftKey && !e.isComposing){
    e.preventDefault()
    sendDraft()
  }
}
log.onclick=()=>{emoji.hidden=true;input.blur()}
$('#smile').onclick=()=>{
  if(!ready || busy)return
  rememberCaret()
  input.blur()
  if(voiceMode) toggleVoice()
  emoji.hidden=!emoji.hidden
  if(!emoji.hidden) drawGrid(selected)
  log.scrollTop=log.scrollHeight
}
function toggleVoice(){
  voiceMode=!voiceMode
  emoji.hidden=true
  input.hidden=voiceMode
  hold.hidden=!voiceMode
  mic.setAttribute('aria-label',voiceMode?'键盘输入':'语音输入')
  mic.innerHTML=voiceMode?'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6"><rect x="1" y="5" width="22" height="15" rx="4"/><path d="M5 9h14M5 12.5h14" stroke-dasharray="2 2"/><path d="M7 16h10"/></svg>':'<img src="assets/icons/mic.png" alt="">'
  resize()
}
mic.onclick=()=>{
  if(!ready || busy)return
  toggleVoice()
  if(!voiceMode)input.focus()
}
function sendDraft(){
  const text=plain(input).trim()
  if(!ready || busy || !text || voiceMode)return
  if(text.length>1000){notice.textContent='消息最多 1000 字';return}
  input.replaceChildren()
  caret=null
  resize()
  send(text)
}
$('form').onsubmit=e=>{e.preventDefault();sendDraft()}

async function send(text,audio,seconds){
  if(state.updated && Date.now()-state.updated>=ttl)return location.reload()
  busy=true
  emoji.hidden=true
  notice.textContent=''
  input.contentEditable='false'
  const at=Date.now(), previous=lastTime
  const clip=audio?{id:key+':'+at,seconds}:null
  if(clip) clips.set(clip.id,audio)
  const sent=line('user',text,at,clip)
  const pending=line('assistant','•••')
  pending.lastChild.className='pending'
  try{
    if(audio)text=(await api('voice',audio)).text
    const start=Math.max(state.start,state.lines.length-20)
    const history=state.lines.slice(start).map(({role,content})=>({role,content:content.slice(0,1000)}))
    const result=await api('reply',JSON.stringify({text,history,summary:state.summary}))
    state.summary=result.summary
    state.start=start+result.folded
    state.updated=Date.now()
    state.lines.push({role:'user',content:text,at,clip},{role:'assistant',content:result.text,at:state.updated})
    for(const tag of text.match(/\[表情：[^\]\n]{1,30}\]/g)||[])
      if(catalog.has(tag))state.recent=[tag,...(state.recent||[]).filter(t=>t!==tag)].slice(0,30)
    line('assistant',result.text,state.updated)
    try{
      localStorage.setItem(key,JSON.stringify(state))
      if(clip){await audioStore('put',clip.id,audio);clips.delete(clip.id)}
    }catch{notice.textContent='浏览器存储不足，关闭后部分消息可能无法恢复'}
  }catch(error){
    sent.remove()
    lastTime=previous
    if(pending.previousSibling?.tagName==='TIME')pending.previousSibling.remove()
    notice.textContent=error.message
    if(clip){
      clips.delete(clip.id)
      const retry=document.createElement('button')
      retry.textContent='重试'
      retry.onclick=()=>{if(!busy)send('',audio,seconds)}
      notice.append(retry)
    }else{
      if(voiceMode)toggleVoice()
      richText(input,text)
      resize()
    }
  }finally{
    pending.remove()
    input.contentEditable='true'
    busy=false
  }
}


// Convert browser-specific recordings to 16 kHz mono PCM for the app's ASR service.
async function wav(blob) {
  const ctx = new OfflineAudioContext(1,1,16000)
  const audio = await ctx.decodeAudioData(await blob.arrayBuffer())
  const samples = audio.getChannelData(0)
  const view = new DataView(new ArrayBuffer(44+samples.length*2))
  const label = (offset,s) => [...s].forEach((c,i)=>view.setUint8(offset+i,c.charCodeAt(0)))
  label(0,'RIFF'); label(8,'WAVEfmt '); label(36,'data')
  for (const [i,v] of [[4,view.byteLength-8],[16,16],[24,16000],[28,32000],[40,view.byteLength-44]]) view.setUint32(i,v,true)
  for (const [i,v] of [[20,1],[22,1],[32,2],[34,16]]) view.setUint16(i,v,true)
  samples.forEach((x,i)=>view.setInt16(44+i*2,Math.max(-1,Math.min(1,x))*32767,true))
  return new Blob([view],{type:'audio/wav'})
}

const clips = new Map()
let dbPromise, playing, capture
async function audioStore(method,id,data){
  dbPromise ||= new Promise((resolve,reject)=>{
    const open=indexedDB.open('xingyu-guest-audio',1)
    open.onupgradeneeded=()=>open.result.createObjectStore('clips')
    open.onsuccess=()=>resolve(open.result)
    open.onerror=()=>reject(open.error)
  })
  const db=await dbPromise
  return new Promise((resolve,reject)=>{
    const tx=db.transaction('clips',method==='get'?'readonly':'readwrite')
    const store=tx.objectStore('clips')
    const request=method==='put'?store.put(data,id):store[method](id)
    tx.oncomplete=()=>resolve(request.result)
    tx.onabort=()=>reject(tx.error)
  })
}
function silence(){
  if(!playing)return
  playing.audio.pause()
  URL.revokeObjectURL(playing.audio.src)
  playing.button.classList.remove('playing')
  playing=null
}
function voiceBar(bubble,clip,text){
  const button=document.createElement('button')
  button.className='bar'
  button.setAttribute('aria-label','播放语音 '+clip.seconds+' 秒')
  button.style.width=Math.min(195,62+clip.seconds*4)+'px'
  button.innerHTML='<span></span><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6"><path d="M5 9Q7.6 12 5 15"/><path d="M10 6Q15 12 10 18"/><path d="M15 3Q23 12 15 21"/></svg>'
  button.firstChild.textContent=clip.seconds+'″'
  button.onclick=async()=>{
    const same=playing?.button===button
    silence()
    if(same||capture)return
    try{
      const blob=clips.get(clip.id)||await audioStore('get',clip.id)
      if(!blob){bubble.textContent=text || '本机录音已失效';return}
      if(capture)return
      silence()
      const audio=new Audio(URL.createObjectURL(blob))
      playing={button,audio}
      button.classList.add('playing')
      audio.onended=()=>{if(playing?.audio===audio)silence()}
      await audio.play()
    }catch{silence();notice.textContent='无法播放该语音'}
  }
  bubble.append(button)
}
const bars=Array.from({length:19},()=>{
  const el=document.createElement('i')
  $('#wave').append(el)
  return el
})
function action(type){
  panel.dataset.action=type
  $('#instruction').textContent={send:'松开发送，上滑可取消或转文字',cancel:'松开将取消录音',text:'松开将转为文字'}[type]
  $('#release').textContent={send:'松开 发送',cancel:'松开 取消',text:'松开 转文字'}[type]
}
function finish(type){
  const c=capture
  if(!c)return
  capture=null
  clearInterval(c.interval)
  clearTimeout(c.timeout)
  c.context?.close().catch(()=>{})
  const elapsed=performance.now()-c.start
  c.type=type
  if(type!=='cancel' && (!c.start || elapsed<500)){
    notice.textContent=c.start?'说话时间太短，请按住再说一次':'授权后请重新按住说话'
    c.type='cancel'
  }
  if(c.type==='cancel'){
    busy=false
    panel.hidden=true
  }else{
    panel.dataset.action='waiting'
    $('#instruction').textContent='正在转文字…'
    if(type==='send')panel.hidden=true
  }
  if(c.recorder?.state==='recording')c.recorder.stop()
  c.stream?.getTracks().forEach(t=>t.stop())
}
async function convert(c){
  if(c.type==='cancel'||!c.type)return
  try{
    const audio=await wav(new Blob(c.chunks,{type:c.recorder.mimeType}))
    if(c.type==='send'){
      await send('',audio,Math.max(1,Math.round((audio.size-44)/32000)))
    }else{
      const result=await api('voice',audio)
      $('#words').value=result.text
      review.showModal()
    }
  }catch(error){
    notice.textContent=error.name==='Error'?error.message:'录音格式不支持，请换系统浏览器试试'
  }finally{
    busy=false
    panel.hidden=true
  }
}
hold.oncontextmenu=e=>e.preventDefault()
hold.onpointerdown=async e=>{
  if(!e.isPrimary||e.button!==0||busy||!ready)return
  if(state.updated && Date.now()-state.updated>=ttl)return location.reload()
  e.preventDefault()
  if(!navigator.mediaDevices?.getUserMedia||!window.MediaRecorder||!window.OfflineAudioContext){
    notice.textContent='此浏览器不支持录音，请使用系统浏览器或键盘输入'
    return
  }
  hold.setPointerCapture(e.pointerId)
  silence()
  busy=true
  notice.textContent=''
  const c=capture={id:e.pointerId,x:e.clientX,chunks:[]}
  for(const bar of bars)bar.style.height='6px'
  panel.hidden=false
  action('send')
  $('#instruction').textContent='正在开启麦克风…'
  try{
    const stream=await navigator.mediaDevices.getUserMedia({audio:true})
    if(capture!==c){stream.getTracks().forEach(t=>t.stop());return}
    c.stream=stream
    const recorder=c.recorder=new MediaRecorder(stream)
    recorder.ondataavailable=e=>{if(e.data.size)c.chunks.push(e.data)}
    recorder.onstop=()=>{
      if(capture===c){
        finish('cancel')
        notice.textContent='录音已中断，请重试'
      }
      convert(c)
    }
    recorder.onerror=()=>{if(capture===c)finish('cancel');notice.textContent='录音中断，请重试'}
    recorder.start()
    c.start=performance.now()
    c.timeout=setTimeout(()=>{if(capture===c)finish(panel.dataset.action)},60000)
    action(panel.dataset.action)
    try{
      const ctx=c.context=new AudioContext()
      const analyser=ctx.createAnalyser()
      analyser.fftSize=256
      ctx.createMediaStreamSource(stream).connect(analyser)
      const data=new Uint8Array(256), levels=bars.map(()=>5)
      c.interval=setInterval(()=>{
        analyser.getByteTimeDomainData(data)
        const peak=data.reduce((p,x)=>Math.max(p,Math.abs(x-128)),0)
        levels.shift()
        levels.push(Math.min(40,5+peak*.9))
        bars.forEach((b,i)=>b.style.height=levels[i]+'px')
      },65)
    }catch{/* Recording still works without an audio analyser. */}
  }catch{
    if(capture===c){
      finish('cancel')
      notice.textContent='无法录音，请检查麦克风权限或使用键盘'
    }
  }
}
function choose(e){
  const dx=e.clientX-capture.x
  return dx<=-72?'cancel':dx>=72?'text':'send'
}
hold.onpointermove=e=>{if(capture?.id===e.pointerId)action(choose(e))}
hold.onpointerup=e=>{if(capture?.id===e.pointerId)finish(choose(e))}
hold.onpointercancel=hold.onlostpointercapture=e=>{if(capture?.id===e.pointerId)finish('cancel')}
function suspend(){silence();finish('cancel')}
window.onpagehide=suspend
document.onvisibilitychange=()=>{if(document.hidden)suspend()}
$('#discard').onclick=()=>review.close()
$('#confirm').onclick=()=>{
  const text=$('#words').value.trim()
  if(!text||busy)return
  review.close()
  send(text)
}


window.onpageshow = e => {if(e.persisted) location.reload()}
window.onhashchange = () => location.reload()
window.visualViewport?.addEventListener('resize',()=>{
  if (visualViewport.scale === 1) {
    $('main').style.height = visualViewport.height+'px'
    log.scrollTop = log.scrollHeight
  }
})

async function openChat() {
  if (!/^[\w-]{43}$/.test(token)) throw Error('请重新打开完整分享链接')
  const [info, faces] = await Promise.all([api('profile'),fetch('assets/emoji/faces.json').then(r=>r.json()).catch(()=>[])])
  for(const [id,label,category] of faces) catalog.set('[表情：'+label+']',{id,label,category})
  if(faces.length)setupTabs()
  else $('#smile').hidden=true
  $('#name').textContent = info.name
  portrait.src = info.avatar ? 'data:image/png;base64,'+info.avatar : 'assets/avatars/'+info.portrait
  input.dataset.hint = '和'+info.name+'说点什么…'
  notice.textContent = ''
  try {
    const saved = JSON.parse(localStorage.getItem(key))
    if (saved && Date.now()-saved.updated < ttl) state = saved
    else {
      localStorage.removeItem(key)
      for(const m of saved?.lines||[]) if(m.clip) audioStore('delete',m.clip.id).catch(()=>{})
    }
  } catch {notice.textContent='无法读取本机记录'}
  if (!state.lines.length) {
    line('assistant','嗨，我是'+info.name+'。今天想聊点什么？')
    const extra = line('assistant','说说今天的小事也好呀。')
    extra.firstChild.style.visibility = 'hidden'
  }
  for (const m of state.lines) line(m.role,m.content,m.at,m.clip)
  ready = true
  input.contentEditable = 'true'
}
openChat().catch(e=>notice.textContent=e.message)
