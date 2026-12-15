class_name OnlineHost extends RefCounted
# The referee of an online server (runs on the host's device, no rendering).  It keeps every player's last known
# position (from their snapshots), runs the rules of the running activity (race, tag, king of the hill, ...),
# and emits messages that the Online node broadcasts: {k:"act"} start, {k:"st"} state, {k:"ev"} events, {k:"end"} results.

signal out_all(d:Dictionary)
signal out_to(id:int,d:Dictionary)

const COUNT:=5.0
const END_HOLD:=14.0
const REWARD:=[1.0,.65,.45]

var solid:Callable=Callable()
var pl:={}            # id -> player record
var ph:="idle"        # idle | count | run | end
var act:={}
var mods:Array=[]
var E:={}             # engine state
var t_ph:=0.0
var t_left:=0.0
var t_run:=0.0
var sc:={}            # id -> score
var sp:Array=[]       # spawn points [x,z,h,team]
var rng:=RandomNumberGenerator.new()
var acc:=0.0
var auto:=false       # keep starting random activities
var last_res:={}
var round_no:=0

func _init(): rng.randomize()

# ---------------------------------------------------------------- roster
func add_player(id:int,nick:String):
	pl[id]={"nick":nick,"pos":Vector3.ZERO,"prev":Vector3.ZERO,"h":0.0,"spd":0.0,"car":"","hp":100.0,"alive":true,"team":0,"on":false,"kills":0,"deaths":0,"seen":0.0,"role":0}

func remove_player(id:int):
	if not pl.has(id): return
	pl.erase(id);sc.erase(id)
	if ph!="idle": _left(id)

func snap(id:int,d:Dictionary):
	if not pl.has(id): return
	var P:Dictionary=pl[id]
	var p:Array=d.get("p",[0,0,0]);P.prev=P.pos;P.pos=Vector3(float(p[0]),float(p[1]),float(p[2]))
	P.h=float(d.get("h",0.0));P.spd=float(d.get("sp",0.0));P.car=str(d.get("c",""));P.hp=float(d.get("hp",100.0))
	P.seen=0.0

func set_self(id:int,pos:Vector3,h:float,spd:float,car:String,hp:float):
	if not pl.has(id): return
	var P:Dictionary=pl[id];P.prev=P.pos;P.pos=pos;P.h=h;P.spd=spd;P.car=car;P.hp=hp;P.seen=0.0

func ids_in_act()->Array:
	var o:=[]
	for id in pl:
		if pl[id].on: o.append(id)
	return o

func has_mod(m:String)->bool: return mods.has(m)
func _d2(a:Vector3,x:float,z:float)->float: return Vector2(a.x-x,a.z-z).length()
func _add(id:int,v:float):
	sc[id]=float(sc.get(id,0.0))+v*(2.0 if has_mod("x2") else 1.0)
func ev(t:String,s:="",to:=0):
	var d:={"k":"ev","m":t,"s":s}
	if to>0: out_to.emit(to,d)
	else: out_all.emit(d)

# ---------------------------------------------------------------- spawn helpers
func _free(x:float,z:float,r:float)->bool:
	return not (solid.is_valid() and bool(solid.call(x,z,r)))

func _ring(c:Dictionary,n:int,rr:float,team:=-1,face_in:=true)->Array:
	var out:=[]
	for i in n:
		var ok:=false;var x:=0.0;var z:=0.0;var a:=0.0
		for t in 40:
			a=(float(i)/float(maxi(1,n)))*TAU+rng.randf()*.4;var r:=rr*(.55+.45*rng.randf())
			x=float(c.x)+cos(a)*r;z=float(c.z)+sin(a)*r
			if _free(x,z,2.2): ok=true;break
		if not ok: x=float(c.x);z=float(c.z)
		out.append([x,z,atan2(float(c.x)-x,float(c.z)-z) if face_in else a,team])
	return out

func _side(c:Dictionary,n:int,team:int,dx:float)->Array:
	var out:=[]
	for i in n:
		var x:=0.0;var z:=0.0
		for t in 40:
			x=float(c.x)+dx+rng.randf_range(-14,14);z=float(c.z)+rng.randf_range(-float(c.r)*.5,float(c.r)*.5)
			if _free(x,z,2.2): break
		out.append([x,z,atan2(float(c.x)-x,0.0),team])
	return out

