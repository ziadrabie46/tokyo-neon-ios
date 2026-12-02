const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const p=await (await b.newContext({viewport:{width:640,height:360}})).newPage();const errs=[];p.on('pageerror',e=>errs.push(e.message+' '+(e.stack||'').split('\n')[1]));
await p.goto('http://localhost:8791/trailer.html');await p.evaluate(()=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'mid',q:'med',wx:'clear',mus:0,voice:0,vol:0}))});await p.reload();
await p.waitForFunction(()=>!document.getElementById('tap').hidden,null,{timeout:550000});await p.evaluate(()=>{document.getElementById('tap').hidden=true;document.getElementById('mPlay').click()});await p.waitForTimeout(1500);
await p.evaluate(()=>{window.__vt=performance.now();window.requestAnimationFrame=cb=>{window.__raf=cb;return 1};window.__step=n=>{for(let i=0;i<n;i++){window.__vt+=1000/24;const cb=window.__raf;window.__raf=null;if(cb)cb(window.__vt)}}});
console.log('pro started',await p.evaluate(()=>!!__d.PRO()));
const shots=[2,8,10.5,14,16.5,19,22,27,33,40,47];let tt=0;
for(const s of shots){await p.evaluate(n=>window.__step(n),Math.round((s-tt)*24));tt=s;try{await p.screenshot({path:`pro_${s}.png`,timeout:90000})}catch(e){console.log('shot fail',s)}console.log(s,await p.evaluate(()=>{const Q=__d.PRO();return Q?('t '+Q.t.toFixed(1)+' sub:'+document.getElementById('sub').textContent.slice(0,40)+' cap:'+document.getElementById('iT1').textContent+' on:'+document.getElementById('introT').className):'ended '+document.body.className}))}
await p.evaluate(()=>window.__step(60));console.log('after',await p.evaluate(()=>({pro:!!__d.PRO(),cls:document.body.className,pg:__d.P.g.visible,pro_s:__d.S().pro})));
console.log(errs.slice(0,10).join('\n')||'no errors');await b.close()})();
