const {chromium}=require('playwright');const O=(process.env.OUT||'/tmp/')+'tn_';
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const errs=[];const p=await (await b.newContext({viewport:{width:640,height:360},hasTouch:true,isMobile:true})).newPage();p.on('pageerror',e=>errs.push(e.message+' '+(e.stack||'').split('\n')[1]));
await p.goto('http://localhost:8791/test.html');await p.evaluate(()=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'mid',q:'med',wx:'clear',ts:1}));localStorage.setItem('tn_save3',JSON.stringify({money:100000,min:20*60,day:6,story:11,ch2:5,pro:1,owned:['kiri','hazer'],dg:'2026-1-1',dgs:3}))});await p.reload();
await p.waitForFunction(()=>!document.getElementById('tap').hidden,null,{timeout:500000});
await p.evaluate(()=>{document.getElementById('tap').hidden=true;document.getElementById('mPlay').click()});
const W=ms=>p.waitForTimeout(ms);
const skipCut=()=>p.evaluate(()=>{for(let i=0;i<20&&__d.CUT();i++)document.getElementById('skip').click();for(let i=0;i<20&&__d.DLG();i++){const d=document.getElementById('dlg');d.click()}});
await W(9000);
console.log('gift',await p.evaluate(()=>[__d.S().dg,__d.S().dgs,__d.S().money,document.getElementById('m1').textContent].join(' | ')));
console.log('festival (Saturday 20:00->21:00)',await p.evaluate(()=>{__d.S().min=6*1440+20.6*60;return 1}));await W(3000);
console.log('fw',await p.evaluate(()=>[__d.FW.list.length,__d.FW.list.filter(b=>b.on).length,!!__d.FW.show,document.getElementById('m1').textContent].join(' | ')));
await p.evaluate(()=>{const s=__d.S();s.min=6*1440+21.5*60;const P=__d.P,F=__d.FW.show;window.__fc=cam=>{cam.position.set(F.x-110,30,F.z-110);cam.lookAt(F.x,85,F.z)}});await W(2500);await p.screenshot({path:O+'fw.png'});
if(process.env.FWONLY){await W(1500);await p.screenshot({path:O+'fw2.png'});await b.close();return}
await p.evaluate(()=>{window.__fc=null;__d.S().min=6*1440+23*60});await W(1500);console.log('after fest',await p.evaluate(()=>!!__d.FW.show));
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
  const r=await p.evaluate(()=>[__d.S().ch2,__d.M()?__d.M().kind:null,__d.S().money]);console.log(label,'->',JSON.stringify(r));await skipCut();await W(500)}

for(let k=5;k<10;k++){await p.evaluate(()=>{__d.P.x=__d.HOME.x+8;__d.P.z=__d.HOME.z;const it=__d.nearInteract();window.__lbl=it?it.txt:'none';__d.startCh2()});console.log('label',await p.evaluate(()=>window.__lbl));await W(1500);await skipCut();await W(800);
  const kind=await p.evaluate(()=>__d.M()&&__d.M().kind);console.log('ch',k,'kind',kind,await p.evaluate(()=>__d.M()&&__d.M().title));
  if(kind==='combat'){await p.evaluate(()=>__d.endMission(true));await W(800)}else await finish('ch3 '+k);
  await W(2500);if(k===9){await W(1500);console.log('wedding fw',await p.evaluate(()=>[!!__d.FW.show,__d.FW.list.filter(b=>b.on).length].join(' ')));await p.screenshot({path:O+'wed.png'})}await skipCut();await W(1500)}
console.log('final ch2',await p.evaluate(()=>__d.S().ch2+' msg '+document.getElementById('m1').textContent));
console.log(errs.slice(0,8).join('\n')||'no errors');await b.close()})();