func _grid(rt:Array,n:int)->Array:
	var a:Vector2=Vector2(rt[0][0],rt[0][1]);var b:Vector2=Vector2(rt[1][0],rt[1][1]);var dir:=(b-a).normalized();var side:=Vector2(-dir.y,dir.x)
	var out:=[];var h:=atan2(dir.x,dir.y)
	for i in n:
		var row:=i/2;var col:=(i%2)*2-1
		var p:=a+dir*(62.0-float(row)*6.5)+side*float(col)*3.2
		out.append([p.x,p.y,h,-1])
	return out

# ---------------------------------------------------------------- starting an activity
func start(a:Dictionary,m:Array):
	act=a;mods=m.duplicate();E={};sc={};sp=[];round_no+=1
	var ids:Array=pl.keys();ids.sort()
	for id in pl: pl[id].on=true;pl[id].alive=true;pl[id].kills=0;pl[id].deaths=0;pl[id].role=0;pl[id].team=0
	t_left=float(a.t)*(.5 if has_mod("short") else 1.0);t_run=0.0
	var p:Dictionary=a.p;var eng:String=str(a.eng);var n:=ids.size()
	var arena:Dictionary=p.get("arena",{"x":0.0,"z":0.0,"r":60.0})
	var shuffled:=ids.duplicate();_shuffle(shuffled)
	match eng:
		"race","gates":
			var rt:Array=OCat.to_world(p.rt);var laps:=int(p.get("laps",1))
			E={"rt":rt,"laps":laps,"total":(rt.size()-1)*laps if eng=="race" else rt.size()-1,"prog":{},"fin":{},"first":-1.0,"spd":{}}
			for id in ids: E.prog[id]=0
			sp=_grid(rt,n)
		"drift": sp=_ring(arena,maxi(n,2),float(arena.r)*.4)
		"chase":
			var ncop:=maxi(1,n/3) if n>1 else 0
			for i in n:
				pl[shuffled[i]].team=1 if i<ncop else 0     # team 1 = cops, team 0 = robbers
			var goal:Dictionary=p.goal
			E={"goal":goal,"bust":{},"held":{},"ncop":ncop}
			sp=_ring({"x":float(goal.x)-200.0 if float(goal.x)>0 else float(goal.x)+200.0,"z":float(goal.z),"r":40.0},maxi(n,2),30.0,0)
			var cs:=_ring({"x":float(goal.x)-330.0 if float(goal.x)>0 else float(goal.x)+330.0,"z":float(goal.z),"r":40.0},maxi(n,2),30.0,1)
			sp+=cs
		"tag":
			var it:int=shuffled[0] if n>0 else 0
			E={"it":it,"imm":3.0,"fuse":12.0,"tick":0.0}
			sp=_ring(arena,maxi(n,2),float(arena.r)*.6)
		"hide":
			var nseek:=maxi(1,n/4) if n>1 else 0
			for i in n: pl[shuffled[i]].team=1 if i<nseek else 0   # 1 = seekers
			E={"stage":"hide","hide_t":45.0,"found":{},"tick":0.0}
			sp=_ring(arena,maxi(n,2),float(arena.r)*.7,0,false)
		"dm","gun":
			E={"kills":{},"lvl":{}}
			for id in ids: E.kills[id]=0;E.lvl[id]=0
			sp=_ring(arena,maxi(8,n*2),float(arena.r)*.8,-1)
		"tdm":
			for i in n: pl[shuffled[i]].team=i%2
			E={"kills":{},"ts":[0,0]}
			sp=_side(arena,maxi(4,n),0,-float(arena.r)*.7)+_side(arena,maxi(4,n),1,float(arena.r)*.7)
		"surv":
			E={"order":[],"r0":float(arena.r),"zr":float(arena.r)}
			sp=_ring(arena,maxi(n,2),float(arena.r)*.75)
		"koth":
			var hl:Dictionary=p.hill
			E={"occ":0,"hp":{"x":float(hl.x),"z":float(hl.z)},"win":float(p.get("win",100)),"mv":45.0}
			sp=_ring(arena,maxi(n,2),float(arena.r)*.7)
		"ctf":
			for i in n: pl[shuffled[i]].team=i%2
			var bx:float=float(arena.r)*.75
			E={"base":[{"x":float(arena.x)-bx,"z":float(arena.z)},{"x":float(arena.x)+bx,"z":float(arena.z)}],"fl":[{"x":float(arena.x)-bx,"z":float(arena.z),"h":0,"home":true},{"x":float(arena.x)+bx,"z":float(arena.z),"h":0,"home":true}],"caps":[0,0]}
			sp=_side(arena,maxi(4,n),0,-bx)+_side(arena,maxi(4,n),1,bx)
		"collect":
			E={"coins":{},"nid":0,"got":{}}
			sp=_ring(arena,maxi(n,2),float(arena.r)*.5)
			for i in int(p.get("n",30)): _coin(arena)
		"derby":
			E={"order":[],"hit":{}}
			sp=_ring(arena,maxi(n,2),float(arena.r)*.7)
		"deliv":
			E={"rd":0,"stage":"pickup","a":[0.0,0.0],"b":[0.0,0.0],"holder":0,"rt":0.0}
			sp=_ring(arena,maxi(n,2),float(arena.r)*.5)
			_deliv_round(arena)
		"free":
			sp=_ring(arena,maxi(n,2),float(arena.r)*.8)
	for id in ids: sc[id]=0.0
	var slots:={}
	for i in n: slots[ids[i]]=i
	var tm:={}
	for id in ids: tm[id]=int(pl[id].team)
	ph="count";t_ph=0.0;acc=0.0
	out_all.emit({"k":"act","a":str(a.id),"m":mods,"sl":slots,"tm":tm,"sp":sp,"cd":COUNT,"t":int(t_left),"cn":_coin_list(),"r":round_no})

