const {chromium}=require('playwright');const O=(process.env.OUT||'/tmp/')+'tn_';
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--autoplay-policy=no-user-gesture-required']});
const errs=[];const p=await (await b.newContext({viewport:{width:420,height:200},hasTouch:true,isMobile:true})).newPage();p.on('pageerror',e=>errs.push(e.message+' '+(e.stack||'').split('\n')[1]));
await p.goto('http://localhost:8791/test.html');await p.evaluate(()=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'mid',q:'med',wx:'clear',ts:1}));localStorage.setItem('tn_save3',JSON.stringify({money:90000,min:12*60,story:0,owned:['kiri','hazer']}))});await p.reload();
await p.waitForFunction(()=>!document.getElementById('tap').hidden,null,{timeout:300000});await p.screenshot({path:O+'tap.png'});
await p.tap('#tap');await p.waitForTimeout(6000);await p.screenshot({path:O+'intro.png'});console.log('intro',await p.evaluate(()=>!!__d.INTRO()),'mus',await p.evaluate(()=>__d.MUS.step));
await p.evaluate(()=>document.getElementById('skip').click());await p.waitForTimeout(1500);await p.screenshot({path:O+'menu.png'});
await p.tap('#mPlay');await p.waitForTimeout(2000);
const W=ms=>p.waitForTimeout(ms);
const skipCut=()=>p.evaluate(()=>{for(let i=0;i<20&&__d.CUT();i++)document.getElementById('skip').click()});
// first story via real interaction (cutscene)
await p.evaluate(()=>{__d.P.x=__d.FR.x+2;__d.P.z=__d.FR.z+1});await W(600);await p.evaluate(()=>{const it=__d.nearInteract();it&&it.fn()});await W(3500);await p.screenshot({path:O+'cut.png'});await skipCut();await W(800);
async function finish(label){const t0=Date.now();
  while(Date.now()-t0<300000){const st=await p.evaluate(()=>{const M=__d.M();if(!M)return null;const P=__d.P;
      const tp=(x,z)=>{if(P.car){P.car.x=x;P.car.z=z;P.car.vx=P.car.vz=0;P.car.speed=0}else{P.x=x;P.z=z}};
      if(M.kind==='seq'||M.kind==='race'){const pt=M.pts[M.i];if((pt.hideF||M.nodmg||M.taxi||pt.pax)&&!P.car){const c=M.car||__d.giveNear('kiri');__d.enter(c)}if(M.foot&&P.car){P.car=null}tp(pt.p[0],pt.p[1]);return M.kind+' '+M.i+'/'+M.pts.length}
      if(M.kind==='collect'){const it=M.items.find(i=>!i.got);if(it)tp(it.x,it.z);return 'collect'}
      if(M.kind==='chase'){const c=M.target;tp(c.x+3,c.z+3);return 'chase '+M.catchT.toFixed(1)}
      if(M.kind==='escape'){__d.S().stars=0;return 'escape'}
      if(M.kind==='flight'){let c=P.car;if(!c||c.m.type!=='plane'){c=__d.cars.find(c=>c.m.type==='plane'&&!c.ang);__d.enter(c)}const pt=M.pts[M.i];c.x=pt.p[0];c.z=pt.p[1];c.y=pt.y;return 'flight '+M.i}
      if(M.kind==='land'){const c=P.car;c.y=0;c.spd=5;c.z=__d.AF.rz;c.x=-60;return 'land'}
      return M.kind});
    if(st===null)break;await W(1200);await skipCut()}
  const r=await p.evaluate(()=>[__d.S().story,__d.M()?__d.M().kind:null,JSON.stringify(__d.S().cs)]);console.log(label,'->',JSON.stringify(r));await skipCut();await W(500)}
for(let k=0;k<11;k++){await p.evaluate(k=>{if(__d.P.car&&__d.P.car.m.type==='plane'){__d.act()}__d.startStory(k)},k);await W(500);await finish('story '+k)}
for(const k of['ken','hassan','yuki'])for(let i=0;i<2;i++){await p.evaluate(([k,i])=>__d.startDef(__d.CST[k][i],{cs:k}),[k,i]);await W(500);await finish(k+' '+i)}
await p.evaluate(()=>{const s=__d.SIDEJOBS.find(s=>s.t==='زبون تاكسي');for(let i=0;i<40;i++){__d.setM(null);__d.startSide();if(__d.M().taxi)break}});await finish('taxi');
await p.evaluate(()=>{__d.setM(null);__d.startSide()});await finish('side');
await p.evaluate(()=>{__d.S().story=0;__d.dialCode('01')});await W(800);console.log('cheat01',await p.evaluate(()=>[__d.S().story,JSON.stringify(__d.S().cs),__d.S().owned.join(',')]));
await p.evaluate(()=>{if(__d.P.car)__d.act()});await W(1500);await p.evaluate(()=>__d.cycleChar());await W(2500);await p.screenshot({path:O+'switch.png'});console.log('char',await p.evaluate(()=>__d.S().char));
await p.evaluate(()=>__d.enterInt('home',{x:__d.HOME.x,z:__d.HOME.z}));await W(6000);await p.screenshot({path:O+'home.png'});
console.log(errs.slice(0,20).join('\n')||'no errors');await b.close()})();
