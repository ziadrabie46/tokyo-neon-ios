# rebuild Game/test.html and Game/trailer.html (debug hooks for the Playwright tests) from Game/index.html
import subprocess,sys
import os
SP=os.path.dirname(os.path.abspath(__file__))+'/';G=os.path.abspath(SP+'../Game')+'/'
# Game/index.html is the master: edit it directly, then run this to rebuild the test pages
N=open(G+'index.html').read()
EXTRA="Object.assign(window.__d,{WS,EN,RT,WDEF,startWM,spawnThug,curW,drawn,GUNS,INTS,wpState,openGunShop,cycleW,shootW,M:()=>M,setM:v=>{M=v},PARKP,COURTP,clearEN,hurtP,RAG,ragStart,ragEnd,ragOK,pedPanic,carDmg,explodeCar,knockP,GOV,peds,crowd,cops,CHT,makeChar,pedKill,ejectRider,FCAP:()=>FCAP,separate,updCops,spawnCop,drive,makeVehicle,sync,HELI:()=>HELI,startHeist,BANK,CREW,openOutfits,applyOutfit,carDent,jail,setMUGT:v=>{MUGT=v},vaultTry,P,startRace,startTruck,openTune,applyMods,HOUSES:()=>HOUSES,openBiz,photoMode,takePhoto,openStats,startCh2,TRAIN:()=>TRAIN,HOSP,PST,SR:()=>SR,melee,GASP,nearInteract,interactables,updBlocks,RBK,PCH,PEDT,PRO:()=>PRO,startPro,endPro,DRV,pullDriver,doorSet,cars,boardCar,dmgEn,cycleW,FW,fwShow,fwBurst,dailyGift,CH2,startCh2,endMission,DLG:()=>DLG,fxInit,fxBoom,fxSparks,fxTire,updFX,explodeCar,distOf,FOOD,PARKP});"
def mk(extra_before,anchor):
    s=N
    for a,b in extra_before:
        assert s.count(a)==1,(a[:60],s.count(a));s=s.replace(a,b)
    return s
# test.html
T=mk([('function mergeStatic(O){','function mergeStatic(O){if(window.NOMERGE)return;'),('cam.lookAt(lookS);','cam.lookAt(lookS);if(window.__fc)window.__fc(cam);')],None)
a="$('credLink').onclick=()=>openPanel('pCred');";assert T.count(a)==1
T=T.replace(a,a+"\nwindow.__d={scene,cam,ren,THREE,P,cars,S:()=>S,act,enter,giveNear,makeVehicle,VCFG,TORII,sync,AF,mergeStatic,TPL,attrF,setupPlayer,peds,IN,TB,CS,enterInt,exitInt,FOOD,HOME,CST,CUT:()=>CUT,FR,INTRO:()=>INTRO,MUS,SIDEJOBS,cycleChar,dialCode,nearInteract,startDef,startSide,startStory};"+EXTRA+"\n")
open(G+'test.html','w').write(T)
# trailer.html
hook=open(SP+'trailer_hook.js').read();css=open(SP+'trailer_css.txt').read()
R=N;a="\n$('ltip').textContent=rpick(TIPS);";assert R.count(a)==1;R=R.replace(a,'\n'+hook+'\n'+EXTRA+'\n'+a)
i=R.index('\n</style>\n<style>\n/* VOICE');R=R[:i]+'\n'+css+R[i:]
for a,b in [('<canvas id="c"></canvas>','<canvas id="c"></canvas><div id="trT"><b id="trB"></b><small id="trSm"></small><i id="trI"></i></div><div id="trS"></div>'),('cam.lookAt(lookS);','cam.lookAt(lookS);if(window.__fc)window.__fc(cam);')]:
    assert R.count(a)==1,a;R=R.replace(a,b)
R=R.replace('function sfxW(kind,v=1,dist=0){','function sfxW(kind,v=1,dist=0){if(window.__shotLog&&kind===\'shot\')window.__shotLog.push([v,dist]);',1)
open(G+'trailer.html','w').write(R);print('gen ok')