func _shuffle(a:Array):
	for i in range(a.size()-1,0,-1):
		var j:=rng.randi_range(0,i);var t=a[i];a[i]=a[j];a[j]=t

func _coin(arena:Dictionary):
	var x:=0.0;var z:=0.0
	for t in 40:
		var a:=rng.randf()*TAU;var r:=float(arena.r)*sqrt(rng.randf())
		x=float(arena.x)+cos(a)*r;z=float(arena.z)+sin(a)*r
		if _free(x,z,1.5): break
	var id:int=E.nid;E.nid=id+1
	E.coins[id]=[x,z,5 if rng.randf()<.12 else 1]
	return id

func _coin_list()->Array:
	var o:=[]
	if str(act.get("eng",""))=="collect":
		for id in E.coins: o.append([id,E.coins[id][0],E.coins[id][1],E.coins[id][2]])
	return o

func _deliv_round(arena:Dictionary):
	var foot:bool=bool(act.p.get("foot",false))
	var pa:=_node_near(arena,float(arena.r),Vector2(1e9,1e9))
	var pb:=_node_near({"x":pa.x,"z":pa.y},180.0 if foot else float(arena.r)*1.4,pa)
	E.a=[pa.x,pa.y];E.b=[pb.x,pb.y];E.stage="pickup";E.holder=0;E.rt=0.0;E.rd=int(E.rd)+1

func _node_near(c:Dictionary,r:float,avoid:Vector2)->Vector2:
	var ctr:=Vector2(float(c.x),float(c.z))
	for t in 60:
		var i:=clampi(roundi((ctr.x+rng.randf_range(-r,r)+City.HALF)/City.PITCH),0,City.N);var j:=clampi(roundi((ctr.y+rng.randf_range(-r,r)+City.HALF)/City.PITCH),0,City.N)
		var v:=Vector2(City.rc(i),City.rc(j))
		if v.distance_to(ctr)<=r and v.distance_to(avoid)>70.0: return v
	return Vector2(City.rc(5),City.rc(5))

# ---------------------------------------------------------------- frame
func tick(dt:float):
	for id in pl: pl[id].seen=float(pl[id].seen)+dt
	if ph=="idle": return
	t_ph+=dt
	match ph:
		"count":
			if t_ph>=COUNT:
				ph="run";t_ph=0.0;t_run=0.0;out_all.emit({"k":"go"})
		"run":
			t_run+=dt;t_left-=dt
			_tick_engine(dt)
			if t_left<=0.0 and ph=="run": _finish("time")
			acc+=dt
			if acc>=.35: acc=0.0;out_all.emit(public())
		"end":
			if t_ph>=END_HOLD:
				ph="idle";act={};E={};out_all.emit({"k":"idle"})
				for id in pl: pl[id].on=false
				if auto: pass

