// v31 visual effects: tire smoke, exhaust, sparks, explosion, rain splashes, petals, ramen steam, speed lines (screens fx_*.png)
const {chromium}=require('playwright');const O=(process.env.OUT||'/tmp/')+'fx_';
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const errs=[];const p=await (await b.newContext({viewport:{width:640,height:360},hasTouch:true,isMobile:true})).newPage();p.on('pageerror',e=>errs.push(e.message+' '+(e.stack||'').split('\n')[1]));
await p.goto('http://localhost:8791/trailer.html');await p.evaluate(()=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'mid',q:'med',wx:'clear',mus:0,voice:0,vol:0}));localStorage.setItem('tn_save3',JSON.stringify({money:100000,min:19*60,story:11,pro:1,owned:['kiri','hazer']}))});await p.reload();
await p.waitForFunction(()=>!document.getElementById('tap').hidden,null,{timeout:550000});
await p.evaluate(()=>{document.getElementById('tap').hidden=true;document.getElementById('mPlay').click()});await p.waitForTimeout(2500);
await p.evaluate(()=>{window.__vt=performance.now();window.requestAnimationFrame=cb=>{window.__raf=cb;return 1};window.__step=n=>{for(let i=0;i<n;i++){window.__vt+=1000/24;const cb=window.__raf;window.__raf=null;if(cb)cb(window.__vt)}}});
const ev=(f,a)=>p.evaluate(f,a),live=()=>ev(()=>{const F=__d.fxInit();const c=P=>Array.from(P.life).filter(x=>x>0).length;return 'n'+c(F.n)+' a'+c(F.a)});
await ev(()=>window.__step(10));
// 1 drift: tire smoke + exhaust
console.log('drift',await ev(()=>{const D=__d;const c=D.giveNear('hazer');c.x=D.rc(1)+20;c.z=D.rc(5)-4.5;c.h=Math.PI/2;c.vx=22;c.speed=22;D.enter(c);D.TB.gas=1;window.__c=c;for(let i=0;i<30;i++){D.TB.hb=1;D.TJ.x=1;window.__step(1)}return 1}),await live());
await ev(()=>{const c=window.__c;window.__fc=cam=>{cam.position.set(c.x-Math.sin(c.h)*8+2,2.5,c.z-Math.cos(c.h)*8);cam.lookAt(c.x,.8,c.z)};window.__step(1)});await p.screenshot({path:O+'drift.png'});
await ev(()=>{const D=__d;D.TB.hb=0;D.TJ.x=0;D.TB.gas=0;window.__fc=null});
// 2 sparks + explosion
console.log('boom',await ev(()=>{const D=__d,c=window.__c;D.fxSparks(c.x+3,.7,c.z,20);D.act();window.__step(5);const o=D.cars.find(q=>q.ai&&!q.wreck&&Math.hypot(q.x-D.P.x,q.z-D.P.z)<60)||c;D.explodeCar(o);window.__o=o;window.__step(4);return o.wreck}),await live());
await ev(()=>{const o=window.__o;window.__fc=cam=>{cam.position.set(o.x+12,4,o.z+12);cam.lookAt(o.x,2,o.z)};window.__step(1)});await p.screenshot({path:O+'boom.png'});
// 3 rain splashes
await ev(()=>{const D=__d;window.__fc=null;D.setWeather('rain');D.W.rain=1;D.W.wet=1;window.__step(30)});console.log('rain',await live());await p.screenshot({path:O+'rain.png'});
// 4 petals in the park
await ev(()=>{const D=__d;D.setWeather('clear');D.W.rain=0;D.setS({min:14*60});let px=0,pz=0;for(let x=-600;x<600&&!px;x+=8)for(let z=-600;z<600;z+=8)if(D.distOf(x,z)==='park'&&D.distOf(x+30,z+30)==='park'&&D.distOf(x-30,z-30)==='park'){px=x;pz=z;break}if(D.P.rag)D.P.rag=null;D.P.x=px;D.P.z=pz;window.__fc=cam=>{cam.position.set(D.P.x,2,D.P.z+3);cam.lookAt(D.P.x,6,D.P.z-14)};window.__step(150)});console.log('park',await ev(()=>__d.distOf(__d.P.x,__d.P.z)),await live());await p.screenshot({path:O+'petals.png'});
// 5 ramen steam
await ev(()=>{const D=__d;const f=D.FOOD.find(f=>f.kind==='ramen');D.P.x=f.x+6;D.P.z=f.z+6;window.__f=f;window.__fc=cam=>{cam.position.set(f.x+9,2.2,f.z+9);cam.lookAt(f.x,4,f.z)};window.__step(70)});console.log('steam',await live());await p.screenshot({path:O+'steam.png'});
// 6 speed lines
console.log('speed',await ev(()=>{const D=__d;window.__fc=null;const c=D.giveNear('hazer');c.x=D.rc(1)+20;c.z=D.rc(5)-4.5;c.h=Math.PI/2;c.vx=55;c.speed=55;D.enter(c);D.TB.gas=1;window.__step(3);return document.getElementById('spdL').style.opacity+' vig '+getComputedStyle(document.getElementById('vigL')).display}));await p.screenshot({path:O+'speed.png'});
console.log(errs.slice(0,8).join('\n')||'no errors');await b.close()})();
