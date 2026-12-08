// Update 31 promo (vertical): the new visual effects. Each entry: [seconds, setup() run once, optional second setup()].
module.exports={vertical:true,save:{char:'zigoon',ch2:5},
 chips:[],
 shots:D=>[
 [D[0],`()=>{const D=__d;D.setS({min:18.4*60});D.setWeather('clear');D.W.rain=0;D.W.wet=0;const cx=D.rc(D.SN[0]),cz=D.rc(D.SN[1]);D.P.x=cx;D.P.z=cz;
   window.__shot={cam:(cam,t)=>{const k=t/8;cam.position.set(cx-120+k*60,140-k*60,cz+150-k*80);cam.lookAt(cx+20,0,cz-40);cam.fov=62;cam.updateProjectionMatrix()},
   upd:t=>{ov('تحديث 31','VISUAL UPDATE','مؤثرات جديدة في كل حتة',fade(t,.5,${D[0]}-.4,.5))}}}`],
 [D[1],`()=>{const D=__d;ov('','','',0);D.setS({min:19.2*60});const c=D.giveNear('hazer');c.x=D.rc(1)+20;c.z=D.rc(5)-4.5;c.h=Math.PI/2;c.vx=24;c.vz=0;c.speed=24;D.enter(c);D.TB.gas=1;window.__car=c;
   window.__shot={cam:(cam,t)=>{const c=window.__car;cam.position.set(c.x-9,2.6,c.z+5);cam.lookAt(c.x,.8,c.z);cam.fov=66;cam.updateProjectionMatrix()},
   upd:t=>{const D=__d;const on=(t%2.4)<1.5;D.TB.hb=on?1:0;D.TJ.x=on?(Math.floor(t/2.4)%2?-1:1):0;cap('دخان الكاوتش في الدريفت',fade(t,.4,${D[1]}-.3,.4))}}}`],
 [D[2],`()=>{const D=__d;cap('',0);D.TB.hb=0;D.TJ.x=0;D.TB.gas=0;if(D.P.car)D.act();const x=D.rc(2)+30,z=D.rc(4)-4.5;D.P.x=x-14;D.P.z=z+8;const o=D.giveNear('kiri');o.x=x;o.z=z;o.h=Math.PI/2;o.vx=o.vz=o.speed=0;window.__o=o;window.__b=0;
   window.__shot={cam:(cam,t)=>{cam.position.set(x-13+t*.6,3.2,z+12);cam.lookAt(x,1.6,z);cam.fov=60;cam.updateProjectionMatrix()},
   upd:t=>{const D=__d;if(t>.6&&window.__b===0){D.fxSparks(x-2,.7,z,20);window.__b=1}if(t>1.4&&window.__b===1){D.explodeCar(window.__o);window.__b=2}if(t>3.4&&window.__b===2){D.fxSparks(x+1,.8,z+1,25);window.__b=3}cap('شرار وانفجارات',fade(t,.4,${D[2]}-.3,.4))}}}`],
 [D[3],`()=>{const D=__d;cap('',0);D.setS({min:21.3*60});D.setWeather('rain');D.W.rain=1;D.W.wet=1;const x=D.rc(3),z=D.rc(3)+30;D.P.x=x+2;D.P.z=z;window.__step(30);
   window.__shot={cam:(cam,t)=>{cam.position.set(x+3,1.4,z-t*1.6);cam.lookAt(x-2,2.2,z-30-t*1.6);cam.fov=66;cam.updateProjectionMatrix()},
   upd:t=>{cap('رذاذ المطر على الأرض',fade(t,.4,${D[3]}-.3,.4))}}}`],
 [D[4],`()=>{const D=__d;cap('',0);D.setWeather('clear');D.W.rain=0;D.W.wet=0;D.setS({min:15.5*60});let px=0,pz=0;for(let x=-600;x<600&&!px;x+=8)for(let z=-600;z<600;z+=8)if(D.distOf(x,z)==='park'&&D.distOf(x+30,z+30)==='park'&&D.distOf(x-30,z-30)==='park'){px=x;pz=z;break}
   if(D.P.rag)D.P.rag=null;D.P.x=px;D.P.z=pz;window.__step(150);
   window.__shot={cam:(cam,t)=>{cam.position.set(px+t*.4,1.8,pz+3);cam.lookAt(px-1,6.5,pz-14);cam.fov=66;cam.updateProjectionMatrix()},
   upd:t=>{cap('ورد الساكورا في الحديقة والمعبد',fade(t,.4,${D[4]}-.3,.4))}}}`],
 [D[5],`()=>{const D=__d;cap('',0);D.setS({min:18.6*60});const f=D.FOOD.find(f=>f.kind==='ramen');D.P.x=f.x+6;D.P.z=f.z+6;window.__step(60);
   window.__shot={cam:(cam,t)=>{cam.position.set(f.x+9-t*.3,2.2,f.z+9-t*.3);cam.lookAt(f.x,4,f.z);cam.fov=64;cam.updateProjectionMatrix()},
   upd:t=>{cap('بخار الرامن',fade(t,.4,${D[5]}-.3,.4))}}}`],
 [D[6],`()=>{const D=__d;cap('',0);D.setS({min:20.2*60});const c=D.giveNear('hazer');c.x=D.rc(1)+20;c.z=D.rc(5)-4.5;c.h=Math.PI/2;c.vx=46;c.vz=0;c.speed=46;D.enter(c);D.TB.gas=1;window.__car=c;
   window.__shot={cam:(cam,t)=>{const c=window.__car,fx=Math.sin(c.h),fz=Math.cos(c.h);cam.position.set(c.x-fx*7+fz*1.4,1.9,c.z-fz*7-fx*1.4);cam.lookAt(c.x+fx*8,1,c.z+fz*8);cam.fov=80;cam.updateProjectionMatrix()},
   upd:t=>{cap('خطوط السرعة',fade(t,.4,${D[6]}-.3,.4))}}}`],
 [D[7],`()=>{const D=__d;cap('',0);D.TB.gas=0;if(D.P.car)D.act();D.setS({min:18.7*60});const cx=D.rc(D.SN[0]),cz=D.rc(D.SN[1]);D.P.x=cx;D.P.z=cz;
   window.__shot={cam:(cam,t)=>{cam.position.set(cx+150-t*12,120-t*6,cz-50+t*8);cam.lookAt(cx-30,10,cz-140);cam.fov=62;cam.updateProjectionMatrix()},
   upd:t=>{const bl=Math.max(0,(t-(${D[7]}-1.1))/1);ov('طوكيو نيون','TOKYO · NEON','حمّلها من \\u2066ziadgg.itch.io/tokyoneon\\u2069',Math.min(fade(t,.3,99,.6),1-bl));document.getElementById('c').style.filter='brightness('+(1-bl)+')'}}}`]]};