func stop():
	if ph=="idle": return
	ph="idle";act={};E={};for id in pl: pl[id].on=false
	out_all.emit({"k":"idle"})

func _left(id:int):
	if ph=="idle": return
	var eng:String=str(act.eng)
	if ids_in_act().is_empty() and ph!="end": _finish("empty");return
	match eng:
		"tag":
			if int(E.it)==id:
				var o:=ids_in_act()
				if o.size()>0: E.it=o[rng.randi()%o.size()];E.imm=2.5
		"ctf":
			for f in E.fl:
				if int(f.h)==id: f.h=0;f.home=false
		"deliv":
			if int(E.holder)==id: E.holder=0;E.stage="pickup"
		"surv","derby":
			if not E.order.has(id): E.order.append(id)
			_check_last()

func _tick_engine(dt:float):
	var ids:=ids_in_act()
	match str(act.eng):
		"race","gates": _t_race(ids,dt)
		"chase": _t_chase(ids,dt)
		"tag": _t_tag(ids,dt)
		"hide": _t_hide(ids,dt)
		"surv": _t_surv(ids,dt)
		"koth": _t_koth(ids,dt)
		"ctf": _t_ctf(ids,dt)
		"collect": _t_collect(ids,dt)
		"deliv": _t_deliv(ids,dt)
		"dm","gun","tdm","drift","derby","free": pass

# crossing test: did the player's last step pass within r of (x,z)?
func _pass(P:Dictionary,x:float,z:float,r:float)->bool:
	var a:=Vector2(P.prev.x,P.prev.z);var b:=Vector2(P.pos.x,P.pos.z);var c:=Vector2(x,z)
	var ab:=b-a;var l2:=ab.length_squared()
	if l2<.01: return a.distance_to(c)<r
	var t:=clampf((c-a).dot(ab)/l2,0.0,1.0)
	return (a+ab*t).distance_to(c)<r

func _t_race(ids:Array,_dt:float):
	var rt:Array=E.rt;var cnt:=rt.size()-1;var gates:=str(act.eng)=="gates"
	for id in ids:
		var P:Dictionary=pl[id]
		if E.fin.has(id): continue
		var pg:int=E.prog[id]
		var cp:Array=rt[(pg%cnt)+1]
		if _pass(P,float(cp[0]),float(cp[1]),15.0):
			E.prog[id]=pg+1
			if gates: _add(id,P.spd*3.6);E.spd[id]=P.spd*3.6
			else: sc[id]=float(E.prog[id])
			if int(E.prog[id])>=int(E.total):
				E.fin[id]=t_run
				var place:int=E.fin.size()
				if not gates:
					sc[id]=float(E.total)+1000.0-t_run*.01
					ev("%s خلّص في المركز %d"%[P.nick,place],"check")
					if E.first<0: E.first=t_run
				else: ev("%s عدّى كل البوابات"%P.nick,"check")
	if E.fin.size()>=ids.size() and ids.size()>0: _finish("all")
	elif E.first>=0 and t_run-float(E.first)>40.0: _finish("grace")

func _t_chase(ids:Array,dt:float):
	var goal:Dictionary=E.goal;var foot:bool=bool(act.p.get("foot",false));var cr:float=3.2 if foot else 7.0
	var robbers:=[];var cops:=[]
	for id in ids:
		if int(pl[id].team)==0 and pl[id].alive: robbers.append(id)
		elif int(pl[id].team)==1: cops.append(id)
	for r in robbers:
		var P:Dictionary=pl[r]
		_add(r,dt*1.0)
		if _d2(P.pos,float(goal.x),float(goal.z))<float(goal.r):
			_add(r,150.0)
			for q in robbers: if q!=r: _add(q,50.0)
			ev("%s وصل للهدف! الحرامية كسبوا"%P.nick,"win");E.win=0;_finish("goal");return
		var near:=0.0
		for c in cops:
			if pl[c].alive and _d2(P.pos,float(pl[c].pos.x),float(pl[c].pos.z))<cr: near=1.0;E.held[r]=float(E.held.get(r,0.0))+dt;E.last_cop=c;break
		if near==0.0: E.held[r]=maxf(0.0,float(E.held.get(r,0.0))-dt*.7)
		if float(E.held.get(r,0.0))>2.4:
			var c2:int=int(E.get("last_cop",0))
			E.held[r]=0.0;P.alive=false;P.team=1
			if pl.has(c2): _add(c2,100.0)
			ev("%s اتمسك!"%P.nick,"bust")
			out_to.emit(r,{"k":"role","team":1,"respawn":true})
	var left:=0
	for id in ids: if int(pl[id].team)==0 and pl[id].alive: left+=1
	if left==0 and ids.size()>0:
		for c in cops: _add(c,50.0)
		E.win=1;_finish("busted")

