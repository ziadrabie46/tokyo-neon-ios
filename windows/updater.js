// In-game updates: changed game files from the gh-pages branch are downloaded into userData/upd/game and served
// instead of the packaged ones. An update that never reaches the menu twice in a row is removed; a newer app wins.
const fs=require('fs'),path=require('path'),crypto=require('crypto');
const NATIVE=2,BASE=process.env.TN_UPD_BASE||'https://raw.githubusercontent.com/ziadrabie46/tokyo-neon-ios/gh-pages/';
module.exports=function(userData,bundledRoot){
  const dir=path.join(userData,'upd'),game=path.join(dir,'game'),stage=path.join(dir,'stage'),stateF=path.join(dir,'state.json');
  const rj=f=>{try{return JSON.parse(fs.readFileSync(f,'utf8'))}catch(e){return null}};
  const bundled=()=>rj(path.join(bundledRoot,'manifest.json'))||{},current=()=>rj(path.join(game,'manifest.json'))||bundled();
  const st=()=>rj(stateF)||{fails:0},setSt=o=>{fs.mkdirSync(dir,{recursive:true});fs.writeFileSync(stateF,JSON.stringify(o))};
  let remote=null,busy=false;
  function boot(){if(!fs.existsSync(game))return;const ob=(rj(path.join(game,'manifest.json'))||{}).build||0,bb=bundled().build||0,f=st().fails||0;
    if(ob<=bb||f>=2){fs.rmSync(game,{recursive:true,force:true});setSt({fails:0})}else setSt({fails:f+1})}
  // path of a downloaded file for this url path, or null
  function resolve(rel){if(!fs.existsSync(game))return null;const f=path.join(game,path.normalize(rel));if(!f.startsWith(game+path.sep))return null;return fs.existsSync(f)&&fs.statSync(f).isFile()?f:null}
  function plan(r){const rf=r.files||{},bf=bundled().files||{},isUpd=fs.existsSync(path.join(game,'manifest.json')),cf=isUpd?(current().files||{}):{};const dl=[],keep=[];
    for(const k in rf){const h=rf[k].h;if(bf[k]&&bf[k].h===h)continue;if(cf[k]&&cf[k].h===h&&fs.existsSync(path.join(game,k))){keep.push(k);continue}dl.push(k)}return{dl,keep}}
  async function get(u){const r=await fetch(u,{cache:'no-store'});if(!r.ok)throw new Error('HTTP '+r.status);return Buffer.from(await r.arrayBuffer())}
  async function check(send){if(busy)return;try{const r=JSON.parse((await get(BASE+'manifest.json?t='+Date.now())).toString('utf8'));remote=r;const c=current();
      const size=plan(r).dl.reduce((a,k)=>a+(r.files[k].s||0),0);
      send({t:'info',cur:c.build||0,build:r.build||0,name:r.name||'',store:(r.minNative||1)>NATIVE,avail:(r.build||0)>(c.build||0),size})}catch(e){send({t:'err',e:String(e)})}}
  async function start(send){const r=remote;if(busy||!r||(r.minNative||1)>NATIVE)return;busy=true;
    try{const{dl,keep}=plan(r);fs.rmSync(stage,{recursive:true,force:true});fs.mkdirSync(stage,{recursive:true});
      for(const k of keep){const to=path.join(stage,k);fs.mkdirSync(path.dirname(to),{recursive:true});fs.copyFileSync(path.join(game,k),to)}
      const total=Math.max(1,dl.reduce((a,k)=>a+(r.files[k].s||0),0));let done=0;
      for(const k of dl){const h=r.files[k].h,b=await get(BASE+k.split('/').map(encodeURIComponent).join('/')+'?v='+h);
        if(crypto.createHash('sha1').update(b).digest('hex')!==h)throw new Error('bad file '+k);
        const to=path.join(stage,k);fs.mkdirSync(path.dirname(to),{recursive:true});fs.writeFileSync(to,b);done+=b.length;send({t:'prog',p:Math.min(1,done/total)})}
      fs.writeFileSync(path.join(stage,'manifest.json'),JSON.stringify(r));fs.rmSync(game,{recursive:true,force:true});fs.renameSync(stage,game);setSt({fails:0});
      send({t:'done',build:r.build||0})}
    catch(e){fs.rmSync(stage,{recursive:true,force:true});send({t:'err',e:String(e)})}finally{busy=false}}
  return{boot,resolve,check,start,ok:()=>setSt({fails:0})}};
