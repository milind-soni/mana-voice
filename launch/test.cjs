const {chromium}=require('playwright')
const assert=require('node:assert/strict')
const fs=require('node:fs'),http=require('node:http'),path=require('node:path')
const mime={'.css':'text/css','.js':'text/javascript','.mp4':'video/mp4','.mp3':'audio/mpeg','.png':'image/png','.jpg':'image/jpeg','.html':'text/html','.vtt':'text/vtt'}
const server=http.createServer((req,res)=>{
 const name=req.url==='/'?'index.html':path.basename(req.url)
 if(!fs.existsSync('site/'+name)){res.writeHead(404);res.end();return}
 const buf=fs.readFileSync('site/'+name)
 res.writeHead(200,{'Content-Type':mime[path.extname(name)]||'text/plain','Content-Length':buf.length});res.end(buf)
})
server.listen(0,'127.0.0.1',async()=>{
 let browser
 try{
  fs.mkdirSync('work',{recursive:true})
  browser=await chromium.launch({channel:'chrome',headless:true})
  const p=await browser.newPage()
  const errors=[]
  p.on('pageerror',e=>errors.push(e.message))
  p.setDefaultTimeout(4000)
  await p.goto('http://127.0.0.1:'+server.address().port)
  await p.evaluate(()=>document.fonts.ready)
  for(const [width,height] of [[1440,930],[1280,800],[1024,780],[768,1024],[390,844],[320,700]]){
   await p.setViewportSize({width,height})
   await p.waitForTimeout(150)
   await p.screenshot({path:'work/mana-'+width+'.png',fullPage:true})
   assert(await p.evaluate(()=>document.body.scrollWidth<=innerWidth))
   for(let n=1;n<=5;n++){
    await p.keyboard.press(String(n))
    await p.waitForTimeout(75)
    const overflow=await p.evaluate(()=>{
     const r=document.querySelector('#output').getBoundingClientRect(), f=document.querySelector('#face').getBoundingClientRect()
     return r.bottom>document.querySelector('#screen').getBoundingClientRect().bottom-16 || f.right>r.right+8
    })
    if(overflow)console.log('check layout',width,n)
   }
   await p.reload()
  }
  await p.setViewportSize({width:1280,height:840})
  await p.click('.pads [data-preset="1"]')
  await p.waitForFunction(()=>clip&&clip.currentTime>0)
  assert.match(await p.innerText('#output'),/♡‿♡/)
  await p.click('#knob')
  assert.equal((await p.innerText('#output')).trim(),'I love this.')
  await p.keyboard.press('5')
  await p.keyboard.press('ArrowRight')
  assert.match(await p.innerText('#output'),/WANTED/)
  await p.keyboard.press('r')
  assert(await p.innerText('#face'))
  await p.click('[data-open="library"]')
  assert.match(await p.innerText('#count'),/5,000/)
  await p.selectOption('#mood','sad')
  await p.click('#next')
  const choice=await p.locator('#choices button').first().innerText()
  await p.locator('#choices button').first().click()
  assert.equal(await p.innerText('#face'),choice)
  await p.click('[data-open="about"]')
  await p.click('#about .solid')
  await p.waitForFunction(()=>document.querySelector('video').currentTime>.12)
  await p.keyboard.press('Escape')
  await p.waitForFunction(()=>document.querySelector('video').paused)
  assert.deepEqual(errors,[])
  console.log('PASS: six viewports, modes, playback, keyboard, remix, library, about, video, escape')
 }finally{await browser?.close();server.close()}
})
