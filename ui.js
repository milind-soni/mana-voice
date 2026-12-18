const $=id=>document.getElementById(id)
const record=$('record'),file=$('file'),play=$('play'),out=$('out'),copy=$('copy')
const tabs=[...document.querySelectorAll('[data-key]')]
let key='rich',data,flags=[],face='',url='',stream,recorder,timer
let draft={rich:'',raw:'',emphasis:''},busy=false
const edited=new Set()
function info(message){$('status').textContent=message}
function release(){play.pause();play.removeAttribute('src');play.hidden=true;if(url)URL.revokeObjectURL(url);url=''}
function lock(on,active=false){
  busy=on
  for(const b of document.querySelectorAll('button'))b.disabled=on
  record.disabled=on&&!active
  record.classList.toggle('active',active)
  record.textContent=active?'Stop':'Record'
  out.readOnly=on
  copy.disabled=on||!out.value
}
function select(next){
  key=next
  for(const b of tabs)b.setAttribute('aria-pressed',b.dataset.key===key)
  out.value=draft[key];copy.disabled=busy||!out.value
  copy.textContent='Copy'
}
for(const b of tabs)b.onclick=()=>select(b.dataset.key)
out.oninput=()=>{draft[key]=out.value;edited.add(key);copy.disabled=!out.value;copy.textContent='Copy'}
copy.onclick=async()=>{
  try{await navigator.clipboard.writeText(out.value);copy.textContent='Copied';setTimeout(()=>copy.textContent='Copy',1300)}
  catch{out.select();info('Press ⌘C to copy')}
}
function refresh(){
  const text=data.words.map(([word],i)=>flags[i]?word.toUpperCase():word).join('').trim()
  if(!edited.has('emphasis'))draft.emphasis=text
  if(!edited.has('rich'))draft.rich=text+(face?' '+face:'')
  select(key)
  $('choices').hidden=edited.has('rich')||!$('choices').childElementCount
  for(const b of $('choices').querySelectorAll('[data-face]'))b.setAttribute('aria-pressed',b.dataset.face===face)
  $('note').textContent=edited.size?'Edits are kept separately in each view.':'Tap a word to change emphasis or choose a face.'
}
function options(page=0){
  const choices=$('choices')
  choices.replaceChildren()
  const pool=[...(data.matches||[]),...(data.more||[])]
  if(!pool.length)return
  const matches=pool.slice(page*5,page*5+5)
  for(const item of [{face:'',meaning:'No face'},...matches]){
    const b=document.createElement('button')
    b.textContent=item.face||'None'
    b.title=item.meaning
    b.dataset.face=item.face
    b.setAttribute('aria-label',item.meaning+' '+item.face)
    b.onclick=()=>{face=item.face;key='rich';refresh()}
    b.setAttribute('aria-pressed',item.face===face)
    choices.append(b)
  }
  if(pool.length>5){
    const next=document.createElement('button')
    const last=(page+1)*5>=pool.length
    next.id='moreFaces'
    next.textContent=last?'Top five':'More'
    next.title=last?'Return to the first suggestions':'See more expressions'
    next.onclick=()=>{options(last?0:page+1);$('moreFaces').focus({preventScroll:true})}
    choices.append(next)
  }
}
const recentFaces=[]
function pickFace(response){
  if(!response.face)return ''
  const next=response.matches.find(item=>item.close&&!recentFaces.includes(item.face))
  const selected=next?.face||response.face
  recentFaces.unshift(selected)
  recentFaces.length=Math.min(recentFaces.length,2)
  return selected
}
function display(response){
  data=response;edited.clear();draft.raw=data.raw
  flags=data.words.map(w=>w[1]>=.5)
  face=pickFace(data)
  options()
  $('words').replaceChildren()
  data.words.forEach(([word,score],i)=>{
    const b=document.createElement('button')
    b.textContent=word.trim()
    b.title='Stress score '+Math.round(score*100)+'%'
    b.setAttribute('aria-pressed',flags[i])
    b.onclick=()=>{
      if(edited.has('rich')&&edited.has('emphasis')){info('Both drafts edited');return}
      flags[i]=!flags[i]
      b.setAttribute('aria-pressed',flags[i])
      if(key==='raw'||edited.has(key))key=edited.has('rich')?'emphasis':'rich'
      refresh()
    }
    $('words').append(b)
  })
  $('inspect').hidden=false
  refresh()
  $('time').textContent='Speech '+data.asr_ms+' ms · Style '+data.qwen_ms+' ms'
  info(data.error?'Qwen unavailable · Words only':flags.some(Boolean)?'Emphasis detected':'Transcribed')
}
async function analyze(blob){
  lock(true);play.pause();info('Transcribing…')
  try{
    if(blob.size>50000000)throw Error('Choose a clip under 50 MB.')
    const audio=await new OfflineAudioContext(1,16000,16000).decodeAudioData(await blob.arrayBuffer())
    if(audio.duration>21)throw Error('Choose up to 20 seconds.')
    const samples=new Int16Array(audio.length)
    const channels=Array.from({length:audio.numberOfChannels},(_,i)=>audio.getChannelData(i))
    for(let i=0;i<samples.length;i++){
      let value=0
      for(const c of channels)value+=c[i]
      samples[i]=Math.round(Math.max(-1,Math.min(1,value/audio.numberOfChannels))*32767)
    }
    const response=await fetch('/dictate',{method:'POST',headers:{'Content-Type':'application/octet-stream'},body:samples.buffer})
    const result=await response.json()
    if(!response.ok)throw Error(result.error||'Please try again.')
    release();display(result)
    url=URL.createObjectURL(blob);play.src=url;play.hidden=false
  }catch(e){info(e.name==='EncodingError'?'Try WAV, M4A or MP3.':e.message)}
  finally{lock(false)}
}
for(const b of document.querySelectorAll('[data-clip]'))b.onclick=async()=>{
  lock(true);info('Loading clip…')
  try{const res=await fetch('/'+b.dataset.clip+'.wav');if(!res.ok)throw Error();await analyze(await res.blob())}
  catch{lock(false);info('Could not load clip.')}
}

