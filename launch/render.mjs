import {createRequire} from "node:module"
import {spawn} from "node:child_process"
import {once} from "node:events"
import fs from "node:fs"
const {chromium}=createRequire(import.meta.url)("playwright")
const browser=await chromium.launch({channel:"chrome",headless:true})
try {
 const p=await browser.newPage()
 p.on('pageerror',console.error)
 const html=fs.readFileSync('film.html','utf8')
   .replace(/src="([^"]+\.png)"/g,(_,f)=>'src="data:image/png;base64,'+fs.readFileSync(f).toString('base64')+'"')
   .replace(/<script src="([^"]+)"><\/script>/g,(_,f)=>'<script>'+fs.readFileSync(f,'utf8')+'</script>')
 await p.setContent(html)
 await p.evaluate(()=>Promise.all([...document.images].map(i=>i.decode())))
 const sample=process.argv.includes("--sample")
 const ff=sample?null:spawn('ffmpeg',['-v','error','-y','-f','image2pipe','-vcodec','mjpeg','-r','30','-i','-','-i','work/score.wav','-map','0:v','-map','1:a','-c:v','libx264','-crf','16','-preset','fast','-pix_fmt','yuv420p','-color_primaries','bt709','-colorspace','bt709','-color_trc','bt709','-vf','scale=in_range=pc:out_range=tv:out_color_matrix=bt709','-c:a','aac','-b:a','224k','-movflags','+faststart','-metadata','title=Mana — Say it like you mean it','-metadata','comment=Music: Drum and bass by bertsz (CC0). Custom example and synthetic sample audio.','site/mana.mp4'],{stdio:['pipe','inherit','inherit']})
 const samples=[.95,1.8,2.95,3.9,5.4,6.7,8.2,9.6,11.3,12.35,14,15.9,18.6]
 for(const t of sample?samples:Array.from({length:585},(_,i)=>i/30)){
    const data=await p.evaluate(t=>{paint(t);return document.querySelector('canvas').toDataURL('image/jpeg',.963).split(',')[1]},t)
    const frame=Buffer.from(data,'base64')
    if(sample)fs.writeFileSync('work/f'+String(samples.indexOf(t)).padStart(2,'0')+'.jpg',frame)
    else if(!ff.stdin.write(frame))await once(ff.stdin,'drain')
 }
 if(ff){
   ff.stdin.end()
   if((await once(ff,'close'))[0])throw Error("Encoding failed")
 }
}finally{await browser.close()}