func _t_tag(ids:Array,dt:float):
	if ids.size()<2: return
	E.tick+=dt;E.imm=maxf(0.0,float(E.imm)-dt)
	var it:int=E.it
	if not pl.has(it) or not ids.has(it): E.it=ids[0];it=int(E.it)
	var foot:bool=bool(act.p.get("foot",true));var tr:float=2.9 if foot else 5.5
	if E.tick>=1.0:
		E.tick-=1.0
		for id in ids: if id!=it: _add(id,1.0)
	if bool(act.p.get("hot",false)):
		E.fuse=float(E.fuse)-dt
		if float(E.fuse)<=0.0:
			_add(it,-15.0);ev("%s القطة ولّعت!"%pl[it].nick,"boom")
			var best:=0;var bd:=1e9
			for id in ids:
				if id==it: continue
				var d:=_d2(pl[id].pos,pl[it].pos.x,pl[it].pos.z)
				if d<bd: bd=d;best=id
			E.it=best;E.imm=2.5;E.fuse=12.0;return
	if float(E.imm)>0.0: return
	for id in ids:
		if id==it: continue
		if _d2(pl[id].pos,pl[it].pos.x,pl[it].pos.z)<tr:
			E.it=id;E.imm=2.5;E.fuse=12.0;ev("%s مسك %s!"%[pl[it].nick,pl[id].nick],"tag");return

func _t_hide(ids:Array,dt:float):
	E.tick+=dt
	if E.stage=="hide":
		E.hide_t=float(E.hide_t)-dt
		if float(E.hide_t)<=0.0:
			E.stage="seek";ev("الباحثين اتفكّوا!","go")
		return
	var seekers:=[];var hiders:=[]
	for id in ids:
		if int(pl[id].team)==1: seekers.append(id)
		else: hiders.append(id)
	if E.tick>=1.0:
		E.tick-=1.0
		for h in hiders: _add(h,1.0)
	for h in hiders.duplicate():
		for s in seekers:
			if _d2(pl[h].pos,pl[s].pos.x,pl[s].pos.z)<5.0 and absf(pl[h].pos.y-pl[s].pos.y)<4.0:
				pl[h].team=1;_add(s,50.0);hiders.erase(h)
				ev("%s لقى %s!"%[pl[s].nick,pl[h].nick],"found");out_to.emit(h,{"k":"role","team":1});break
	if hiders.is_empty() and seekers.size()>0 and ids.size()>1: E.win=1;_finish("found_all")

func _t_surv(ids:Array,dt:float):
	var t_tot:=maxf(30.0,float(act.t)*(.5 if has_mod("short") else 1.0)-25.0)
	E.zr=lerpf(float(E.r0),14.0,clampf(t_run/t_tot,0.0,1.0))
	_check_last()
	for id in ids: if pl[id].alive: _add(id,dt*.2)

func _check_last():
	if ph!="run": return
	var alive:=[]
	for id in ids_in_act(): if pl[id].alive and not E.order.has(id): alive.append(id)
	if alive.size()<=1 and (pl.size()>1 or E.order.size()>0):
		if alive.size()==1:
			var w:int=alive[0];sc[w]=float(sc.get(w,0.0))+1000.0;E.order.append(w)
		_finish("last")

func _t_koth(ids:Array,dt:float):
	E.mv=float(E.mv)-dt
	if float(E.mv)<=0.0 and bool(act.p.get("move",false)): E.mv=45.0
	var hp:Dictionary=E.hp;var inside:=[]
	for id in ids:
		if pl[id].alive and _d2(pl[id].pos,float(hp.x),float(hp.z))<float(act.p.hr) and absf(pl[id].pos.y)<14.0: inside.append(id)
	E.occ=inside[0] if inside.size()==1 else (-1 if inside.size()>1 else 0)
	if inside.size()==1:
		_add(inside[0],dt)
		if float(sc[inside[0]])>=float(E.win): ev("%s ملك التلة!"%pl[inside[0]].nick,"win");_finish("win")

