// Update 30 promo (vertical). Each entry: [seconds, setup() run once, optional second setup()]. window.__shot={cam(cam,t), upd(t)} drives the shot.
module.exports={vertical:true,save:{char:'zigoon',ch2:5},
 chips:[['١','وزّع دعوات الفرح'],['٢','بدلة الفرح والورد'],['٣','استقبل بابا كريم في المطار'],['٤','احمي الفرح من العصابة']],
 shots:D=>[
 [D[0],`()=>{const D=__d;D.setS({min:18.3*60});D.setWeather('clear');D.W.rain=0;D.W.wet=0;const cx=D.rc(D.SN[0]),cz=D.rc(D.SN[1]);D.P.x=cx;D.P.z=cz;
   window.__shot={cam:(cam,t)=>{const k=t/8;cam.position.set(cx-120+k*60,140-k*60,cz+150-k*80);cam.lookAt(cx+20,0,cz-40);cam.fov=62;cam.updateProjectionMatrix()},
   upd:t=>{ov('تحديث 30','UPDATE 30','أكبر تحديث لحد دلوقتي',fade(t,.5,${D[0]}-.4,.5))}}}`],
 [D[1],`()=>{const D=__d;ov('','','',0);D.setS({min:17.6*60});const x=D.TORII[0]+6,z=D.TORII[1]+20;D.FR.x=x+.8;D.FR.z=z;D.P.x=x-.8;D.P.z=z;
   D.cutscene({lines:[['f','هنتجوز بجد؟'],['p','بجد… في المعبد، وطوكيو كلها معزومة.']],A:{ch:D.FR.ch,x:x+.8,z,h:-Math.PI/2},B:{x:x-.8,z,h:Math.PI/2}});
   window.__shot={cam:null,upd:t=>{ov('الفصل التالت','CHAPTER 3','الفرح',fade(t,.4,${D[1]}-.3,.4))}}}`],
 [D[2],`()=>{const D=__d;ov('','','',0);const sk=document.getElementById('skip');for(let i=0;i<6&&D.CUT();i++)sk.click();D.setS({min:18.9*60});D.W.wet=.6;
   const c=D.giveNear('hazer');c.x=D.rc(1)+20;c.z=D.rc(5)-4.5;c.h=Math.PI/2;c.vx=26;c.vz=0;c.speed=26;D.enter(c);D.TB.gas=1;window.__car=c;
   window.__shot={cam:(cam,t)=>{const c=window.__car,fx=Math.sin(c.h),fz=Math.cos(c.h);cam.position.set(c.x-fx*8+fz*1.6,2.2,c.z-fz*8-fx*1.6);cam.lookAt(c.x+fx*6,1,c.z+fz*6);cam.fov=70;cam.updateProjectionMatrix()},
   upd:t=>{const k=${D[2]};for(let i=0;i<4;i++)chip(i,Math.min(fade(t,.9+i*1.7,k-.2,.35),1))}}}`],
 [D[3],`()=>{const D=__d;chip(-1,0);D.TB.gas=0;if(D.P.car)D.act();D.setS({min:21.4*60});const F=D.FERRISP;D.P.x=F[0]-60;D.P.z=F[1]-60;D.fwShow(F[0]+10,F[1]+10,99);window.__step(40);
   window.__shot={cam:(cam,t)=>{cam.position.set(F[0]-95+t*2,26,F[1]-95+t*1.5);cam.lookAt(F[0]+5,70+t*1.5,F[1]+5);cam.fov=70;cam.updateProjectionMatrix()},
   upd:t=>{cap('ألعاب نارية في ليلة الفرح',fade(t,.4,${D[3]}-.3,.4))}}}`],
 [D[4],`()=>{const D=__d;cap('',0);const F=D.FERRISP;D.fwShow(F[0]+40,F[1]+60,99);D.FW.show.r=130;D.FW.show.y=90;window.__step(30);
   window.__shot={cam:(cam,t)=>{cam.position.set(F[0]-230+t*4,14,F[1]-120+t*3);cam.lookAt(F[0]+30,70,F[1]+40);cam.fov=62;cam.updateProjectionMatrix()},
   upd:t=>{ov('كل سبت','FIREWORKS FESTIVAL','فوق أودايبا · 8:30 بالليل',fade(t,.5,${D[4]}-.3,.5))}}}`],
 [D[5],`()=>{const D=__d;ov('','','',0);D.FW.show=null;D.setS({min:19.4*60});const x=D.rc(1),z0=D.bc(7)-30;D.P.x=x+9;D.P.z=z0+10;
   window.__shot={cam:(cam,t)=>{const z=z0+t*2.2;cam.position.set(x+4.5,1.7,z);cam.lookAt(x+16,3.4,z+10);cam.fov=68;cam.updateProjectionMatrix()},
   upd:t=>{badge('هدية النهارده  +¥7,000',fade(t,.8,${D[5]}-.3,.4));cap('كل يوم ورا بعض · الهدية بتكبر لحد اليوم السابع',fade(t,2.6,${D[5]}-.3,.4))}}}`],
 [D[6],`()=>{const D=__d;badge('',0);cap('',0);D.setS({min:18.7*60});const cx=D.rc(D.SN[0]),cz=D.rc(D.SN[1]);D.P.x=cx;D.P.z=cz;
   window.__shot={cam:(cam,t)=>{cam.position.set(cx+150-t*12,120-t*6,cz-50+t*8);cam.lookAt(cx-30,10,cz-140);cam.fov=62;cam.updateProjectionMatrix()},
   upd:t=>{const bl=Math.max(0,(t-(${D[6]}-1.1))/1);ov('طوكيو نيون','TOKYO · NEON','حمّلها من \\u2066ziadgg.itch.io/tokyoneon\\u2069',Math.min(fade(t,.3,99,.6),1-bl));document.getElementById('c').style.filter='brightness('+(1-bl)+')'}}}`]]};
