const c=document.querySelector('canvas').getContext('2d',{alpha:false})
const ink='#16141a', yellow='#ffca03', white='#fffdf5', red='#fa562f'
const {sin,cos,PI}=Math
const clamp=x=>Math.min(1,Math.max(0,x)),out=x=>1-(1-clamp(x))**4
const spring=x=>1-Math.exp(-7*clamp(x))*cos(clamp(x)*10)
const mod=(x,p)=>((x%p)+p)%p
function box(x,y,w,h,r,color){
 c.fillStyle=color;c.beginPath();c.roundRect(x,y,w,h,r);c.fill()
}
function local(x,y,scale,angle,draw){
 c.save();c.translate(x,y);c.rotate(angle);c.scale(scale,scale);draw();c.restore()
}
function text(s,x,y,size,color=ink,font='heavy',align='center'){
 c.save()
 c.font=(font==='heavy'?'900 '+size+'px "Arial Black",sans-serif':font==='mono'?'bold '+size+'px Menlo,monospace':font==='face'?size+'px "Arial Unicode MS","Hiragino Sans",sans-serif':font==='italic'?'italic '+size+'px Georgia':'bold '+size+'px Arial')
 c.letterSpacing=(font==='heavy'?-size*.068:font==='sans'?-size*.042:font==='mono'?size*.04:0)+'px'
 c.textAlign=align;c.fillStyle=color;c.textBaseline='middle';c.fillText(s,x,y)
 c.restore()
}
function logo(x,y,w,angle=0){
 local(x,y,w/384,angle,()=>c.drawImage(document.querySelector('#brand'),-192,-192,384,384))
}
function specks(x,y,r,t,shade){
 for(let i=0;i<32;i++){
   let a=PI*2*(i/32+.012*cos(i)),z=r*(1+.14*sin(i*17+t*3)),d=15+11*sin(i*15)
   local(x+cos(a)*z,y+sin(a)*z,1,a+t*.28,()=>box(0,0,2*d,d,6,i%3?shade:red))
 }
}
function dots(color){
 c.fillStyle=color
 for(let i=0;i<1920;i+=32)for(let j=0;j<1080;j+=32)c.fillRect(i,j,2,2)
}
function wave(t,x,y,w,h,color,count=55,sample=''){
 const slot=w/count
 for(let i=0;i<count;i++){
    const f=i/count,m=sample?envelope[sample][Math.floor(f*79)]*1.9:.5+.42*sin(i*42+t*12)*cos(i*.7-t*10)
    const height=8+h*m*(.45+.55*sin(f*PI))*(.8+.19*sin(t*10+i))
    box(x-w/2+slot*i,y-height/2,slot*.53,height,slot*.25,sample && f>t?'#b7afa3':color)
 }
}
function cap(label,x,y,width,down=false){
 let top=y+(down?12:0)
 box(x-width/2-4,y-61,width+8,148,31,'#17161a')
 box(x-width/2,y-58,width,140,27,'#a8a49e')
 box(x-width/2,top-58,width,121,27,down?yellow:white)
 text(label,x,top+5,53,ink,'sans')
}
function lockup(t,end){
 let z=spring(t/.6)
 local(960,end?454:470,z*(1+.012*sin(t*5)),0,()=>{
   logo(-370,-8,400,-.1+.055*sin(t*7))
   text('Mana',181,21,265,ink)
 })
 const line=end?'Say it like you mean it.':'Expressive dictation for Mac'
 c.globalAlpha=out((t-.21)/.26)
 text(line,960,757-out((t-.21)/.34)*42,end?95:69,ink,end?'italic':'sans')
 c.globalAlpha=1
}
function paint(t){
 const bg=t<1.5?white:t<4.5?yellow:t<6?white:t<9?ink:t<12?white:t<15?ink:t<17.25?yellow:white
 box(0,0,1920,1080,0,bg)
 const pulse=Math.exp(-mod(t,.375)*12)
 if(t<1.5){
    dots('#e5e2d8')
    text('NORMAL DICTATION',960,292,37,'#68666a','mono')
    const n=Math.floor(clamp((t-.035)/.732)*12)
    local(960,539,1+.03*t,0,()=>{
      box(-668,-142,1336,303,73,'#e6e3db')
      box(-668,-148,1336,290,73,'#cbc8bf')
      box(-665,-145,1330,284,70,'white')
      const content='fix this bug'.slice(0,n)
      text(content,-418,9,160,ink,'sans','left')
      c.save(); c.font='bold 160px Arial';c.letterSpacing='-6.72px'
      if(t<.9||t>1.18)box(-409+c.measureText(content).width,-68,7,160,4,'#3678fc')
      c.restore()
    })
    wave(t,960,820,392,25,'#a8a49e',31)
    if(t>1.32)box(0,1080*(1-clamp((t-1.32)/.18)**3),1920,1080,0,yellow)
 }else if(t<4.5){
    const u=t-1.5, v=out((u-.79)/.43)
    const word=u<.375?'FIX':u<.75?'FIX THIS':'FIX THIS BUG'
    text('MANA   /   CUSTOM EXAMPLE',960,129,32,ink,'mono')
    local(960,520-181*v,1+.094*pulse,-.035*(1-v),()=>{
     text(word,0,0,u<.375?492:u<.75?325:220)
    })
    if(v){
      local(960,748,v,0,()=>{
        text('(╯°□°)╯︵',-156,0,153,ink,'face')
        let q=clamp((u-.98)/.64)
        local(159+228*q,-160*sin(q*PI)+12,1,PI*(1+q),()=>text('┻━┻',0,0,141,ink,'face'))
      })
    }
    if(u>1.53) local(1350,753,spring((u-1.53)/.5),0,()=>specks(0,0,216,u,white))
    if(u>2.76)box(0,0,1920,1080*out((u-2.76)/.26),0,white)
 }else if(t<6){lockup(t-4.49,false)}
 else if(t<9){
    let u=t-6
    text('HOLD TO TALK',960,150,38,yellow,'mono')
    cap('⌃  Control',777,339,340,u<1.12);cap('⌥  Option',1143,339,340,u>.07&&u<1.12)
    if(u<1.12){
      wave((u-.23)/.85,960,631,1060,260,yellow,80,'love')
      c.drawImage(document.querySelector('#pill'),650,829,620,110)
      box(860,844,292,75,0,'#171717');wave(u,1008,884,270,54,white,25)
      box(757,841,101,80,0,'#171717');text('0:00',808,885,33,white,'sans')
    }else{
      local(960,645,spring((u-1.11)/.52),0,()=>{
        box(-713,-122,1426,244,57,'#2d2c30')
        text('I love this.',-245,6,134,white,'sans')
        if(u>1.37)local(356,5,spring((u-1.37)/.48),-.05,()=>text('(♡‿♡)',0,0,147,yellow,'face'))
      })
      text('SAMPLE OUTPUT',960,893,33,white,'mono')
    }
 }else if(t<12){
    let u=t-9
    dots('#e5e2d8')
    text('MODIFIED WHISPER',960,164,36,ink,'mono')
    wave((u-.11)/1.26,960,379,1130,240,ink,80,'wanted')
    const q=out((u-1.4)/.25)
    local(960,652,1+.018*pulse,0,()=>{
      box(-621,78,570*q,21,10,yellow)
      text('I',-693,0,137,ink,'sans')
      text(q?'WANTED':'wanted',-335,0,124,ink,'sans')
      text('the blue one.',404,0,121,ink,'sans')
    })
    text('Capitalizes the words you stress.',960,903,67,ink,'italic')
 }else if(t<15){
    let u=t-12
    let list=['(♡‿♡)','(╥﹏╥)','(◡‿◡)','٩(ˊᗜˋ*)و','(⊙_⊙)','(งツ)ว','(≧▽≦)','(・_・)','(ಠ益ಠ)','(˘ ³˘)','(｡•́︿•̀｡)','(＾▽＾)']
    for(let j=0;j<7;j++)for(let i=-1;i<8;i++){
      let x=i*354+mod(u*(j%2?-110:110),354)
      let y=68+j*157
      text(list[(i+1+j*3+Math.floor(Math.min(.76,u)*12))%list.length],x,y,65,(i+j)%5?'#535154':'#b39225','face')
    }
    local(960,532, .96+.04*out(u/.32),0,()=>{
      box(-757,-245,1514,503,64,ink)
      text('QWEN  /  0.8B  +  LOCAL RANKING',0,-146,36,white,'mono')
      const n=Math.round(out(u/.87)*5000)
      text(n.toLocaleString('en-US')+' kaomojis',0,36,155,yellow)
      text('Matched to your words.',0,174,55,white,'italic')
    })
 }else if(t<17.25){
    let u=t-15
    text('100% local.',480,433,135,ink,'heavy')
    text('On your Mac.',483,590,108,ink,'italic')
    wave(t,464,770,406,85,ink,32)
    local(1432,545,.83+.039*out(u/2)+.075*(1-out(u/.28)),.018-.025*u/2,()=>{
      c.shadowColor='#461f0055';c.shadowBlur=56;c.shadowOffsetY=25
      box(-503,-381,1006,762,38,ink);c.shadowColor='transparent'
      c.beginPath();c.roundRect(-503,-381,1006,762,38);c.clip()
      c.drawImage(document.querySelector('#app'),-503,-391,1006,770)
    })
 }else{
    lockup(t-17.24,true)
    text('EXPRESSIVE DICTATION FOR MAC',960,927,32,'#626167','mono')
 }
}