func _t_ctf(ids:Array,_dt:float):
	for t in 2:
		var f:Dictionary=E.fl[t];var h:int=f.h
		if h!=0:
			if not pl.has(h) or not pl[h].alive or not ids.has(h): f.h=0;f.home=false;continue
			f.x=pl[h].pos.x;f.z=pl[h].pos.z
	for id in ids:
		var P:Dictionary=pl[id]
		if not P.alive: continue
		var my:int=P.team;var en:=1-my
		var ef:Dictionary=E.fl[en];var mf:Dictionary=E.fl[my]
		if int(ef.h)==0 and _d2(P.pos,float(ef.x),float(ef.z))<4.0:
			ef.h=id;ef.home=false;ev("%s خد علم الفريق التاني!"%P.nick,"flag")
		if int(mf.h)==0 and not bool(mf.home) and _d2(P.pos,float(mf.x),float(mf.z))<4.0:
			mf.home=true;mf.x=E.base[my].x;mf.z=E.base[my].z;_add(id,25.0);ev("%s رجّع علم فريقه"%P.nick,"flag")
		if int(ef.h)==id and bool(mf.home) and _d2(P.pos,float(E.base[my].x),float(E.base[my].z))<7.0:
			E.caps[my]=int(E.caps[my])+1;_add(id,100.0)
			ef.h=0;ef.home=true;ef.x=E.base[en].x;ef.z=E.base[en].z
			ev("%s جاب نقطة للفريق!"%P.nick,"win")
			if int(E.caps[my])>=int(act.p.caps): E.win=my;_finish("caps")

func _t_collect(ids:Array,dt:float):
	if not E.has("rs"): E.rs=0.0
	for id in ids:
		var P:Dictionary=pl[id]
		for cid in E.coins.keys():
			var c:Array=E.coins[cid]
			if _d2(P.pos,float(c[0]),float(c[1]))<3.6:
				E.coins.erase(cid);_add(id,float(c[2]));E.got[id]=int(E.got.get(id,0))+1
				out_all.emit({"k":"pk","i":cid,"by":id})
	E.rs=float(E.rs)+dt
	if E.rs>2.0 and E.coins.size()<int(act.p.get("n",30)):
		E.rs=0.0;var cid:int=_coin(act.p.arena);var c2:Array=E.coins[cid]
		out_all.emit({"k":"cn","add":[[cid,c2[0],c2[1],c2[2]]]})

func _t_deliv(ids:Array,dt:float):
	E.rt=float(E.rt)+dt
	if E.stage=="pickup":
		for id in ids:
			if _d2(pl[id].pos,float(E.a[0]),float(E.a[1]))<9.0:
				E.holder=id;E.stage="drop";ev("%s استلم الطرد!"%pl[id].nick,"check");break
	else:
		var h:int=E.holder
		if not pl.has(h) or not ids.has(h): E.holder=0;E.stage="pickup"
		elif _d2(pl[h].pos,float(E.b[0]),float(E.b[1]))<9.0:
			_add(h,1.0);sc[h]=float(sc[h])
			ev("%s سلّم الطرد!"%pl[h].nick,"win")
			if int(E.rd)>=int(act.p.rounds): _finish("rounds");return
			_deliv_round(act.p.arena);out_all.emit(public())
	if float(E.rt)>75.0:
		ev("الجولة خلصت من غير تسليم","bust")
		if int(E.rd)>=int(act.p.rounds): _finish("rounds");return
		_deliv_round(act.p.arena)

