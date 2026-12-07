// Renders the game's own music for a video: node music.js <workdir>  (needs Game/trailer.html on :8791)
const {chromium}=require('playwright');const fs=require('fs'),path=require('path');const WD=path.resolve(process.argv[2])+'/';
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:320,height:200}});
const d=JSON.parse(fs.readFileSync(WD+'durs.json'));let t=0;const cuts=[];for(const x of d){t+=x;cuts.push(t)}
await p.goto('http://localhost:8791/trailer.html');await p.evaluate(()=>{localStorage.clear();localStorage.setItem('tn_set',JSON.stringify({dev:'low',q:'med'}))});await p.reload();
await p.waitForFunction(()=>window.__d&&window.__d.renderMusic,null,{timeout:300000});await p.evaluate(()=>{window.requestAnimationFrame=()=>1});await p.waitForTimeout(500);
const b64=await p.evaluate(([T,c])=>__d.renderMusic(T+.6,c,0),[t,cuts.slice(0,-1)]);fs.writeFileSync(WD+'music.wav',Buffer.from(b64,'base64'));console.log('music',t.toFixed(1)+'s');await b.close()})();
