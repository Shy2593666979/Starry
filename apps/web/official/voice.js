(() => {
  const panel = one('#voice'), dial = one('#dial'), mute = one('#mute');
  const status = one('#callState'), subtitle = one('#captionLive');
  const choices = all('#callPeople button');
  const dialLabel=one('#dial span'), portrait=one('.voiceStar');
  const meter=one('#voiceMeter'), brush=meter.getContext('2d');
  let call = null;

  function drawMeter(c) {
    const width=meter.clientWidth, height=meter.clientHeight;
    const ratio=Math.min(2,devicePixelRatio);
    if(meter.width!==Math.round(width*ratio) || meter.height!==Math.round(height*ratio)){
      meter.width=Math.round(width*ratio);
      meter.height=Math.round(height*ratio);
      brush.setTransform(ratio,0,0,ratio,0,0);
    }
    brush.clearRect(0,0,width,height);
    const gap=portrait.offsetWidth/2+8;
    const count=Math.floor((width/2-gap)/6);
    const active=c?.ready && !reduced.matches;
    if(active){
      c.output.getByteFrequencyData(c.outBins);
      c.input.getByteFrequencyData(c.inBins);
    }
    brush.strokeStyle=panel.style.getPropertyValue('--accent');
    brush.lineWidth=2.5;
    brush.lineCap='round';
    for(let i=0;i<count;i++){
      const x=gap+i*6, t=i/count;
      const bin=1+Math.floor(t*36);
      const energy=active ? Math.max(c.outBins[bin],c.muted?0:c.inBins[bin])/255 : 0;
      const idle=c ? .04 : .36*(.55+.45*Math.sin(i*.64))*(.65+.35*Math.cos(i*.32));
      const amp=1+height*.46*(1-t)*(idle+energy);
      brush.globalAlpha=.9*(1-t);
      brush.beginPath();
      for(const sign of [-1,1]){
        brush.moveTo(width/2+sign*x,height/2-amp);
        brush.lineTo(width/2+sign*x,height/2+amp);
      }
      brush.stroke();
    }
  }
  new ResizeObserver(()=>drawMeter(call)).observe(meter);
  function monitor(c){
    if(call!==c) return;
    drawMeter(c);
    if(!reduced.matches) c.frame=requestAnimationFrame(()=>monitor(c));
  }
  function choose(i) {
    if (call) return;
    select(choices, i);
    one('#callName').textContent=chats[i].name;
    dialLabel.textContent='发起通话';
    portrait.dataset.portrait=i;
    panel.style.setProperty('--accent',['#ffbfd5','#ffda9e','#c7baff','#9ee5dd'][i]);
    if(!reduced.matches) portrait.querySelector('.face').animate([{opacity:.35,transform:'scale(.9)'},{opacity:1,transform:'none'}],{duration:260});
    drawMeter(null);
    dial.dataset.index = i;
  }
  choices.forEach((btn,i) => btn.onclick = () => choose(i));
  people.forEach((btn,i) => btn.addEventListener('click', () => choose(i)));
  choose(0);

  function silence(c) {
    for (const node of c.playing) node.stop();
    c.playing.clear();
    c.next = 0;
  }
  function end(c, message) {
    if (call !== c) return;
    call = null;
    cancelAnimationFrame(c.frame);
    clearTimeout(c.timer);
    c.stream?.getTracks().forEach(t => t.stop());
    c.mic?.disconnect();
    c.ws?.close();
    silence(c);
    c.ctx?.close();
    panel.classList.remove('connected','hearing');
    choices.forEach(b => b.disabled = false);
    mute.hidden = true;
    subtitle.textContent = '';
    status.textContent = message;
    choose(+dial.dataset.index);
  }
  function play(c, data) {
    const samples = new Int16Array(data);
    const audio = c.ctx.createBuffer(1, samples.length, 24000);
    const out = audio.getChannelData(0);
    for (let i=0;i<samples.length;i++) out[i]=samples[i]/32768;
    const src=c.ctx.createBufferSource();
    src.buffer=audio;
    src.connect(c.output);
    c.playing.add(src);
    src.onended=()=>{
      c.playing.delete(src);
      if(call===c && !c.playing.size && c.done) listen(c);
    };
    const at=Math.max(c.next,c.ctx.currentTime+.015);
    src.start(at);
    c.next=at+audio.duration;
  }
  function listen(c) {
    status.textContent=c.muted?'麦克风已关闭':'正在听你说话';
    panel.classList.remove('hearing');
  }
  function receive(c, data) {
    if(call!==c) return;
    if(typeof data!=='string') return play(c,data);
    const event=JSON.parse(data);
    switch(event.type) {
      case 'ready':
        clearTimeout(c.timer);
        c.ready=true;
        mute.hidden=false;
        status.textContent='已接通';
        c.ws.send('{"type":"client_audio_ready"}');
        break;
      case 'speech_started':
        silence(c);
        c.reply='';
        subtitle.textContent='';
        status.textContent='正在听你说话';
        panel.classList.add('hearing');
        break;
      case 'speech_stopped':
        status.textContent='正在想…';
        break;
      case 'assistant_speaking':
        c.done=false;
        c.reply='';
        status.textContent=c.name+'正在说话';
        panel.classList.add('hearing');
        break;
      case 'assistant_transcript.delta':
        c.reply+=event.text;
        subtitle.textContent=c.reply;
        break;
      case 'user_transcript.done':
        if (!c.reply) subtitle.textContent=event.text;
        break;
      case 'assistant_transcript.done':
        subtitle.textContent=event.text;
        break;
      case 'response_done':
        c.done=true;
        if(!c.playing.size) listen(c);
        break;
      case 'ended': end(c,'通话结束'); break;
      case 'error': end(c,'语音服务暂时不可用，请稍后重试'); break;
    }
    subtitle.scrollTop=subtitle.scrollHeight;
  }
  dial.onclick=async()=>{
    if(call) return end(call,'已挂断');
    if(!window.isSecureContext || !navigator.mediaDevices?.getUserMedia || !window.AudioWorkletNode || location.protocol==='file:'){
      status.textContent='请使用新版浏览器，通过 HTTPS 或本机预览地址打开。';
      return;
    }
    const role=chats[+dial.dataset.index];
    const c=call={name:role.name,playing:new Set(),next:0,reply:'',muted:false};
    choices.forEach(b=>b.disabled=true);
    panel.classList.add('connected');
    dialLabel.textContent='挂断';
    mute.textContent='静音';
    mute.setAttribute('aria-pressed','false');
    status.textContent='请允许使用麦克风';
    try {
      c.ctx=new AudioContext();
      await c.ctx.resume();
      if(call!==c) return;
      const stream=await navigator.mediaDevices.getUserMedia({
        audio:{channelCount:1,echoCancellation:true,noiseSuppression:true,autoGainControl:true}
      });
      if(call!==c){stream.getTracks().forEach(t=>t.stop());return;}
      c.stream=stream;
      stream.getAudioTracks()[0].onended=()=>end(c,'麦克风已断开');
      status.textContent='正在接通'+role.name+'…';
      c.timer=setTimeout(()=>end(c,'连接超时，请重试'),20000);
      await c.ctx.audioWorklet.addModule('./microphone.js');
      if(call!==c) return;
      const mic=c.mic=new AudioWorkletNode(c.ctx,'starry-mic');
      c.input=c.ctx.createAnalyser();
      c.output=c.ctx.createAnalyser();
      c.input.fftSize=c.output.fftSize=1024;
      c.inBins=new Uint8Array(512);
      c.outBins=new Uint8Array(512);
      c.output.connect(c.ctx.destination);
      c.ctx.createMediaStreamSource(stream).connect(c.input).connect(mic);
      monitor(c);
      mic.connect(c.ctx.destination);
      const url=new URL('./official/voice/'+role.code,location.href);
      url.protocol=location.protocol==='https:'?'wss:':'ws:';
      const ws=c.ws=new WebSocket(url);
      ws.binaryType='arraybuffer';
      const silentFrame=new ArrayBuffer(1600);
      mic.port.onmessage=e=>{
        if(call===c && c.ready && ws.readyState===1 && ws.bufferedAmount<64000) ws.send(c.muted ? silentFrame : e.data);
      };
      ws.onmessage=e=>receive(c,e.data);
      ws.onclose=e=>end(c,e.code===4000?'本次 2 分钟体验已结束':e.code===1013?'线路繁忙，请稍后再试':'通话连接已断开，请重试');
    } catch(e) {
      end(c,e.name==='NotAllowedError'?'未获麦克风权限，请在浏览器中允许后重试':'无法启动通话，请检查麦克风和浏览器');
    }
  };
  mute.onclick=()=>{
    if(!call?.ready) return;
    call.muted=!call.muted;
    call.stream.getAudioTracks()[0].enabled=!call.muted;
    mute.textContent=call.muted?'取消静音':'静音';
    mute.setAttribute('aria-pressed',String(call.muted));
    if(!call.playing.size) listen(call);
  };
  addEventListener('pagehide',()=>{if(call)end(call,'已挂断')});
})();