$('upload').onclick=()=>file.click()
file.onchange=()=>{if(file.files.length)analyze(file.files[0]);file.value=''}
let holding=false, stopWhenReady=false
document.addEventListener('keydown',event=>{
  if(event.code!=='Space'||event.repeat||event.metaKey||event.ctrlKey||event.altKey||
     event.target.closest('input,textarea,select,summary,audio,button,a,[contenteditable]')||record.disabled||recorder)return
  event.preventDefault()
  holding=true
  stopWhenReady=false
  record.click()
})
function endHold(){
  if(!holding)return
  holding=false
  if(recorder&&!record.disabled)record.click()
  else if(record.disabled)stopWhenReady=true
}
document.addEventListener('keyup',e=>{if(e.code==='Space')endHold()})
window.addEventListener('blur',endHold)
let ctx,mic
function stopTracks(){
  holding=false;stopWhenReady=false
  clearInterval(timer)
  stream?.getTracks().forEach(t=>t.stop())
  stream=null;recorder=null
  mic?.disconnect();mic=null
  ctx?.close();ctx=null
  $('meter').hidden=true
}
function wave(chunks,rate){
  const n=chunks.reduce((sum,x)=>sum+x.length,0)
  const header=new ArrayBuffer(44),view=new DataView(header)
  const text=(at,s)=>{for(let i=0;i<s.length;i++)view.setUint8(at+i,s.charCodeAt(i))}
  const u32=(at,v)=>view.setUint32(at,v,true),u16=(at,v)=>view.setUint16(at,v,true)
  text(0,'RIFF');u32(4,36+n*2);text(8,'WAVEfmt ');u32(16,16);u16(20,1);u16(22,1)
  u32(24,rate);u32(28,rate*2);u16(32,2);u16(34,16);text(36,'data');u32(40,n*2)
  const values=new Int16Array(n)
  let offset=0
  for(const chunk of chunks){
    for(const v of chunk)values[offset++]=Math.round(Math.max(-1,Math.min(1,v))*32767)
  }
  return new Blob([header,values],{type:'audio/wav'})
}
record.onclick=async()=>{
  if(recorder){
    holding=false
    lock(true)
    clearInterval(timer)
    recorder.stop()
    return
  }
  lock(true);play.pause()
  try{
    ctx=new AudioContext()
    await ctx.resume()
    stream=await navigator.mediaDevices.getUserMedia({audio:{channelCount:1,echoCancellation:false,noiseSuppression:false,autoGainControl:false}})
    const chunks=[]
    let peak=0
    const source=ctx.createMediaStreamSource(stream)
    try{
      await ctx.audioWorklet.addModule('/mic.js')
      mic=new AudioWorkletNode(ctx,'local-mic')
      mic.port.onmessage=({data})=>{
        chunks.push(data)
        for(const v of data)peak=Math.max(peak,Math.abs(v))
      }
      source.connect(mic);mic.connect(ctx.destination)
      recorder={stop(){
        const blob=wave(chunks,ctx.sampleRate)
        stopTracks();analyze(blob)
      }}
      $('meter').hidden=false
    }catch{
      recorder=new MediaRecorder(stream)
      const type=recorder.mimeType
      recorder.ondataavailable=e=>chunks.push(e.data)
      recorder.onstop=()=>{stopTracks();analyze(new Blob(chunks,{type:chunks[0]?.type||type}))}
      recorder.onerror=()=>{recorder.onstop=null;stopTracks();lock(false);info('Recording failed. Try opening a file.')}
      recorder.start()
    }
    if(stopWhenReady){stopWhenReady=false;stopTracks();lock(false);info('Hold Space again to speak.');return}
    lock(true,true);info('Listening · 0s / 20s','( •̀ᴗ•́ )')
    const start=performance.now()
    timer=setInterval(()=>{
      const seconds=Math.floor((performance.now()-start)/1000)
      $('meter').value=Math.max(0,1+Math.log10(peak+.00001)/3)
      peak=0
      if(seconds>=20)record.click()
      else $('status').textContent='Listening · '+seconds+'s / 20s'
    },100)
  }catch(e){
    holding=false;stopWhenReady=false;stopTracks();lock(false)
    info(e.name==='NotAllowedError'?'Allow microphone access or open a file.':'Check your microphone and try again.','(・_・;)')
  }
}
window.addEventListener('pagehide',()=>{if(recorder)recorder.onstop=null;stopTracks();release()})
