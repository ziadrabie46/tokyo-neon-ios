const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const p=await (await b.newContext({viewport:{width:400,height:250}})).newPage();const errs=[];p.on('pageerror',e=>errs.push(e.message+' '+(e.stack||'').split('\n')[1]));
await p.goto('http://localhost:8791/trailer.html');await p.evaluate(()=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'mid',q:'med',wx:'clear',mus:0,voice:0,vol:0}));localStorage.setItem('tn_save3',JSON.stringify({money:3000000,min:13*60,story:11,char:'zigoon',wp:{own:{pistol:{mg:15,am:90},bat:{mg:1,am:0}},sl:['pistol','bat'],cur:0}}))});await p.reload();
await p.waitForFunction(()=>!document.getElementById('tap').hidden,null,{timeout:550000});await p.evaluate(()=>{document.getElementById('tap').hidden=true;document.getElementById('mPlay').click()});await p.waitForTimeout(2000);
await p.evaluate(()=>{window.__vt=performance.now();window.requestAnimationFrame=cb=>{window.__raf=cb;return 1};window.__step=n=>{for(let i=0;i<n;i++){window.__vt+=1000/24;const cb=window.__raf;window.__raf=null;if(cb)cb(window.__vt)}}});
const ev=(f,a)=>p.evaluate(f,a),step=n=>ev(n=>window.__step(n),n);
await p.addStyleTag({content:'.hud,#touch,#map,#bars,#sub,#keys,#msg,#toast,#prompt,#topR,#mini,body>div:not(#fade){visibility:hidden!important}canvas{visibility:visible!important}'});
const ks=await ev(()=>{const D=__d;const all=[...Object.entries(D.PCH).map(([k,c])=>({k,m:c.model,clips:c.clips,proc:c.proc})),...D.PEDT.filter((t,i,a)=>a.findIndex(q=>q.m===t.m)===i).map(t=>({k:'ped-'+t.m,m:t.m,clips:t.clips,proc:t.proc}))];
 window.__line=all.filter(c=>D.CHT[c.m]).map(c=>({ch:D.makeChar(c.m,c.clips,c.proc),k:c.k}));D.P.g.visible=false;return window.__line.map(o=>o.k)});
await p.setViewportSize({width:360,height:420});
for(let i=0;i<ks.length;i++)for(const mode of['idle','walk'])for(const side of [0,1]){
 await ev(([i,mode,side])=>{const D=__d,cam=D.cam,X0=5000,Z0=5000;window.__line.forEach((o,j)=>{o.ch.g.visible=j===i});const o=window.__line[i];o.ch.g.position.set(X0,0,Z0);o.ch.g.rotation.set(0,0,0);D.setAnim(o.ch,mode);
  for(let f=0;f<17;f++)D.animChar(o.ch,1/24,{h:0,moving:mode==='walk',always:1});o.ch.g.position.set(X0,0,Z0);
  if(side)cam.position.set(X0+3.6,1.1,Z0);else cam.position.set(X0,1.1,Z0+3.6);cam.lookAt(X0,.9,Z0);cam.aspect=360/420;cam.updateProjectionMatrix();D.ren.render(D.scene,cam)},[i,mode,side]);
 await p.screenshot({path:`c_${ks[i]}_${mode}_${side}.png`})}
console.log(ks.join(' '));console.log(errs.slice(0,10).join('\n')||'no errors');await b.close()})();