# ---------------------------------------------------------------- reports from players
func die(victim:int,killer:int,w:="",zone:=false):
	if ph!="run" or not pl.has(victim) or not pl[victim].on: return
	var V:Dictionary=pl[victim];if not V.alive and str(act.eng) in ["surv","derby"]: return
	V.deaths=int(V.deaths)+1
	var K:Dictionary=pl.get(killer,{})
	if killer>0 and killer!=victim and not K.is_empty(): K.kills=int(K.kills)+1
	var kn:String=str(K.nick) if not K.is_empty() and killer!=victim else ""
	var msg:=(kn+" ضرب "+str(V.nick)) if kn!="" else (str(V.nick)+" مات")
	out_all.emit({"k":"kf","v":victim,"b":killer if kn!="" else 0,"w":w})
	match str(act.eng):
		"dm":
			if kn!="": E.kills[killer]=int(E.kills.get(killer,0))+1;sc[killer]=float(E.kills[killer])*(2.0 if has_mod("x2") else 1.0)
			if kn!="" and int(E.kills[killer])>=int(act.p.kills): ev("%s كسب!"%kn,"win");E.win=killer;_finish("kills")
		"tdm":
			if kn!="" and K.team!=V.team:
				E.kills[killer]=int(E.kills.get(killer,0))+1;E.ts[K.team]=int(E.ts[K.team])+1;sc[killer]=float(E.kills[killer])
				if int(E.ts[K.team])>=int(act.p.kills): E.win=K.team;ev("الفريق %s كسب!"%("الأزرق" if K.team==0 else "الأحمر"),"win");_finish("kills")
		"gun":
			if kn!="":
				var lad:Array=act.p.ladder;var lv:int=int(E.lvl.get(killer,0))+1
				if lv>=lad.size(): ev("%s كسب بسلاح السكينة!"%kn,"win");E.win=killer;sc[killer]=float(lad.size());_finish("ladder")
				else: E.lvl[killer]=lv;sc[killer]=float(lv);out_to.emit(killer,{"k":"lv","v":lv})
		"surv","derby":
			V.alive=false;if not E.order.has(victim): E.order.append(victim)
			if kn!="": _add(killer,50.0)
			_add(victim,0.0)
			_check_last()
		"ctf":
			for f in E.fl: if int(f.h)==victim: f.h=0;f.home=false
			if kn!="": _add(killer,10.0)
		"koth","tag","hide","chase","collect","deliv","free","race","gates","drift":
			if kn!="" and str(act.eng) in ["koth","chase"]: _add(killer,10.0)
	ev(msg,"kill")

func drift_score(id:int,v:float):
	if ph=="run" and str(act.get("eng",""))=="drift" and pl.has(id): sc[id]=v*(2.0 if has_mod("x2") else 1.0)

func speed_score(id:int,v:float):
	if ph=="run" and str(act.get("eng",""))=="gates" and pl.has(id): E.spd[id]=v

# ---------------------------------------------------------------- results
func _rank_ids()->Array:
	var ids:=ids_in_act()
	var eng:String=str(act.eng)
	if eng=="race" or eng=="gates":
		ids.sort_custom(func(a,b):
			var fa:bool=E.fin.has(a);var fb:bool=E.fin.has(b)
			if fa!=fb: return fa
			if fa and fb: return float(E.fin[a])<float(E.fin[b])
			if E.prog[a]!=E.prog[b]: return E.prog[a]>E.prog[b]
			return float(sc.get(a,0))>float(sc.get(b,0)))
		if eng=="gates": ids.sort_custom(func(a,b): return float(sc.get(a,0))>float(sc.get(b,0)))
	elif eng=="surv" or eng=="derby":
		var o:=[];var rev:Array=E.order.duplicate();rev.reverse()
		for id in rev: if ids.has(id): o.append(id)
		for id in ids: if not o.has(id): o.insert(0,id)
		ids=o
	elif eng=="chase" or eng=="ctf" or eng=="hide" or eng=="tdm":
		var wt:int=int(E.get("win",-1))
		ids.sort_custom(func(a,b):
			var wa:=1 if int(pl[a].team)==wt else 0;var wb:=1 if int(pl[b].team)==wt else 0
			if eng=="hide": wa=1 if (int(pl[a].team)==0)==(wt==0) else 0;wb=1 if (int(pl[b].team)==0)==(wt==0) else 0
			if wa!=wb: return wa>wb
			return float(sc.get(a,0))>float(sc.get(b,0)))
	else:
		ids.sort_custom(func(a,b): return float(sc.get(a,0))>float(sc.get(b,0)))
	return ids

