(() => {
  const $ = s => document.querySelector(s);
  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  const stars = $('#stars'), dust = $('#dust'), phrase = $('#phrase');
  const field = stars.getContext('2d'), ctx = dust.getContext('2d');
  const sentences = ['愿意听你说话','记得你的小习惯','陪你度过漫漫长夜','与你分享好心情','陪你下一盘五子棋','在等你回家'];
  let active = 0, particles = [], lights = [], visible = true, animation = 0;
  let start = performance.now(), changed = false, w, h, sw, sh;
  const random = Math.random;
  function size(canvas, context, width, height) {
    const dpr = Math.min(devicePixelRatio, 2);
    canvas.width = Math.round(width*dpr);
    canvas.height = Math.round(height*dpr);
    context.setTransform(dpr,0,0,dpr,0,0);
  }
  function layout() {
    sw=stars.clientWidth; sh=stars.clientHeight;
    size(stars,field,sw,sh);
    lights = Array.from({length:Math.floor(sw*sh/1250)},()=>({
      x:random()*sw, y:random()*sh, r:.25+random()**4*1.3,
      t:random()*Math.PI*2, speed:.25+random()*.9
    }));
    const font = parseFloat(getComputedStyle(phrase).fontSize);
    w=Math.min(innerWidth,Math.round(font*12)); h=Math.round(font*3);
    dust.style.width=w+'px'; dust.style.height=h+'px';
    size(dust,ctx,w,h);
    sky(0);
  }
  function sky(t) {
    field.clearRect(0,0,sw,sh);
    for(const s of lights) {
      const x=s.x+5*Math.sin(s.t+t*.09), y=s.y+4*Math.cos(s.t+t*.11);
      field.globalAlpha=(.53+.35*Math.sin(t*s.speed+s.t))*(Math.abs(x/sw-.5)<.24?.52:1);
      field.fillStyle=s.t<2?'#a3baff':'#fffafa';
      field.beginPath();field.arc(x,y,s.r,0,Math.PI*2);field.fill();
      if(s.r>1.46) {
        field.fillRect(x-.4,y-5,.8,10);field.fillRect(x-4,y-.45,8,.9);
        const g=field.createRadialGradient(x,y,0,x,y,11);
        g.addColorStop(0,'#94bcffc9');g.addColorStop(1,'#789fff00');
        field.fillStyle=g;field.fillRect(x-11,y-11,22,22);
      }
    }
    field.globalAlpha=1;
    if(sw>760){
      // Small hand-placed constellations frame the changing title.
      for(const points of [[[.065,.32],[.12,.28],[.16,.31],[.19,.23],[.24,.21]],[[.76,.34],[.81,.27],[.85,.29],[.91,.21],[.93,.26]]]){
        field.beginPath();
        for(const [x,y] of points) field.lineTo(sw*x,sh*y);
        field.strokeStyle='#b4cbff36';field.lineWidth=.8;field.stroke();
        for(const [x,y] of points){
          field.fillStyle='#e0e9ff';field.globalAlpha=.72+.25*Math.sin(t+30*x);
          field.beginPath();field.arc(sw*x,sh*y,1.8,0,Math.PI*2);field.fill();
        }
      }
      field.globalAlpha=1;
    }
    for(const [x,y,phase] of [[.22,.24,0],[.89,.29,3.6],[.49,.13,6.2]]) {
      const f=((t+phase)%9)/1.9;
      if (f>1) continue;
      field.save();field.translate(sw*x-f*155,sh*y+f*86);field.rotate(-.51);
      field.globalAlpha=Math.sin(Math.PI*f)*.74;
      const g=field.createLinearGradient(0,0,145,0);
      g.addColorStop(0,'white');g.addColorStop(1,'#9fbaff00');
      field.fillStyle=g;field.fillRect(0,0,145,1.3);field.restore();
    }
  }
  // Sample the actual Chinese glyphs offscreen so the text stays selectable.
  function sample(text) {
    const mask=document.createElement('canvas');
    mask.width=w; mask.height=h;
    const c=mask.getContext('2d'), css=getComputedStyle(phrase);
    c.font=css.fontWeight+' '+css.fontSize+' '+css.fontFamily;
    c.textAlign='center';c.textBaseline='middle';c.letterSpacing=css.letterSpacing;
    c.fillText(text,w/2,h/2);
    const data=c.getImageData(0,0,w,h).data, points=[];
    for(let y=0;y<h;y+=3) for(let x=0;x<w;x+=3) {
      if(data[(y*w+x)*4+3]>100) points.push([x,y,(random()-.5)*150,(random()-.5)*105,random()*1.7+.7]);
    }
    return points;
  }
  function grain(f) {
    ctx.clearRect(0,0,w,h);
    ctx.globalAlpha=(1-f)*.92;
    for(const [x,y,dx,dy,r] of particles) {
      ctx.fillStyle=x/w<.4?'#a6ceff':x/w>.6?'#ffdad4':'#d8bcff';
      ctx.fillRect(x+dx*f,y+dy*f,r,r);
    }
  }
  let last=0;
  function tick(now) {
    if (!visible || reduce.matches || document.hidden) { animation=0; return; }
    animation=requestAnimationFrame(tick);
    if(now-last<32) return;
    last=now;
    sky(now/1000);
    const age=now-start;
    if(age<3300) return;
    if(!particles.length) {
      particles=sample(phrase.textContent);
      phrase.style.opacity=0;
    }
    if(age<3850) grain((age-3300)/550);
    else {
      if(!changed) {
        active=(active+1)%sentences.length;
        phrase.textContent=sentences[active];
        particles=sample(phrase.textContent);changed=true;
      }
      grain(Math.max(0,(4400-age)/550));
      if(age>4030) phrase.style.opacity=1;
      if(age>=4400) {
        ctx.clearRect(0,0,w,h);
        start=now;particles=[];changed=false;
      }
    }
  }
  function resume() {
    if(reduce.matches || !visible || document.hidden) {
      cancelAnimationFrame(animation);animation=0;particles=[];changed=false;
      phrase.style.opacity=1;ctx.clearRect(0,0,w,h);sky(0);
    } else if(!animation) {start=performance.now();animation=requestAnimationFrame(tick);}
  }
  layout();
  new ResizeObserver(layout).observe(stars);
  new IntersectionObserver(([entry])=>{visible=entry.isIntersecting;resume()}).observe($('.universe'));
  document.addEventListener('visibilitychange',resume);
  reduce.addEventListener('change',resume);

  const prompts=[
    ['今天有点累了','周末去哪儿玩？','我有个好消息！'],
    ['陪我聊一会儿','有件事想不通','给我一点鼓励'],
    ['交换小开心吧','今天的云像什么？','讲个小故事'],
    ['背包里装了啥？','想听个冷笑话','一起发会儿呆吧']
  ];
  const stage=$('.universe');
  document.querySelectorAll('[data-who]').forEach((button,i)=>{
    button.addEventListener('click',()=>{
      document.querySelectorAll('.questions button').forEach((chip,j)=>{
        chip.textContent=prompts[i][j];
      });
      stage.dataset.active=i;
      if(!reduce.matches) {
        $('.aurora').animate([{opacity:.2},{opacity:1}],{duration:550});
        $('#thread').animate([{opacity:.1,transform:'translateY(6px)'},{opacity:1,transform:'none'}],{duration:320});
      }
    });
  });
  // Use section coordinates so the plane follows the page during scrolling.
  const sendButton=$('#send');
  if(sendButton) new MutationObserver(()=>{
    if(reduce.matches || !sendButton.classList.contains('busy')) return;
    const face=$('.portraits [aria-pressed=true] .face');
    const origin=stage.getBoundingClientRect();
    const start=sendButton.getBoundingClientRect(), end=face.getBoundingClientRect();
    const x=start.left+start.width/2, y=start.top+start.height/2;
    const dx=end.left+end.width/2-x, dy=end.top+end.height/2-y;
    const plane=sendButton.querySelector('svg').cloneNode(true);
    plane.classList.add('letter');
    plane.setAttribute('aria-hidden','true');
    plane.style.left=(x-origin.left-12)+'px';
    plane.style.top=(y-origin.top-12)+'px';
    stage.append(plane);
    const flight=plane.animate(Array.from({length:31},(_,index)=>{
      const t=index/30;
      return {transform:'translate('+(dx*t*t)+'px,'+(dy*t*(2-t))+'px) rotate('+(-45-84*t)+'deg) scale('+(1-.55*t)+')',
              opacity:Math.min(1,t*7,(1-t)*6)};
    }),{duration:740,easing:'ease-in-out'});
    flight.onfinish=()=>plane.remove();
  }).observe(sendButton,{attributes:true,attributeFilter:['class']});

  const header=$('header'), links=[...document.querySelectorAll('nav a')];
  const targets=links.map(a=>$(a.hash));
  function scrollState(){
    header.classList.toggle('scrolled',scrollY>30);
    const current=targets.findLastIndex(section=>section.getBoundingClientRect().top<innerHeight*.4);
    links.forEach((a,i)=>a.classList.toggle('active',current===i));
  }
  addEventListener('scroll',scrollState,{passive:true});scrollState();
  const enter=new IntersectionObserver(entries=>{
    for(const e of entries) if(e.isIntersecting) {
      if(!reduce.matches) e.target.animate([{opacity:.3,transform:'translateY(28px)'},{opacity:1,transform:'none'}],{duration:700,easing:'ease-out'});
      enter.unobserve(e.target);
    }
  },{threshold:.1});
  document.querySelectorAll('.story,.sound,.night-games,.make,#faq').forEach(el=>enter.observe(el));
})();
