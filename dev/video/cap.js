// Records the frames of a promo video from Game/trailer.html (rebuild it with dev/gen_tests.py first).
// usage: node cap.js <shots.js> <workdir>   (env PREV=1 records every 8th frame for a quick look; ONLY=3,4 re-records some shots)
// <workdir>/durs.json holds the length of each shot in seconds (written by make.py from the voice-over).
const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const SH=require(path.resolve(process.argv[2])),WD=path.resolve(process.argv[3])+'/';
const PREV=!!process.env.PREV,ST=PREV?8:1,OUT=WD+(PREV?'prev/':'frames/');fs.mkdirSync(OUT,{recursive:true});
const D_=JSON.parse(fs.readFileSync(WD+'durs.json')),[VW,VH]=SH.vertical?[720,1280]:[1280,720];
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const errs=[];const p=await (await b.newContext({viewport:{width:VW,height:VH}})).newPage();p.on('pageerror',e=>errs.push(e.message));
await p.goto('http://localhost:8791/trailer.html');
await p.evaluate(sv=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'high',q:'high',wx:'clear',mus:0,voice:0,vol:0}));localStorage.setItem('tn_save3',JSON.stringify(sv))},Object.assign({money:250000,min:18.6*60,story:11,pro:1,char:'zigoon',owned:['kiri','hazer','caferacer','plane']},SH.save||{}));await p.reload();
await p.waitForFunction(()=>!document.getElementById('tap').hidden,null,{timeout:600000});
await p.evaluate(()=>{document.getElementById('tap').hidden=true;document.getElementById('mPlay').click();document.body.classList.add('trailer');__d.PF.dyn=1});
await p.waitForTimeout(3000);
await p.addStyleTag({content:`#vBadge{position:fixed;top:${SH.vertical?120:28}px;left:50%;transform:translateX(-50%);z-index:60;direction:rtl;white-space:nowrap;font:800 26px Cairo,sans-serif;color:#fff;background:rgba(40,120,30,.85);border:2px solid #8dff6a;border-radius:40px;padding:10px 30px;opacity:0;box-shadow:0 6px 30px rgba(0,0,0,.5)}
#vChips{position:fixed;right:${SH.vertical?36:60}px;${SH.vertical?'top:13%':'top:50%;transform:translateY(-50%)'};z-index:60;display:flex;flex-direction:column;gap:16px;direction:rtl}
#vChips div{font:800 ${SH.vertical?28:30}px Cairo,sans-serif;color:#fff;background:rgba(8,8,14,.78);border-right:6px solid #ffd23f;border-radius:12px;padding:12px 24px;opacity:0;box-shadow:0 8px 30px rgba(0,0,0,.5)}
#vChips div b{color:#ffd23f;margin-left:12px}${SH.vertical?'#trT b{font-size:84px}#trS{bottom:14%;font-size:32px;padding:0 30px}':''}`});
await p.evaluate(chips=>{const bd=document.createElement('div');bd.id='vBadge';document.body.appendChild(bd);
  const ch=document.createElement('div');ch.id='vChips';ch.innerHTML=(chips||[]).map(c=>'<div><b>'+c[0]+'</b>'+c[1]+'</div>').join('');document.body.appendChild(ch);
  window.__vt=performance.now();window.requestAnimationFrame=cb=>{window.__raf=cb;return 1};
  window.__step=n=>{for(let i=0;i<n;i++){window.__vt+=1000/24;const cb=window.__raf;window.__raf=null;if(cb)cb(window.__vt)}};
  window.ov=(a,b,c,o)=>{document.getElementById('trB').textContent=a||'';document.getElementById('trSm').textContent=b||'';document.getElementById('trI').textContent=c||'';document.getElementById('trT').style.opacity=o};
  window.cap=(t,o)=>{const e=document.getElementById('trS');e.textContent=t||'';e.style.opacity=o};
  window.badge=(t,o)=>{const e=document.getElementById('vBadge');e.textContent=t||'';e.style.opacity=o};
  window.chip=(i,o)=>{const c=document.querySelectorAll('#vChips div');if(i<0){c.forEach(x=>x.style.opacity=o);return}if(c[i])c[i].style.opacity=o};
  window.__fc=cam=>{if(window.__shot&&window.__shot.cam)window.__shot.cam(cam,window.__tl||0)};
  window.sm=(a,b,t)=>{t=Math.max(0,Math.min(1,t));t=t*t*(3-2*t);return a+(b-a)*t};
  window.fade=(t,a,b,d)=>Math.max(0,Math.min(1,Math.min((t-a)/d,(b-t)/d)));},SH.chips);
await p.waitForTimeout(800);
const S=SH.shots(D_);let frame=0;
for(let i=0;i<S.length;i++){const[dur,setup,setup2]=S[i];const n=Math.round(dur*24/ST);
  if(process.env.ONLY&&!process.env.ONLY.split(',').includes(String(i))){frame+=n;continue}
  await p.evaluate(`(${setup})()`);await p.waitForTimeout(/enterInt|exitInt/.test(setup)?2200:300);await p.evaluate(()=>window.__step(3));
  if(setup2){await p.evaluate(`(${setup2})()`);await p.waitForTimeout(200)}
  const st0=Date.now();for(let f=0;f<n;f++){const tl=f*ST/24;await p.evaluate(([tl,st])=>{window.__tl=tl;if(window.__shot&&window.__shot.upd)window.__shot.upd(tl);window.__step(st)},[tl,ST]);
    await p.screenshot({path:OUT+'f'+String(frame).padStart(5,'0')+'.jpg',type:'jpeg',quality:92});frame++}
  console.log('shot',i,'frames',n,'sec/frame',((Date.now()-st0)/n/1000).toFixed(2))}
console.log('total frames',frame,errs.slice(0,10).join('\n')||'no errors');await b.close()})();