func _finish(why:String):
	if ph!="run": return
	match str(act.eng):
		"chase","hide":
			if not E.has("win"): E.win=0
		"tdm":
			if not E.has("win"): E.win=0 if int(E.ts[0])>=int(E.ts[1]) else 1
		"ctf":
			if not E.has("win"): E.win=0 if int(E.caps[0])>=int(E.caps[1]) else 1
	var ids:=_rank_ids();var rk:=[];var rw:={}
	var base:=1500.0+600.0*float(ids.size())
	if str(act.eng)=="free": base=0.0
	var n:=ids.size()
	for i in n:
		var id:int=ids[i];var pct:float=REWARD[i] if i<REWARD.size() else .25
		if n==1: pct=.5
		var pay:=int(base*pct*(2.0 if has_mod("x2") else 1.0))
		rw[id]=pay
		rk.append([id,int(sc.get(id,0)),_extra_txt(id)])
	ph="end";t_ph=0.0
	last_res={"k":"end","rk":rk,"rw":rw,"why":why,"a":str(act.id),"w":ids[0] if ids.size()>0 else 0,"names":_names()}
	out_all.emit(last_res)

func _names()->Dictionary:
	var o:={}
	for id in pl: o[id]=pl[id].nick
	return o

func _extra_txt(id:int)->String:
	match str(act.eng):
		"race":
			return ("%.1f ث"%float(E.fin[id])) if E.fin.has(id) else "%d/%d"%[int(E.prog[id]),int(E.total)]
		"dm","tdm": return "%d قتلة"%int(E.kills.get(id,0))
		"collect": return "%d عملة"%int(E.got.get(id,0))
		"gates": return "%d نقطة رادار"%int(float(sc.get(id,0)))
		"drift": return "%d نقطة"%int(float(sc.get(id,0)))
	return ""

# ---------------------------------------------------------------- public state
func public()->Dictionary:
	var s:={}
	for id in sc: s[id]=int(float(sc[id]))
	var ex:={}
	match str(act.get("eng","")):
		"race","gates":
			var pg:={}
			for id in E.prog: pg[id]=int(E.prog[id])
			var fn:={}
			for id in E.fin: fn[id]=snappedf(float(E.fin[id]),.1)
			ex={"pg":pg,"fin":fn,"total":E.total,"ps":_places()}
		"chase":
			var rl:={}
			for id in ids_in_act(): rl[id]=int(pl[id].team)
			var hd:={}
			for r in E.held: hd[r]=snappedf(float(E.held[r]),.1)
			ex={"tm":rl,"held":hd}
		"tag": ex={"it":E.it,"fuse":snappedf(float(E.fuse),.1),"imm":float(E.imm)>0.0}
		"hide":
			var rl:={}
			for id in ids_in_act(): rl[id]=int(pl[id].team)
			ex={"tm":rl,"stage":E.stage,"ht":int(maxf(0.0,float(E.hide_t)))}
		"dm": ex={"kills":E.kills,"to":act.p.kills}
		"gun": ex={"lvl":E.lvl}
		"tdm": ex={"ts":E.ts,"to":act.p.kills}
		"surv":
			var al:=[]
			for id in ids_in_act(): if pl[id].alive: al.append(id)
			ex={"zr":snappedf(float(E.zr),.5),"al":al}
		"koth": ex={"occ":E.occ,"hp":E.hp}
		"ctf": ex={"fl":E.fl,"caps":E.caps,"base":E.base}
		"derby":
			var al:=[]
			for id in ids_in_act(): if pl[id].alive: al.append(id)
			ex={"al":al}
		"deliv": ex={"a":E.a,"b":E.b,"h":E.holder,"rd":E.rd,"st":E.stage}
	return {"k":"st","ph":ph,"t":int(maxf(0.0,t_left)),"sc":s,"ex":ex}

func _places()->Array:
	var ids:=ids_in_act()
	ids.sort_custom(func(a,b):
		var fa:bool=E.fin.has(a);var fb:bool=E.fin.has(b)
		if fa!=fb: return fa
		if fa and fb: return float(E.fin[a])<float(E.fin[b])
		if E.prog[a]!=E.prog[b]: return E.prog[a]>E.prog[b]
		var rt:Array=E.rt;var cnt:=rt.size()-1
		var ca:Array=rt[(int(E.prog[a])%cnt)+1];var da:=_d2(pl[a].pos,float(ca[0]),float(ca[1]))
		var db:=_d2(pl[b].pos,float(ca[0]),float(ca[1]))
		return da<db)
	return ids
