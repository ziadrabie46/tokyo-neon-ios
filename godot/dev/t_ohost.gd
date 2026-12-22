extends Node
# headless test: online catalog (>=100 activities) + the referee logic of every engine with fake players
var bad:=0
var msgs:=[]
func ok(c:bool,what:String):
	print(("PASS " if c else "FAIL ")+what)
	if not c: bad+=1

func mk(n:int)->OnlineHost:
	var H:=OnlineHost.new();H.solid=func(_x,_z,_r): return false
	H.out_all.connect(func(d): msgs.append(d))
	H.out_to.connect(func(_i,d): msgs.append(d))
	for i in n: H.add_player(i+1,"P%d"%(i+1))
	return H

func run_to(H:OnlineHost,secs:float,fn:Callable=Callable()):
	var t:=0.0
	while t<secs:
		if fn.is_valid(): fn.call(H,t)
		H.tick(.1);t+=.1

func place(H:OnlineHost,id:int,x:float,z:float,spd:=10.0):
	H.set_self(id,Vector3(x,0,z),0.0,spd,"",100.0)

func _ready():
	var all:=OCat.all()
	ok(all.size()>=100,"catalog has %d activities"%all.size())
	var seen:={};var dup:=0
	for a in all:
		if seen.has(a.id): dup+=1
		seen[a.id]=true
	ok(dup==0,"all activity ids are unique")
	ok(OCat.MODS.size()>=20,"%d modifiers"%OCat.MODS.size())
	var cats:={}
	for a in all: cats[a.cat]=int(cats.get(a.cat,0))+1
	print("by category: ",cats)
	ok(cats.size()==OCat.CAT_ORDER.size(),"every category has activities")
	# routes only use valid nodes and every hop is one block
	var rbad:=0
	for a in all:
		if a.p.has("rt"):
			var rt:Array=a.p.rt
			for k in range(1,rt.size()):
				var d:Vector2i=rt[k]-rt[k-1]
				if d.x!=0 and d.y!=0: rbad+=1;print("  diag hop ",a.id," at ",k,rt[k-1],rt[k])
				if rt[k].x<0 or rt[k].x>City.N or rt[k].y<0 or rt[k].y>City.N: rbad+=1
	ok(rbad==0,"all routes follow roads (%d bad hops)"%rbad)
	# every activity: start with 4 players, tick through the countdown and some frames, state must be JSON friendly, finish
	var errs:=0
	for a in all:
		msgs=[]
		var H:=mk(4)
		H.start(a,a.mods)
		if H.sp.size()<4: errs+=1;print("  few spawns ",a.id,H.sp.size())
		run_to(H,5.2)
		if H.ph!="run": errs+=1;print("  not running ",a.id)
		run_to(H,6.0,func(h,t):
			for id in [1,2,3,4]:
				var s:Array=h.sp[(id-1)%h.sp.size()]
				place(h,id,float(s[0])+t*3.0,float(s[1])+id*2.0))
		var js:=JSON.stringify(H.public())
		if js.length()<10: errs+=1
		H.t_left=.01;run_to(H,.3)
		if H.ph!="end": errs+=1;print("  did not end ",a.id,H.ph)
		var res:Dictionary=H.last_res
		if not res.has("rk") or (res.rk as Array).size()!=4: errs+=1;print("  bad results ",a.id)
		JSON.stringify(res)
	ok(errs==0,"all %d activities start, run, serialise and finish (%d problems)"%[all.size(),errs])
	# ---- race ordering
	var H:=mk(3);var R:Dictionary=OCat.get_act("race_shibuya");H.start(R,[]);run_to(H,5.2)
	var rt:Array=H.E.rt;var cnt:=rt.size()-1
	var lap:=int(R.p.laps)
	for step in cnt*lap:
		var cp:Array=rt[(step%cnt)+1]
		for id in [1,2,3]:
			if id==3 and step>cnt: continue
			if id==2 and step==cnt*lap-1: continue
			place(H,id,float(cp[0]),float(cp[1]),20.0+(3-id)*2)
		H.tick(.1)
	var cpl:Array=rt[((cnt*lap-1)%cnt)+1];place(H,2,float(cpl[0]),float(cpl[1]),20.0);H.tick(.1)
	ok(H.E.fin.has(1) and H.E.fin.has(2) and not H.E.fin.has(3),"race: players 1,2 finished 3 did not")
	H.tick(.1);ok(H.sc[1]>H.sc[2],"race: player 1 finished first (score %s > %s)"%[H.sc[1],H.sc[2]])
	H.t_run=100.0;H.E.first=10.0;run_to(H,.2)
	ok(H.ph=="end","race ends after the grace period")
	ok(int(H.last_res.rk[0][0])==1 and int(H.last_res.rk[2][0])==3,"race results order 1,2,3")
	ok(int(H.last_res.rw[1])>int(H.last_res.rw[3]),"winner gets the bigger reward (%d vs %d)"%[int(H.last_res.rw[1]),int(H.last_res.rw[3])])
	# ---- tag
	H=mk(3);H.start(OCat.get_act("tag_cross"),[]);run_to(H,5.2)
	var it:int=H.E.it
	for id in [1,2,3]: place(H,id,id*50.0,0.0)
	var other:int=1 if it!=1 else 2
	place(H,other,H.pl[it].pos.x+1.0,H.pl[it].pos.z);H.E.imm=0.0;run_to(H,.3)
	ok(int(H.E.it)==other,"tag: touching passes the curse")
	# ---- hide & seek
	H=mk(4);H.start(OCat.get_act("hide_park"),[]);run_to(H,5.2)
	ok(H.pl.values().filter(func(p): return int(p.team)==1).size()==1,"hide: one seeker for 4 players")
	var seeker:int=0
	for id in H.pl: if int(H.pl[id].team)==1: seeker=id
	var hider:int=0
	for id in H.pl: if int(H.pl[id].team)==0: hider=id;break
	for id in H.pl: place(H,id,id*40.0,0.0)
	place(H,hider,H.pl[seeker].pos.x+2.0,H.pl[seeker].pos.z);run_to(H,.3)
	ok(int(H.pl[hider].team)==0,"hide: no catch while the seeker is still frozen")
	H.E.stage="seek";run_to(H,.3)
	ok(int(H.pl[hider].team)==1,"hide: seeker finds the hider")
	# ---- king of the hill
	H=mk(2);H.start(OCat.get_act("koth_cross"),[]);run_to(H,5.2)
	var hp:Dictionary=H.E.hp
	place(H,1,hp.x,hp.z);place(H,2,hp.x+500,hp.z);run_to(H,3.0,func(h,_t): place(h,1,hp.x,hp.z);place(h,2,hp.x+500,hp.z))
	ok(H.sc[1]>2.5 and H.sc[2]==0.0,"koth: sole occupant scores (%s)"%H.sc[1])
	var s1:float=H.sc[1]
	run_to(H,2.0,func(h,_t): place(h,1,hp.x,hp.z);place(h,2,hp.x+1,hp.z))
	ok(is_equal_approx(H.sc[1],s1),"koth: contested hill gives no points")
	# ---- capture the flag
	H=mk(2);H.start(OCat.get_act("ctf_stadium"),[]);run_to(H,5.2)
	var t0:int=H.pl[1].team;var en:=1-t0
	var ef:Dictionary=H.E.fl[en]
	place(H,1,ef.x,ef.z);H.tick(.1)
	ok(int(H.E.fl[en].h)==1,"ctf: picked up the enemy flag")
	var mb:Dictionary=H.E.base[t0]
	place(H,1,mb.x,mb.z);H.tick(.1)
	ok(int(H.E.caps[t0])==1 and int(H.E.fl[en].h)==0,"ctf: capture counted, flag returned")
	# ---- collect
	H=mk(2);H.start(OCat.get_act("collect_park"),[]);run_to(H,5.2)
	var c0:Array=H.E.coins.values()[0]
	place(H,1,c0[0],c0[1]);H.tick(.1)
	ok(H.sc[1]>=1.0 and int(H.E.got.get(1,0))>=1,"collect: coin picked up")
	# ---- delivery
	H=mk(1);H.start(OCat.get_act("deliv_fast"),[]);run_to(H,5.2)
	place(H,1,H.E.a[0],H.E.a[1]);H.tick(.1)
	ok(H.E.stage=="drop","deliv: package picked up")
	place(H,1,H.E.b[0],H.E.b[1]);H.tick(.1)
	ok(H.sc[1]==1.0 and int(H.E.rd)==2,"deliv: delivered, next round")
	# ---- deathmatch
	H=mk(3);H.start(OCat.get_act("dm_cross"),[]);run_to(H,5.2)
	for k in 15: H.die(2,1,"pistol")
	ok(H.ph=="end" and int(H.last_res.w)==1,"dm: 15 kills win")
	# ---- gun game ladder
	H=mk(2);H.start(OCat.get_act("gun_cross"),[]);run_to(H,5.2)
	H.die(2,1);ok(int(H.E.lvl[1])==1,"gun: level up on a kill")
	for k in 6: H.die(2,1)
	ok(H.ph=="end","gun: finishing the ladder ends the round")
	# ---- survive / derby last one standing
	H=mk(3);H.start(OCat.get_act("surv_park"),[]);run_to(H,5.2)
	H.die(1,2);H.die(3,2);ok(H.ph=="end" and int(H.last_res.rk[0][0])==2,"surv: last player standing wins")
	H=mk(3);H.start(OCat.get_act("derby_garage"),["ram"]);run_to(H,5.2)
	H.die(1,0);H.die(2,0);ok(H.ph=="end" and int(H.last_res.rk[0][0])==3,"derby: last car wins")
	# ---- team deathmatch winner
	H=mk(4);H.start(OCat.get_act("tdm_cross"),[]);run_to(H,5.2)
	var a:int=1;var b:int=1
	for id in H.pl: if int(H.pl[id].team)==0: a=id
	for id in H.pl: if int(H.pl[id].team)==1: b=id
	for k in 25: H.die(b,a)
	ok(H.ph=="end" and int(H.E.win)==0,"tdm: team 0 reached 25")
	# ---- chase: cops catch a robber
	H=mk(3);H.start(OCat.get_act("chase_foot"),[]);run_to(H,5.2)
	var cop:int=0;var rob:int=0
	for id in H.pl: if int(H.pl[id].team)==1: cop=id
	for id in H.pl: if int(H.pl[id].team)==0: rob=id;break
	run_to(H,3.0,func(h,_t): place(h,cop,0,0);place(h,rob,1.5,0))
	ok(int(H.pl[rob].team)==1,"chase: robber busted after 2.4 s in reach")
	# ---- drift score and modifiers
	H=mk(2);H.start(OCat.get_act("drift_warm"),["x2"]);run_to(H,5.2)
	H.drift_score(1,1500);H.drift_score(2,900);H.t_left=.01;run_to(H,.3)
	ok(int(H.last_res.rk[0][0])==1,"drift: highest drift score wins")
	# ---- player leaves mid round
	H=mk(3);H.start(OCat.get_act("tag_cross"),[]);run_to(H,5.2);var itid:int=H.E.it;H.remove_player(itid)
	ok(H.pl.has(int(H.E.it)),"tag: curse moves on when the holder leaves")
	H=mk(1);H.start(OCat.get_act("race_corniche"),[]);run_to(H,5.2);H.remove_player(1);ok(H.ph=="end","round ends when everybody left")
	print("OHOST SUMMARY bad=",bad)
	get_tree().quit(1 if bad>0 else 0)
