const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const p=await (await b.newContext({viewport:{width:640,height:360}})).newPage();const errs=[];p.on('pageerror',e=>errs.push(e.message+' '+(e.stack||'').split('\n')[1]));p.on('console',m=>{if(m.type()==='error'||m.type()==='warning')errs.push('console '+m.text())});
await p.goto('http://localhost:8791/index.html');await p.evaluate(()=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'mid',q:'med',wx:'clear',mus:0,voice:0,vol:0}))});await p.reload();
const t0=Date.now();
// mimic user: wait for tap screen, tap, then skip fast
await p.waitForFunction(()=>!document.getElementById('tap').hidden,null,{timeout:550000});console.log('tap shown after',(Date.now()-t0)/1000);
await p.click('#tap');await p.waitForTimeout(1500);
console.log('state',await p.evaluate(()=>({cls:document.body.className,skip:getComputedStyle(document.getElementById('skip')).display})));
await p.click('#skip');const t1=Date.now();
for(let i=0;i<8;i++){await p.waitForTimeout(1500);console.log((Date.now()-t1)/1000,await p.evaluate(()=>({cls:document.body.className,menu:!document.getElementById('menu').hidden,fade:document.getElementById('fade').className,load:document.getElementById('load')?getComputedStyle(document.getElementById('load')).display:'-'})))}
await p.screenshot({path:'skip1.png'});
await p.click('#mPlay');await p.waitForTimeout(6000);await p.screenshot({path:'skip2.png'});console.log('pro',await p.evaluate(()=>document.body.className));await p.click('#skip');await p.waitForTimeout(3000);await p.screenshot({path:'skip3.png'});
console.log(await p.evaluate(()=>({cls:document.body.className})));
console.log(errs.slice(0,15).join('\n')||'no errors');await b.close()})();
