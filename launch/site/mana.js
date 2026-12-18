const $=selector=>document.querySelector(selector)
const all=selector=>[...document.querySelectorAll(selector)]
const samples=[
 ['fix this bug','FIX THIS BUG','(╯°□°)╯︵ ┻━┻','angry',null],
 ['I love this.','I love this.','(♡‿♡)','love','love'],
 ["I can't believe it, we won.","I can't believe it, we won.",'٩(ˊᗜˋ*)و','celebrate','won'],
 ["I can't believe it, we lost him.","I can't believe it, we lost him.",'༼ ༎ຶ ෴ ༎ຶ ༽','sad','lost'],
 ['I wanted the blue one.','I WANTED the blue one.','','annoyed','wanted']
]
const modes=['Plain','Emphasis','Mana']
const names={angry:'Angry',love:'Love',celebrate:'Celebration',sad:'Sadness',joy:'Joy',hype:'Hype',annoyed:'Annoyed',surprise:'Surprise',amused:'Amused',nervous:'Nervous',pleading:'Pleading',relief:'Relief'}
let active=0,mode=2,custom=null,sound=true,ctx,clip,animation,copyTimer
const dial=$('#knob'), output=$('#output'),statusLine=$('#status')
for(let i=0;i<35;i++){
 const bar=document.createElement('i')
 bar.style.setProperty('--h',Math.round(4+16*Math.abs(Math.cos(i*3.53)*Math.sin(i*.95)))+'px')
 bar.style.setProperty('--delay',(-i*.06)+'s')
 $('#wave').append(bar)
}
for(let i=-10;i<=10;i++){
 const tick=document.createElement('i')
 tick.style.setProperty('--angle',i*12+'deg')
 if(i%10===0)tick.className='major'
 $('#ticks').append(tick)
}
function beep(freq,duration=.08,delay=0){
 if(!sound||!window.AudioContext)return
 ctx??=new AudioContext()
 if(ctx.state==='suspended')ctx.resume()
 const start=ctx.currentTime+delay,osc=ctx.createOscillator(),volume=ctx.createGain()
 osc.type='triangle'
 osc.frequency.setValueAtTime(freq,start)
 osc.frequency.exponentialRampToValueAtTime(freq*.65,start+duration)
 volume.gain.setValueAtTime(.001,start)
 volume.gain.exponentialRampToValueAtTime(.14,start+.005)
 volume.gain.exponentialRampToValueAtTime(.001,start+duration)
 osc.connect(volume).connect(ctx.destination);osc.start(start);osc.stop(start+duration)
}
function draw(){
 const [plain,emphasis,face]=samples[active]
 const words=mode?emphasis:plain
 const icon=mode===2?(custom??face):''
 $('#words').textContent=words
 $('#face').textContent=icon
 output.classList.toggle('long',words.length+icon.length>30)
 output.classList.remove('play');void output.offsetWidth;output.classList.add('play')
 statusLine.textContent=mode===2&&custom!==null?'Custom remix':active===0?'Custom example':'Sample output'
 dial.style.setProperty('--angle',(mode-1)*120+'deg')
 dial.setAttribute('aria-valuenow',mode)
 dial.setAttribute('aria-valuetext',modes[mode])
 all('[data-mode]').forEach(b=>b.setAttribute('aria-pressed',Number(b.dataset.mode)===mode))
 all('.pads [data-preset]').forEach(b=>b.setAttribute('aria-pressed',Number(b.dataset.preset)===active))
 $('#copy span').textContent='Copy'
}
function stop(){
 clearTimeout(animation)
 if(clip){clip.pause();clip=null}
 $('#wave').classList.remove('live')
}
function animate(ms){
 clearTimeout(animation)
 $('#wave').classList.add('live')
 animation=setTimeout(()=>$('#wave').classList.remove('live'),ms)
}
function flash(b){
 b.classList.add('pressed');setTimeout(()=>b.classList.remove('pressed'),126)
}
function play(n){
 stop();active=n;custom=null;draw()
 flash($('.pads [data-preset="'+n+'"]'))
 const file=samples[n][4]
 beep(220+n*40)
 animate(file?1900:780)
 if(!sound)return
 if(file){
   const audio=new Audio(file+'.mp3');clip=audio
   audio.onended=()=>{if(clip===audio)stop()}
   audio.play().catch(()=>{if(clip===audio)statusLine.textContent='Audio unavailable'})
 }else{
   ;[196,247,330,440,87].forEach((f,i)=>beep(f,.18,i*.085))
 }
}
function turn(n){
 const next=Math.max(0,Math.min(2,n))
 if(next===mode)return
 mode=next;beep(305+mode*95);draw();animate(300)
}
function remix(face){
 stop()
 mode=2;custom=face;draw();flash($('#mix'));animate(520)
 beep(520);beep(780,.15,.068)
}
function randomFace(){
 const choices=faces[samples[active][3]].filter(f=>f!==$('#face').textContent)
 remix(choices[Math.floor(Math.random()*choices.length)])
}
all('[data-preset]').forEach(b=>b.onclick=()=>play(+b.dataset.preset))
all('[data-mode]').forEach(b=>b.onclick=()=>turn(+b.dataset.mode))
$('#mix').onclick=randomFace
$('#sound').onclick=()=>{
 sound=!sound
 $('#sound').setAttribute('aria-pressed',sound)
 stop()
 if(sound)beep(590)
}
let drag=null
dial.onpointerdown=e=>{
 if(e.button!==0)return
 dial.setPointerCapture(e.pointerId)
 drag={x:e.clientX,y:e.clientY,mode,moved:false}
}
dial.onpointermove=e=>{
 if(!drag)return
 const delta=e.clientX-drag.x+drag.y-e.clientY
 if(Math.abs(delta)>6)drag.moved=true
 if(drag.moved)turn(drag.mode+Math.round(delta/35))
}
dial.onpointerup=e=>{if(drag&&!drag.moved)turn((mode+1)%3);drag=null}
dial.onlostpointercapture=()=>drag=null
dial.onclick=e=>{if(e.detail===0)turn((mode+1)%3)}
dial.onkeydown=e=>{
 const v={ArrowLeft:mode-1,ArrowDown:mode-1,ArrowUp:mode+1,ArrowRight:mode+1,Home:0,End:2}[e.key]
 if(v!==undefined){e.preventDefault();turn(v)}
}
document.addEventListener('keydown',e=>{
 if(e.altKey||e.metaKey||e.ctrlKey||e.repeat||$('dialog[open]'))return
 if(/^[1-5]$/.test(e.key))play(+e.key-1)
 if(e.key.toLowerCase()==='r')randomFace()
})
$('#copy').onclick=async()=>{
 clearTimeout(copyTimer)
 try{
   await navigator.clipboard.writeText(output.textContent.trim())
   $('#copy span').textContent='Copied';statusLine.textContent='Copied'
 }catch{
   const r=document.createRange()
   r.selectNodeContents(output);const s=getSelection();s.removeAllRanges();s.addRange(r)
   statusLine.textContent='Selected · copy text'
 }
 copyTimer=setTimeout(()=>draw(),2100)
}
const moods=$('#mood')
moods.add(new Option('All moods','all'))
for(const key of Object.keys(faces))moods.add(new Option(names[key],key))
let page=0
function library(){
 const set=moods.value==='all'?Object.values(faces).flat():faces[moods.value]
 const pages=Math.ceil(set.length/12)
 page=(page+pages)%pages
 $('#count').textContent=(page*12+1)+'–'+Math.min(page*12+12,set.length)+' of '+set.length.toLocaleString('en-US')
 $('#choices').replaceChildren(...set.slice(page*12,page*12+12).map(face=>{
   const btn=document.createElement('button')
   btn.textContent=face
   if([...face].length>12)btn.style.fontSize='13px'
   btn.onclick=()=>{$('#library').close();remix(face)}
   return btn
 }))
}
moods.onchange=()=>{page=0;library()}
$('#prev').onclick=()=>{page--;library()}
$('#next').onclick=()=>{page++;library()}
const video=$('video')
all('[data-open]').forEach(button=>button.onclick=()=>{
 stop()
 $('dialog[open]')?.close()
 const name=button.dataset.open
 if(name==='library'){page=0;moods.value='all';library()}
 $('#'+name).showModal()
 if(name==='film'){video.currentTime=0;video.muted=!sound;video.play().catch(()=>{})}
})
$('#film').onclose=()=>video.pause()
all('dialog').forEach(d=>{
 d.querySelector('.close').onclick=()=>d.close()
 d.onclick=e=>{
   const b=d.getBoundingClientRect()
   if(e.target===d&&(e.clientX<b.left||e.clientX>b.right||e.clientY<b.top||e.clientY>b.bottom))d.close()
 }
})
draw()
