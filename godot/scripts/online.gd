class_name Online extends Node3D
# Online play: create a server (name + optional password) or join one by name, see the other players (on foot and in
# their cars), shoot / ram each other, chat, and play the host's activities (OCat) refereed by OnlineHost.
# Players talk through the relay (server/relay.js) with small JSON messages; the host's device is the referee.

signal status(text:String,good:bool)
signal session_changed
const PROTO:=1
const SNAP_HZ:=12.0
const TEAM_COL:=[Color("#29e7ff"),Color("#ff4a4a")]

var main:Node
var city:City
var net:Net
var ui:OnlineUI
var H:OnlineHost=null
var active:=false
var is_host:=false
var my_id:=0
var nick:=""
var server_name:=""
var server_pass:=""
var nicks:={}              # id -> nickname (kept after a player leaves)
var peers:={}              # id -> peer dict (avatar / car nodes + interpolation state)
var info:={}               # id -> {m:model, c:car, tn:tune}
var A:={}                  # activity being played (OCat entry)
var mods:Array=[]
var ph:="idle"             # idle | count | run | end
var S:={}                  # last public state from the host
var in_act:=false
var team:=0
var frozen:=false
var spectating:=false
var count_t:=0.0
var last_count:=-1
var spawns:Array=[]
var last_act:Dictionary={}
var markers:={}            # key -> Node3D
var mk_sig:=""
var chat_log:Array=[]
var ticker:=""
var ticker_t:=0.0
var snap_t:=0.0
var respawn_t:=-1.0
var last_attacker:=0
var last_attacker_t:=-9.0
var ram_cd:=0.0
var out_cd:=0.0
var tm:=0.0
var saved:={}
var session_cars:Array=[]
var stash:Array=[]
var lvl:=0
var drift_total:=0.0
var last_info_sig:=""
var invert:=false
var mod_min:=-1.0
var wins:=0
var last_res:Dictionary={}
var l_tick:Label
var l_rank:Label
var feed:VBoxContainer
var chat_feed:Array=[]

func setup(m:Node,c:City):
	main=m;city=c
	net=Net.new();net.name="Net";add_child(net)
	net.created.connect(_on_created);net.joined.connect(_on_joined);net.peer_joined.connect(_on_peer_join);net.peer_left.connect(_on_peer_left)
	net.got.connect(_handle);net.closed.connect(_on_closed);net.kicked.connect(_on_kicked);net.failed.connect(_on_failed);net.link_lost.connect(_on_lost)
	ui=OnlineUI.new();ui.setup(self,m)

func url()->String: return Net.norm(str(G.settings.get("relay","")))

# ---------------------------------------------------------------- session
func can_start()->bool:
	if main.missions.active() or not main.missions.job.is_empty(): status.emit("خلّص المهمة اللي في إيدك الأول",false);return false
	return true

func host_server(sname:String,pw:String,mx:int,nk:String):
	if not can_start(): return
	nick=_nick(nk);server_name=sname.strip_edges();server_pass=pw
	if server_name=="": status.emit("اكتب اسم للسيرفر",false);return
	status.emit("بنوصل للريلاي…",true)
	if net.connect_to(url()): net.create_room(server_name,pw,mx,nick,_room_info())

func join_server(sname:String,pw:String,nk:String):
	if not can_start(): return
	nick=_nick(nk);server_name=sname.strip_edges();server_pass=""
	if server_name=="": status.emit("اكتب اسم السيرفر",false);return
	status.emit("بندخل السيرفر…",true)
	if net.connect_to(url()): net.join_room(server_name,pw,nick)

func _nick(n:String)->String:
	n=n.strip_edges().left(16)
	if n=="": n=str(Chars.PCH[G.char_id].name)
	G.settings["nick"]=n
	return n

func _room_info()->Dictionary:
	return {"a":str(A.get("n","")) if ph!="idle" else "","ph":ph,"n":net.players.size() if net else 1}

func _on_created(id:int):
	my_id=id;is_host=true;net.players[id]={"nick":nick};nicks={id:nick}
	H=OnlineHost.new();H.solid=func(x,z,r): return city.solid(x,z,r)
	H.out_all.connect(_host_all);H.out_to.connect(_host_to)
	H.add_player(id,nick)
	_join_world();status.emit("السيرفر اشتغل",true)

func _on_joined(inf:Dictionary):
	my_id=net.my_id;is_host=false;H=null
	net.players[my_id]={"nick":nick};nicks={}
	for pid in net.players: nicks[int(pid)]=str(net.players[pid].get("nick",""))
	_join_world();status.emit("دخلت السيرفر",true)
	net.send_to("host",{"k":"hi","pv":PROTO})
	_send_look(0)

func _on_peer_join(id:int,nk:String):
	nicks[id]=nk
	_toast(nk+" دخل السيرفر")
	if is_host:
		H.add_player(id,nk)
		if not last_act.is_empty() and H.ph!="idle":
			var late:=last_act.duplicate();late["late"]=true;late["sl"]={};net.send_to(id,late)
			net.send_to(id,_rt(H.public()))
		_push_info()
	_send_look(id)

func _on_peer_left(id:int):
	var nk:String=str(nicks.get(id,""))
	_drop_peer(id)
	if is_host: H.remove_player(id);_push_info()
	if nk!="": _toast(nk+" خرج")

func _on_closed(why:String):
	status.emit("السيرفر اتقفل",false);leave("السيرفر اتقفل")
func _on_kicked():
	leave("المضيف طردك أو النسخة مختلفة")
func _on_lost():
	if active: leave("النت وقع")
func _on_failed(code:String,msg:String):
	status.emit(msg,false)
	if not active: net.close()

func leave(why:="",quiet:=false):
	var was:=active
	if net: net.close()
	_leave_world()
	active=false;is_host=false;H=null;my_id=0
	if was and not quiet:
		main.msg("خرجت من الأونلاين",why,2.5)
		main._show_menu()
	session_changed.emit()

func _push_info():
	if is_host and net:
		var s:=JSON.stringify(_room_info())
		if s!=last_info_sig: last_info_sig=s;net.set_info(_room_info())

# ---------------------------------------------------------------- entering / leaving the shared world
func _join_world():
	if active: return
	active=true
	if main.races.active(): main.races.stop("",true)
	if main.extras.busy(): main.extras.stop_gig()
	if main.interiors.inside!=null: main.interiors.leave(true)
	saved={"pos":main.player.position,"minute":G.minute,"wp":G.wp.duplicate(true),"hp":G.hp,"arm":G.arm,"weather":main.sky.weather,"cars":main.cars.duplicate()}
	G.wp_keep=saved.wp
	stash=[]
	for v in main.cars.duplicate():
		var c:Vehicle=v
		if not c.ai.is_empty() and c!=main.player.car: c.visible=false;stash.append(c);main.cars.erase(c)
	main.missions.clear_wanted()
	main.friend.visible=false;main.friend.position=Vector3(6000,-300,6000)
	for p in main.peds.list: (p.m as Node3D).visible=false
	if not main.started:
		if main.menu: main.menu.queue_free();main.menu=null
		main.started=true;main.hud.visible=true
		if not main.touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	_build_hud()
	ph="idle";A={};mods=[];S={};in_act=false;spectating=false;frozen=false
	_hub_spawn()
	session_changed.emit()

func _leave_world():
	if saved.is_empty(): return
	_clear_act_world()
	for id in peers.keys(): _drop_peer(id)
	peers={};info={}
	var P0:Player=main.player
	if P0.car and session_cars.has(P0.car): _drop_car()
	for v in session_cars:
		if is_instance_valid(v): main.cars.erase(v);v.queue_free()
	session_cars=[]
	for v in stash:
		if is_instance_valid(v): v.visible=true;main.cars.append(v)
	stash=[]
	if saved.has("wp"): G.wp=saved.wp
	G.wp_keep=null
	G.hp=100.0;G.arm=float(saved.get("arm",0.0));main.weapons.dead=false
	if mod_min>=0.0: G.minute=mod_min;mod_min=-1.0
	main.sky.set_weather(str(saved.get("weather","clear")))
	main.player.grav_k=1.0;main.player.jump_k=1.0;main.player.spd_k=1.0;main.player.cam_lock=false;main.player.model.scale=Vector3.ONE;main.player.model.rotation.x=0.0
	main.player.model.visible=main.player.car==null
	main.friend.visible=true;main._place_friend()
	main.player.position=saved.get("pos",main.player.position);main.player.vel=Vector3.ZERO
	for p in main.peds.list: (p.m as Node3D).visible=true
	saved={}
	if feed: feed.get_parent().remove_child(feed);feed.queue_free();feed=null
	if l_tick: l_tick.queue_free();l_tick=null
	if l_rank: l_rank.queue_free();l_rank=null
	frozen=false;spectating=false
	main._spawn_my_car()

func _hub_spawn():
	var c:Vector2=city.places.get("cross",Vector2(0,0))
	var k:=float(my_id)*2.4;var x:=c.x;var z:=c.y
	for t in 40:
		var r:=14.0+float(t)*.7;var a:=k+float(t)*.9
		x=c.x+cos(a)*r;z=c.y+sin(a)*r
		if not city.solid(x,z,1.2): break
	_place_foot(x,z,atan2(c.x-x,c.y-z))
	main._spawn_my_car()

func _drop_car():
	var P:Player=main.player;var old:=P.car
	if old==null: return
	old.player_driven=false;old.parked=true;P.car=null;P.model.visible=true;P.cam_dist=5.2

func _place_foot(x:float,z:float,h:float):
	var P:Player=main.player
	_drop_car()
	P.position=Vector3(x,city.ground_y(x,z),z);P.yaw=h;P.vel=Vector3.ZERO;P.cam_yaw=h+PI
	P.model.visible=true;P.model.rotation.y=h

func _own_car_key()->String:
	return str(G.settings.get("car",G.owned[0] if G.owned.size() else "kiri"))

func _place_car(key:String,x:float,z:float,h:float):
	var P:Player=main.player
	if key=="": key=_own_car_key()
	if not Vehicle.CFG.has(key): key="kiri"
	if P.car and (str(P.car.key)!=key or P.car.burnt or not session_cars.has(P.car)):
		_drop_car()
	if not P.car:
		var v:=Vehicle.new();main.world.add_child(v);v.setup(key,city)
		if key==_own_car_key() and G.tune.has(key): v.apply_tune((G.tune[key] as Dictionary).duplicate())
		main.cars.append(v);session_cars.append(v)
		P.position=Vector3(x,0,z);P.enter(v)
	var c:=P.car
	c.position=Vector3(x,0,z);c.h=h;c.rotation.y=h;c.vx=0.0;c.vz=0.0;c.speed=0.0;c.hp=100.0;c.nitro=1.0;c.yawv=0.0;c.loose=0.0
	P.position=c.position;P.yaw=h;P.cam_yaw=h+PI;P.shake=0.0

# ---------------------------------------------------------------- messaging
func _rt(d:Dictionary)->Dictionary:
	var j=JSON.parse_string(JSON.stringify(d))
	return j if typeof(j)==TYPE_DICTIONARY else {}

func _host_all(d:Dictionary):
	var j:=_rt(d)
	if str(d.get("k",""))=="act": last_act=j
	net.send_to(0,j);_handle(my_id,j)

func _host_to(id:int,d:Dictionary):
	var j:=_rt(d)
	if id==my_id: _handle(my_id,j)
	else: net.send_to(id,j)

func say(d:Dictionary): net.send_to(0,d)

func _handle(from:int,d:Dictionary):
	var k:=str(d.get("k",""))
	var fh:=(from==net.host_id)
	match k:
		"s": _snap_in(from,d);if is_host and H: H.snap(from,d)
		"lk": info[from]={"m":str(d.get("m","")),"c":str(d.get("c","")),"tn":d.get("tn",{})};_refresh_look(from)
		"hi":
			if is_host and int(d.get("pv",0))!=PROTO: net.kick(from)
		"chat": _chat(from,str(d.get("m","")))
		"sh": _shot_in(from,d)
		"hit": _hit_in(from,d)
		"die": if is_host and H: H.die(from,int(d.get("by",0)),str(d.get("w","")))
		"dsc": if is_host and H: H.drift_score(from,float(d.get("v",0)))
		"act": if fh: _act_in(d)
		"go": if fh: _go_in()
		"st": if fh: _st_in(d)
		"ev": if fh: _ev_in(d)
		"end": if fh: _end_in(d)
		"idle": if fh: _idle_in()
		"pk": if fh: _pk_in(d)
		"cn": if fh: _cn_in(d)
		"role": if fh: _role_in(d)
		"lv": if fh: _lv_in(d)
		"kf": if fh: _kf_in(d)

func _send_look(to:int):
	var P:Player=main.player;var ck:=_own_car_key()
	var d:={"k":"lk","m":str(Chars.PCH[G.char_id].model),"c":ck,"tn":G.tune.get(ck,{})}
	net.send_to(to if to>0 else 0,d)

# ---------------------------------------------------------------- remote players
func _peer(id:int)->Dictionary:
	if peers.has(id): return peers[id]
	var root:=Node3D.new();root.name="peer%d"%id;add_child(root)
	var pr:={"id":id,"root":root,"av":null,"ap":null,"car":null,"car_key":"","model":"","tag":null,"pos":Vector3.ZERO,"tpos":Vector3.ZERO,"h":0.0,"th":0.0,"v":Vector3.ZERO,"spd":0.0,"steer":0.0,"a":0,"w":"","gun":null,"hp":100.0,"f":0,"seen":0.0,"first":true,"team":-1,"dead":false,"anim":""}
	var tag:=Label3D.new();UI.fonts();tag.font=UI.font_k;tag.font_size=48;tag.pixel_size=.0055;tag.outline_size=10;tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;tag.position.y=2.35;tag.fixed_size=false;root.add_child(tag)
	pr.tag=tag;peers[id]=pr
	_refresh_look(id)
	return pr

func _nick_of(id:int)->String:
	if nicks.has(id): return str(nicks[id])
	if net.players.has(id): return str(net.players[id].get("nick",""))
	return "لاعب"

func _refresh_look(id:int):
	if not peers.has(id): return
	var pr:Dictionary=peers[id];var inf:Dictionary=info.get(id,{})
	var m:String=str(inf.get("m",""))
	if m=="" or not ResourceLoader.exists("res://models/%s.glb"%m): m="businessman"
	if str(pr.model)!=m:
		if pr.av: (pr.av as Node3D).queue_free()
		var av:=Chars.make(m);(pr.root as Node3D).add_child(av);pr.av=av;pr.ap=Chars.animate(av);pr.model=m;pr.anim=""
		if pr.ap and (pr.ap as AnimationPlayer).has_animation("idle"): (pr.ap as AnimationPlayer).play("idle")
		_apply_peer_mods(pr)
	(pr.tag as Label3D).text=_nick_of(id)

func _drop_peer(id:int):
	if not peers.has(id): return
	var pr:Dictionary=peers[id]
	(pr.root as Node3D).queue_free();peers.erase(id)
	info.erase(id)

func _snap_in(from:int,d:Dictionary):
	if from==my_id: return
	var pr:=_peer(from)
	var p:Array=d.get("p",[0,0,0]);var np:=Vector3(float(p[0]),float(p[1]),float(p[2]))
	var v:Array=d.get("v",[0,0])
	pr.v=Vector3(float(v[0]),0,float(v[1]));pr.tpos=np;pr.th=float(d.get("h",0.0));pr.spd=float(d.get("sp",0.0));pr.steer=float(d.get("st",0.0))
	pr.a=int(d.get("a",0));pr.f=int(d.get("f",0));pr.hp=float(d.get("hp",100.0));pr.seen=0.0;pr.dead=(int(pr.f)&16)!=0
	var ck:String=str(d.get("c",""))
	_peer_car(pr,ck)
	var w:String=str(d.get("w",""))
	if w!=str(pr.w): pr.w=w;_peer_gun(pr)
	if pr.first: pr.first=false;pr.pos=np;pr.h=pr.th
	if (not pr.dead) and (pr.root as Node3D).position.distance_to(np)>40.0: pr.pos=np

func _peer_car(pr:Dictionary,ck:String):
	if ck==str(pr.car_key): return
	if pr.car: (pr.car as Node3D).queue_free();pr.car=null
	pr.car_key=ck
	if ck!="" and Vehicle.CFG.has(ck):
		var v:=Vehicle.new();(pr.root as Node3D).add_child(v);v.setup(ck,city);v.parked=true
		var tn=info.get(int(pr.id),{}).get("tn",{})
		if typeof(tn)==TYPE_DICTIONARY and not (tn as Dictionary).is_empty(): v.apply_tune(tn)
		pr.car=v
		_apply_peer_mods(pr)
	if pr.av: (pr.av as Node3D).visible=(pr.car==null)

func _peer_gun(pr:Dictionary):
	if pr.gun: (pr.gun as Node3D).queue_free();pr.gun=null
	var w:String=str(pr.w)
	if w=="" or not Weapons.WDEF.has(w): return
	var g:Node3D=main.weapons.gun_mesh(w)
	if g: (pr.root as Node3D).add_child(g);g.position=Vector3(.2,1.15,.32);pr.gun=g

func _apply_peer_mods(pr:Dictionary):
	var ghost:=mods.has("ghost");var k:=1.0
	if mods.has("giant"): k=1.7
	elif mods.has("mini"): k=.6
	(pr.root as Node3D).scale=Vector3.ONE*k
	for n in [pr.av,pr.car]:
		if n==null: continue
		for g in (n as Node).find_children("*","GeometryInstance3D",true,false):
			(g as GeometryInstance3D).transparency=.82 if ghost else 0.0

func _peers_update(dt:float):
	var P:Vector3=main.player.position
	for id in peers.keys():
		var pr:Dictionary=peers[id]
		pr.seen=float(pr.seen)+dt
		var root:Node3D=pr.root
		var age:=minf(float(pr.seen),.3)
		var tgt:Vector3=(pr.tpos as Vector3)+(pr.v as Vector3)*age
		var kk:=1.0-exp(-dt*13.0)
		pr.pos=(pr.pos as Vector3).lerp(tgt,kk);pr.h=lerp_angle(float(pr.h),float(pr.th),kk)
		root.position=pr.pos;root.rotation.y=pr.h
		var car:Vehicle=pr.car
		var vis:=float(pr.seen)<10.0
		root.visible=vis
		if car:
			car.position=Vector3.ZERO;car.rotation=Vector3.ZERO
			car.speed=float(pr.spd);car.steer_a=lerpf(car.steer_a,float(pr.steer),kk);car._wheels(dt)
			var fl:int=pr.f
			var hl:=(fl&4)!=0
			if hl!=car.hl_on: car.hl_on=hl;car.set_headlights(hl)
		elif pr.av:
			var av:Node3D=pr.av
			av.rotation.x=-PI/2 if pr.dead else 0.0
			av.position.y=.25 if pr.dead else 0.0
			var ap:AnimationPlayer=pr.ap
			if ap:
				var nm:String=["idle","walk","run","jump","sit"][clampi(int(pr.a),0,4)]
				if nm!=str(pr.anim) and ap.has_animation(nm): ap.play(nm,.2);pr.anim=nm
				var hs:float=Vector2(pr.v.x,pr.v.z).length()
				ap.speed_scale=clampf(hs/4.5,.6,1.5) if nm=="run" else (clampf(hs/1.6,.6,1.6) if nm=="walk" else 1.0)
		# name tag
		var tag:Label3D=pr.tag
		var dist:=P.distance_to(root.position)
		var show:=vis and (dist<140.0 or mods.has("radar"))
		tag.visible=show and not (pr.dead)
		tag.no_depth_test=mods.has("radar")
		var tmv:int=_team_of(int(id))
		tag.modulate=TEAM_COL[tmv] if tmv>=0 else Color.WHITE
		tag.position.y=2.45 if car else 2.35
		tag.text=_nick_of(int(id))+(("  %d"%int(pr.hp)) if _pvp_ok() and dist<60.0 else "")
		if dist>90.0: tag.scale=Vector3.ONE*clampf(dist/90.0,1.0,2.4)
		else: tag.scale=Vector3.ONE
		if mods.has("ghost") and not mods.has("radar") and dist>25.0: tag.visible=false

func _team_of(id:int)->int:
	if A.is_empty() or ph=="idle": return -1
	var eng:String=str(A.get("eng",""))
	if eng in ["tdm","ctf"]: return int((last_act.get("tm",{}) as Dictionary).get(str(id),-1))
	if eng in ["chase","hide"]:
		var ex:Dictionary=S.get("ex",{})
		if ex.has("tm"): return int((ex.tm as Dictionary).get(str(id),-1))
		return int((last_act.get("tm",{}) as Dictionary).get(str(id),-1))
	return -1

# friendly fire is off in team games
func _ff(id:int)->bool:
	return str(A.get("eng","")) in ["tdm","ctf"] and _team_of(id)>=0 and _team_of(id)==team

# ---------------------------------------------------------------- snapshots out
func _snap_out():
	var P:Player=main.player;var c:=P.car
	var d:={"k":"s","hp":int(G.hp)}
	var fl:=0
	if c:
		d["p"]=[snappedf(c.position.x,.01),snappedf(c.position.y,.01),snappedf(c.position.z,.01)];d["h"]=snappedf(c.h,.001);d["v"]=[snappedf(c.vx,.01),snappedf(c.vz,.01)]
		d["c"]=c.key;d["sp"]=snappedf(c.speed,.01);d["st"]=snappedf(c.steer_a,.01)
		if c.drifting: fl|=1
		if c.boosting: fl|=2
		if c.hl_on: fl|=4
	else:
		d["p"]=[snappedf(P.position.x,.01),snappedf(P.position.y,.01),snappedf(P.position.z,.01)];d["h"]=snappedf(P.yaw,.001);d["v"]=[snappedf(P.vel.x,.01),snappedf(P.vel.z,.01)]
		d["a"]=maxi(0,["idle","walk","run","jump","sit"].find(P.anim))
		var wk:String=main.weapons.cur_w() if main.weapons.drawn() else ""
		d["w"]=wk;d["sp"]=Vector2(P.vel.x,P.vel.z).length()
		if main.weapons.aiming(): fl|=8
	if main.weapons.dead: fl|=16
	d["f"]=fl
	net.send_to(0,d)
	if is_host and H:
		H.set_self(my_id,(c.position if c else P.position),(c.h if c else P.yaw),(c.speed if c else Vector2(P.vel.x,P.vel.z).length()),(c.key if c else ""),float(G.hp))

# ---------------------------------------------------------------- activity (client side)
func _act_in(d:Dictionary):
	var a:=OCat.get_act(str(d.get("a","")))
	if a.is_empty(): _toast("نشاط مش موجود (نسخة مختلفة؟)");return
	_clear_act_world();ui.close_results()
	A=a;mods=d.get("m",[]);ph="count";spawns=d.get("sp",[]);S={};last_act=d
	var sl:Dictionary=d.get("sl",{});var tmd:Dictionary=d.get("tm",{})
	in_act=sl.has(str(my_id)) and not bool(d.get("late",false))
	team=int(tmd.get(str(my_id),0)) if in_act else 0
	count_t=float(d.get("cd",5.0));last_count=-1;lvl=0;drift_total=0.0;spectating=false;respawn_t=-1.0;invert=mods.has("invert")
	for id in peers: _apply_peer_mods(peers[id])
	_apply_mods()
	if is_host: _push_info()
	if in_act:
		var slot:=int(sl.get(str(my_id),0))
		_spawn_for(slot,true)
		_set_loadout()
		main.msg(str(A.n),_role_text(),3.0);main.sfx("check")
		if str(A.eng)=="collect":
			_cn_in({"add":d.get("cn",[])})
	else:
		main.msg(str(A.n),"الجولة شغالة · هتشارك في اللي بعدها",3.0)
	_toast("بدأ: "+str(A.n))
	_update_markers(true)

func _role_text()->String:
	match str(A.eng):
		"chase": return "إنت بوليس!" if team==1 else "إنت حرامي!"
		"hide": return "إنت الباحث" if team==1 else "استخبّى!"
		"tdm","ctf": return "الفريق الأزرق" if team==0 else "الفريق الأحمر"
	return str(A.d)

func _spawn_pick(slot:int)->Array:
	var pool:=[]
	for s in spawns:
		var st:int=int(s[3]) if (s as Array).size()>3 else -1
		if st==-1 or st==team: pool.append(s)
	if pool.is_empty(): pool=spawns
	if pool.is_empty(): return [0.0,0.0,0.0,-1]
	return pool[slot%pool.size()]

func _car_for_team()->String:
	var p:Dictionary=A.get("p",{})
	if str(A.eng)=="chase":
		if bool(p.get("foot",false)): return "!foot"
		var k:String=str(p.cops) if team==1 else str(p.rob)
		return k
	if bool(p.get("foot",false)): return "!foot"
	return str(p.get("car",""))

func _spawn_for(slot:int,fresh:bool):
	var s:=_spawn_pick(slot)
	var x:=float(s[0]);var z:=float(s[1]);var h:=float(s[2])
	var key:=_car_for_team()
	G.hp=100.0;G.arm=0.0;main.weapons.dead=false;main.player.cam_lock=false;spectating=false
	main.player.model.rotation.x=0.0
	if key=="!foot": _place_foot(x,z,h)
	else: _place_car(key,x,z,h)
	if str(A.eng)!="race" and str(A.eng)!="gates":
		# spread spawns a little so two players never share a spot
		main.player.position.x+=randf_range(-1,1)*float(fresh)
	main.player.update(0.0,{"mx":0.0,"my":0.0,"cx":0.0,"cy":0.0,"run":false,"jump_p":false,"gas":0.0,"brake":1.0,"steer":0.0,"hb":false,"wet":0.0})

func _loadout_list()->Array:
	var lo:Array=A.get("p",{}).get("loadout",[])
	if str(A.eng)=="gun": return [A.p.ladder[0]]
	if mods.has("pist"): return ["pistol","deagle"]
	if mods.has("smg"): return ["smg"]
	if mods.has("shot"): return ["shotgun"]
	if mods.has("melee"): return ["bat","knife"]
	return lo

func _set_loadout():
	var lo:=_loadout_list()
	if lo.is_empty(): return
	G.wp={"own":{},"sl":["",""],"cur":0}
	for k in lo: main.weapons.give(str(k),600)
	G.wp.cur=2 if str(G.wp.sl[1])!="" else 1
	if str(A.eng)=="gun": _lv_in({"v":0})

func _pvp_ok()->bool:
	if not (active and ph=="run" and in_act): return false
	var eng:String=str(A.get("eng",""))
	if eng in ["dm","tdm","gun","surv","koth","ctf","derby"]: return true
	return not _loadout_list().is_empty()

func _go_in():
	ph="run";frozen=false
	main.msg("انطلق!","",1.0);main.sfx("check")

func _st_in(d:Dictionary):
	S=d
	var p:String=str(d.get("ph",ph))
	if p=="count" or p=="run": ph=p
	_update_markers(false)

func _ev_in(d:Dictionary):
	var m:String=str(d.get("m",""))
	_toast(m)
	var s:String=str(d.get("s",""))
	if s in ["win","bust","boom","go","flag","found"]: main.msg(m,"",1.8)
	if s!="": main.sfx("check" if s in ["win","check","flag","go","found","tag"] else "hit")

func _kf_in(d:Dictionary):
	var v:=int(d.get("v",0));var b:=int(d.get("b",0))
	if b>0 and b!=v:
		_toast("%s ضرب %s"%[_nick_of(b),_nick_of(v)])
		if b==my_id: main.msg("ضربته!",_nick_of(v),1.0)
	elif v>0: _toast("%s مات"%_nick_of(v))

func _role_in(d:Dictionary):
	if not in_act: return
	team=int(d.get("team",team))
	main.msg("بقيت بوليس!" if str(A.eng)=="chase" else "لقوك! بقيت باحث","",2.2)
	if bool(d.get("respawn",false)):
		var key:=_car_for_team()
		if key!="!foot": _place_car(key,main.player.position.x,main.player.position.z,main.player.yaw)

func _lv_in(d:Dictionary):
	if str(A.get("eng",""))!="gun": return
	lvl=int(d.get("v",0));var lad:Array=A.p.ladder
	G.wp={"own":{},"sl":["",""],"cur":0}
	main.weapons.give(str(lad[mini(lvl,lad.size()-1)]),600)
	G.wp.cur=2 if str(G.wp.sl[1])!="" else 1
	main.msg("سلاحك: "+str(Weapons.WDEF[str(lad[mini(lvl,lad.size()-1)])].n),"%d/%d"%[lvl+1,lad.size()],1.4)

func _end_in(d:Dictionary):
	ph="end";frozen=false;last_res=d;respawn_t=-1.0;spectating=false
	main.player.cam_lock=false;main.weapons.dead=false
	var rw:Dictionary=d.get("rw",{});var mine:=int(rw.get(str(my_id),0))
	if in_act and mine>0:
		G.add_money(mine)
		if int(d.get("w",0))==my_id: wins+=1;G.stat["onwins"]=int(G.stat.get("onwins",0))+1
		G.stat["onplays"]=int(G.stat.get("onplays",0))+1;G.save_game()
	if is_host: _push_info()
	if in_act: ui.show_results(d,mine)
	_update_markers(true)

func _idle_in():
	ph="idle";ui.close_results();_clear_act_world();A={};S={};in_act=false;frozen=false
	_unapply_mods()
	if saved.has("wp"): G.wp=saved.wp
	G.hp=100.0;main.weapons.dead=false;main.player.cam_lock=false;main.player.model.rotation.x=0.0
	_hub_spawn()
	for v in session_cars.duplicate():
		if is_instance_valid(v) and main.player.car!=v: main.cars.erase(v);v.queue_free()
		session_cars.erase(v)
	if is_host: _push_info()
	_toast("رجعنا للفسحة")

func _clear_act_world():
	for k in markers.keys(): (markers[k] as Node3D).queue_free()
	markers={};mk_sig=""

func _pk_in(d:Dictionary):
	var key:="coin%d"%int(d.get("i",-1))
	if markers.has(key):
		(markers[key] as Node3D).queue_free();markers.erase(key)
		if int(d.get("by",0))==my_id: main.sfx("check")

func _cn_in(d:Dictionary):
	for c in d.get("add",[]):
		var key:="coin%d"%int(c[0])
		if markers.has(key): continue
		var m:=_mk_coin(Vector3(float(c[1]),.9,float(c[2])),int(c[3])>1)
		markers[key]=m

# ---------------------------------------------------------------- markers
func _mat(col:Color,a:=1.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(col.r,col.g,col.b,a)
	if a<1.0: m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func _mk_ring(p:Vector3,r:float,col:Color,beam:=true)->Node3D:
	var n:=Node3D.new();n.position=p;add_child(n)
	var t:=MeshInstance3D.new();var tm_:=TorusMesh.new();tm_.inner_radius=r*.93;tm_.outer_radius=r;t.mesh=tm_;t.material_override=_mat(col*2.2);t.position.y=.4;n.add_child(t)
	if beam:
		var b:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=r*.28;cm.bottom_radius=r*.28;cm.height=70;cm.cap_top=false;cm.cap_bottom=false;b.mesh=cm;b.material_override=_mat(col,.2);b.position.y=35;n.add_child(b)
	return n

func _mk_wall(p:Vector3,r:float,col:Color,h:=40.0)->Node3D:
	var n:=Node3D.new();n.position=p;add_child(n)
	var b:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=r;cm.bottom_radius=r;cm.height=h;cm.cap_top=false;cm.cap_bottom=false;cm.radial_segments=48;b.mesh=cm;b.material_override=_mat(col,.13);b.position.y=h*.5;n.add_child(b)
	var t:=MeshInstance3D.new();var tm_:=TorusMesh.new();tm_.inner_radius=r-.5;tm_.outer_radius=r+.5;tm_.rings=48;t.mesh=tm_;t.material_override=_mat(col*2.0);t.position.y=.3;n.add_child(t)
	return n

func _mk_coin(p:Vector3,gold:bool)->Node3D:
	var n:=Node3D.new();n.position=p;add_child(n)
	var c:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=.55 if not gold else .8;cm.bottom_radius=cm.top_radius;cm.height=.12;c.mesh=cm;c.rotation.x=PI/2;c.material_override=_mat(Color(3,2.2,.3) if not gold else Color(3,.6,2.6));n.add_child(c)
	var b:=MeshInstance3D.new();var bm:=CylinderMesh.new();bm.top_radius=.18;bm.bottom_radius=.18;bm.height=26;bm.cap_top=false;bm.cap_bottom=false;b.mesh=bm;b.material_override=_mat(Color(1,.8,.2),.25);b.position.y=13;n.add_child(b)
	return n

func _mk_flag(p:Vector3,col:Color)->Node3D:
	var n:=Node3D.new();n.position=p;add_child(n)
	var pole:=MeshInstance3D.new();var pm:=CylinderMesh.new();pm.top_radius=.08;pm.bottom_radius=.08;pm.height=5;pole.mesh=pm;pole.position.y=2.5;pole.material_override=_mat(Color.WHITE);n.add_child(pole)
	var f:=MeshInstance3D.new();var fm:=BoxMesh.new();fm.size=Vector3(2.0,1.2,.06);f.mesh=fm;f.position=Vector3(1.0,4.3,0);f.material_override=_mat(col*2.0);n.add_child(f)
	var b:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=.3;cm.bottom_radius=.3;cm.height=60;cm.cap_top=false;cm.cap_bottom=false;b.mesh=cm;b.material_override=_mat(col,.2);b.position.y=30;n.add_child(b)
	return n

func _set_mk(key:String,mk:Node3D):
	if markers.has(key): (markers[key] as Node3D).queue_free()
	markers[key]=mk

func _mk_at(key:String,p:Vector3):
	if markers.has(key): (markers[key] as Node3D).position=p

func _arena_wall():
	var p:Dictionary=A.p;var eng:String=str(A.eng)
	if p.has("arena") and eng in ["surv","derby","dm","tdm","gun","ctf","tag","hide","collect","koth","drift","deliv","free"]:
		var a:Dictionary=p.arena
		var col:=Color(1,.3,.3) if eng in ["surv","derby","dm","tdm","gun"] else Color(.3,.8,1)
		_set_mk("arena",_mk_wall(Vector3(float(a.x),0,float(a.z)),float(a.r),col,30.0))

func _clear_mk(prefix:String):
	for k in markers.keys():
		if str(k).begins_with(prefix): (markers[k] as Node3D).queue_free();markers.erase(k)

func _update_markers(force:bool):
	if A.is_empty(): return
	var eng:String=str(A.eng);var p:Dictionary=A.p
	var ex:Dictionary=S.get("ex",{})
	if force or not markers.has("arena"):
		_clear_mk("");markers={}
		var e:=Node3D.new();add_child(e);markers["arena"]=e
		_arena_wall()
		if eng=="collect": pass
	match eng:
		"race","gates":
			var rt:Array=p.rt;var pg:=int((ex.get("pg",{}) as Dictionary).get(str(my_id),0))
			var cnt:=rt.size()-1;var total:=int(ex.get("total",cnt*int(p.get("laps",1)) if eng=="race" else cnt))
			if pg<total:
				var nxt:Vector2i=rt[(pg%cnt)+1]
				var key:="cp%d"%pg
				if not markers.has(key):
					_clear_mk("cp")
					markers[key]=_mk_ring(Vector3(City.rc(nxt.x),3.0,City.rc(nxt.y)),7.0,Color(.2,.9,1.0))
			else: _clear_mk("cp")
		"chase":
			var g:Dictionary=p.goal
			if not markers.has("goal"): markers["goal"]=_mk_ring(Vector3(float(g.x),1.0,float(g.z)),float(g.r),Color(.3,1,.4))
		"koth":
			var hp:Dictionary=ex.get("hp",{"x":p.hill.x,"z":p.hill.z})
			var occ:=int(ex.get("occ",0))
			var col:=Color(1,.8,.2) if occ==0 else (Color(.3,1,.3) if occ==my_id else (Color(1,.3,.3) if occ>0 else Color(1,.5,.1)))
			var sig:="%d,%d,%d"%[int(hp.x),int(hp.z),occ]
			if str(markers.get("hsig",""))!=sig or not markers.has("hill"):
				_clear_mk("hill")
				markers["hill"]=_mk_wall(Vector3(float(hp.x),0,float(hp.z)),float(p.hr),col,30.0)
				var m:=Node3D.new();m.set_meta("sig",sig);add_child(m);m.name="hsig";markers["hsigN"]=m
				markers["hsig"]=sig
		"ctf":
			if ex.has("fl"):
				var base:Array=ex.base;var fl:Array=ex.fl
				for t in 2:
					var bk:="base%d"%t
					if not markers.has(bk): markers[bk]=_mk_ring(Vector3(float(base[t].x),1.0,float(base[t].z)),7.0,TEAM_COL[t],false)
					var fk:="flag%d"%t
					if markers.has(fk): (markers[fk] as Node3D).queue_free();markers.erase(fk)
					markers[fk]=_mk_flag(Vector3(float(fl[t].x),0,float(fl[t].z)),TEAM_COL[t])
		"deliv":
			if ex.has("a"):
				var sig:="%s|%s|%s"%[str(ex.a),str(ex.b),str(ex.st)]
				if sig!=str(markers.get("dsig","")):
					_clear_mk("d_")
					if str(ex.st)=="pickup": markers["d_a"]=_mk_ring(Vector3(float(ex.a[0]),1.0,float(ex.a[1])),8.0,Color(.3,.7,1))
					markers["d_b"]=_mk_ring(Vector3(float(ex.b[0]),1.0,float(ex.b[1])),8.0,Color(.3,1,.4))
					markers["dsig"]=sig
		"surv":
			if ex.has("zr") and markers.has("arena") and p.has("arena"):
				var k:=float(ex.zr)/maxf(1.0,float(p.arena.r))
				(markers["arena"] as Node3D).scale=Vector3(k,1,k)

# the ring / spot the minimap should point at
func target():
	if not (active and in_act) or A.is_empty() or ph=="idle": return null
	var ex:Dictionary=S.get("ex",{});var p:Dictionary=A.p
	match str(A.eng):
		"race":
			var rt:Array=p.rt;var cnt:=rt.size()-1;var pg:=int((ex.get("pg",{}) as Dictionary).get(str(my_id),0))
			if pg<int(ex.get("total",cnt)): var n:Vector2i=rt[(pg%cnt)+1];return Vector2(City.rc(n.x),City.rc(n.y))
		"gates":
			var rt:Array=p.rt;var cnt:=rt.size()-1;var pg:=int((ex.get("pg",{}) as Dictionary).get(str(my_id),0))
			if pg<cnt: var n:Vector2i=rt[(pg%cnt)+1];return Vector2(City.rc(n.x),City.rc(n.y))
		"chase": if team==0: return Vector2(float(p.goal.x),float(p.goal.z))
		"koth": var hp:Dictionary=ex.get("hp",{"x":p.hill.x,"z":p.hill.z});return Vector2(float(hp.x),float(hp.z))
		"deliv":
			if ex.has("a"):
				if str(ex.st)=="pickup": return Vector2(float(ex.a[0]),float(ex.a[1]))
				if int(ex.get("h",0))==my_id: return Vector2(float(ex.b[0]),float(ex.b[1]))
	return null

# ---------------------------------------------------------------- mods
func _apply_mods():
	var P:Player=main.player
	P.grav_k=.35 if mods.has("moon") else 1.0
	P.jump_k=(2.0 if mods.has("jump") else 1.0)*(1.6 if mods.has("moon") else 1.0)
	P.spd_k=1.5 if mods.has("fast") else 1.0
	var k:=1.0
	if mods.has("giant"): k=1.7
	elif mods.has("mini"): k=.6
	P.model.scale=Vector3.ONE*k
	if mods.has("storm"): main.sky.set_weather("storm")
	elif mods.has("rain"): main.sky.set_weather("rain")
	if mods.has("night") and mod_min<0.0: mod_min=G.minute
	invert=mods.has("invert")

func _unapply_mods():
	var P:Player=main.player
	P.grav_k=1.0;P.jump_k=1.0;P.spd_k=1.0;P.model.scale=Vector3.ONE;invert=false
	mods=[]
	for id in peers: _apply_peer_mods(peers[id])
	main.sky.set_weather(str(saved.get("weather","clear")))
	if mod_min>=0.0: G.minute=mod_min;mod_min=-1.0
	if player_car_valid(): main.player.car.pow_k=1.0;main.player.car.grip_k=1.0

func player_car_valid()->bool: return main.player.car!=null and is_instance_valid(main.player.car)

func _mods_tick(dt:float):
	var c:Vehicle=main.player.car
	if c:
		c.pow_k=(1.25 if mods.has("fast") else 1.0);c.grip_k=(.5 if mods.has("ice") else 1.0)
		if mods.has("nitro") and session_cars.has(c): c.tune["nitro"]=true;c.nitro=minf(1.0,c.nitro+dt*.6)
	if mods.has("night"):
		G.minute=23.0*60.0
	if mods.has("regen") and G.hp>0.0 and G.hp<100.0 and not main.weapons.dead: G.hp=minf(100.0,G.hp+dt*5.0)
	if mods.has("ammo"):
		var k:String=main.weapons.cur_w()
		if k!="" and G.wp.own.has(k): G.wp.own[k].am=600;G.wp.own[k].mg=int(Weapons.WDEF[k].mag)

# ---------------------------------------------------------------- combat
func trace(o:Vector3,d:Vector3,mx:float,t0:float,tbest:float):
	if not _pvp_ok(): return null
	var best=null;var bt:=tbest
	for id in peers:
		var pr:Dictionary=peers[id]
		if pr.dead or float(pr.seen)>3.0: continue
		if _ff(int(id)): continue
		var pos:Vector3=pr.pos
		if absf(pos.x-o.x)>mx or absf(pos.z-o.z)>mx: continue
		if pr.car:
			var t=_ray_car(o,d,pos,float(pr.h),pr.car)
			if t!=null and float(t)>t0 and float(t)<bt: bt=float(t);best={"kind":"rp","t":t,"o":id,"y":0.0,"car":true}
		else:
			var sc:float=(pr.root as Node3D).scale.x
			var h=main.weapons._ray_cap(o,d,pos.x,pos.z,pos.y,pos.y+1.8*sc,.38*sc)
			if h!=null and h[0]>t0 and h[0]<bt: bt=float(h[0]);best={"kind":"rp","t":h[0],"o":id,"y":h[1],"car":false,"head":float(h[1])>pos.y+1.5*sc}
	return best

# ray vs a remote car's box (the car's own transform is the peer root, so use the interpolated pos / heading)
func _ray_car(o:Vector3,d:Vector3,pos:Vector3,h:float,c:Vehicle):
	var bs:=Basis(Vector3.UP,h).inverse();var lo:Vector3=bs*(o-pos);var ld:Vector3=bs*d
	var mn:=Vector3(-c.W/2,0,-c.L/2);var mxv:=Vector3(c.W/2,1.6,c.L/2);var t0:=-1e9;var t1:=1e9
	for a in 3:
		if absf(ld[a])<1e-6:
			if lo[a]<mn[a] or lo[a]>mxv[a]: return null
			continue
		var ta:=(mn[a]-lo[a])/ld[a];var tb:=(mxv[a]-lo[a])/ld[a]
		t0=maxf(t0,minf(ta,tb));t1=minf(t1,maxf(ta,tb))
	if t1<maxf(t0,0.0): return null
	return t0

func hit_remote(h:Dictionary,dmg:float,w:String):
	var id:=int(h.o)
	var hs:bool=bool(h.get("head",false))
	var dm:=dmg*(2.0 if hs else 1.0)*(.5 if bool(h.get("car",false)) else 1.0)
	net.send_to(id,{"k":"hit","d":dm,"hs":hs,"w":w})
	main.weapons.hit_t=main.weapons.tm
	main.sfx("hit")

func melee(origin:Vector3,fwd:Vector3,dmg:float,rng:float):
	if not _pvp_ok(): return
	for id in peers:
		var pr:Dictionary=peers[id]
		if pr.dead or pr.car: continue
		if _ff(int(id)): continue
		var v:Vector3=(pr.pos as Vector3)-origin;v.y=0;var dd:=v.length()
		if dd<rng and dd>.01 and v.normalized().dot(fwd)>.4:
			net.send_to(int(id),{"k":"hit","d":dmg,"hs":false,"w":"melee"});main.weapons.hit_t=main.weapons.tm;main.sfx("thud")

func send_shot(muz:Vector3,end:Vector3,w:String):
	if active: net.send_to(0,{"k":"sh","o":[snappedf(muz.x,.01),snappedf(muz.y,.01),snappedf(muz.z,.01)],"e":[snappedf(end.x,.01),snappedf(end.y,.01),snappedf(end.z,.01)],"w":w})

func _shot_in(from:int,d:Dictionary):
	var o:Array=d.get("o",[0,0,0]);var e:Array=d.get("e",[0,0,0])
	var a:=Vector3(float(o[0]),float(o[1]),float(o[2]));var b:=Vector3(float(e[0]),float(e[1]),float(e[2]))
	main.fx.tracer(a,b);main.fx.muzzle(a,(b-a).normalized());main.sfx_at("shot",a)

func _hit_in(from:int,d:Dictionary):
	if not _pvp_ok() or main.weapons.dead: return
	if _ff(from): return
	var dm:float=clampf(float(d.get("d",10.0)),0.0,200.0)
	if mods.has("ohk"): dm=999.0
	if mods.has("tank"): dm*=.35
	if mods.has("hs") and not bool(d.get("hs",false)): dm*=.15
	last_attacker=from;last_attacker_t=tm
	main.weapons.hurt(dm)

# called from Weapons._wasted() while online: returns true when handled here
func on_local_death()->bool:
	if not active: return false
	var W:Weapons=main.weapons
	W.dead=true
	var by:int=last_attacker if tm-last_attacker_t<8.0 else 0
	var eng:=str(A.get("eng",""))
	if in_act and ph=="run":
		if is_host and H: H.die(my_id,by,"")
		else: net.send_to("host",{"k":"die","by":by,"w":""})
		main.msg("اتصفّيت!",("بواسطة "+_nick_of(by)) if by>0 else "",2.0)
		var rs:=float(A.get("p",{}).get("rs",-1.0))
		if rs>=0.0: respawn_t=rs
		else: spectating=true
	else:
		respawn_t=2.5
	if main.player.car:
		if eng=="derby" and not main.player.car.burnt: main._explode(main.player.car)
	else: main.player.model.rotation.x=-PI/2
	return true

func _respawn():
	respawn_t=-1.0
	if in_act and ph=="run":
		_spawn_for(randi()%maxi(1,spawns.size()),false)
		if str(A.eng)=="gun": _lv_in({"v":lvl})
		else: _set_loadout()
	else:
		G.hp=100.0;main.weapons.dead=false;main.player.model.rotation.x=0.0;_hub_spawn()
	_apply_mods()

func _zone_tick(dt:float):
	if not (in_act and ph=="run") or main.weapons.dead: return
	var eng:String=str(A.eng);var p:Dictionary=A.p
	if not p.has("arena") or eng in ["race","gates","drift","free","tag","hide","chase","deliv","collect","koth"]: return
	var a:Dictionary=p.arena;var r:=float(a.r)
	if eng=="surv" and S.get("ex",{}).has("zr"): r=float(S.ex.zr)
	var d:=Vector2(main.player.position.x-float(a.x),main.player.position.z-float(a.z)).length()
	if d>r*(1.0 if eng=="surv" else 1.12):
		out_cd-=dt
		if out_cd<=0.0:
			out_cd=.5;main.msg("ارجع للحلبة!","",.6)
			if eng=="derby" and main.player.car: main.player.car.hp-=6.0
			else: main.weapons.hurt(5.0 if eng!="surv" else 4.0+(1.0-r/maxf(1.0,float(a.r)))*8.0)
			last_attacker=0
	else: out_cd=0.0
	if eng=="derby" and not main.weapons.dead and (main.player.car==null or main.player.car.hp<=0.0 or main.player.car.burnt): on_local_death()

# a car that burns out in a race / chase etc. is replaced after a few seconds (derby: that's your elimination)
var drive_car:Vehicle=null
var no_car_t:=0.0
func _car_watch(dt:float):
	var c:Vehicle=main.player.car
	if c: drive_car=c;no_car_t=0.0;return
	if drive_car==null or not is_instance_valid(drive_car) or not drive_car.burnt: return
	if not (in_act and ph=="run") or main.weapons.dead or spectating or respawn_t>=0.0 or str(A.get("eng",""))=="derby": return
	no_car_t+=dt
	if no_car_t>3.0:
		no_car_t=0.0;drive_car=null
		var P:Player=main.player;var key:=_car_for_team()
		if key=="!foot": return
		_place_car(key,P.position.x,P.position.z,P.yaw)
		main.msg("عربية جديدة","",1.2)

func _ram_tick(dt:float):
	ram_cd=maxf(0.0,ram_cd-dt)
	var me:Vehicle=main.player.car
	if me==null or me.m.type=="plane": return
	for id in peers:
		var pr:Dictionary=peers[id]
		var o:Vehicle=pr.car
		if o==null or float(pr.seen)>2.0: continue
		var dv:Vector2=Vector2((pr.pos as Vector3).x-me.position.x,(pr.pos as Vector3).z-me.position.z);var r:=(me.L+o.L)*.33
		if dv.length()<r and dv.length()>.01:
			var n:=dv.normalized();var push:float=r-dv.length()
			me.position.x-=n.x*push*.6;me.position.z-=n.y*push*.6
			var rel:=Vector2(me.vx-(pr.v as Vector3).x,me.vz-(pr.v as Vector3).z)
			var vn:float=rel.dot(n)
			if vn>0: me.vx-=n.x*vn*1.2;me.vz-=n.y*vn*1.2
			if vn>7.0 and ram_cd<=0.0:
				ram_cd=.35;main.sfx("crash",clampf(vn/25.0,.3,1.0));main.player.shake=minf(1.0,vn*.04)
				if in_act and ph=="run" and str(A.get("eng",""))=="derby":
					var dmg:=(vn-5.0)*1.1*(3.0 if mods.has("ram") else 1.0)*(2.5 if mods.has("fragile") else 1.0)*(.3 if mods.has("armor") else 1.0)
					me.hp-=dmg;last_attacker=int(id);last_attacker_t=tm

# ---------------------------------------------------------------- chat / ticker
func send_chat(t:String):
	t=t.strip_edges().left(80)
	if t=="": return
	net.send_to(0,{"k":"chat","m":t});_chat(my_id,t)

func _chat(from:int,t:String):
	var n:=_nick_of(from) if from!=my_id else nick
	chat_log.append({"n":n,"m":t,"me":from==my_id});if chat_log.size()>60: chat_log.pop_front()
	_toast(n+": "+t)
	if from!=my_id: main.sfx("click",.6)

func _toast(t:String):
	ticker=t;ticker_t=5.0
	if l_tick: l_tick.text=t

func _build_hud():
	if l_tick: return
	l_tick=UI.label("",13,Color(1,1,1,.95),1);UI.shade(l_tick,3);l_tick.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l_tick.visible=false
	l_rank=UI.label("",13,UI.GOLD,1);UI.shade(l_rank,3);l_rank.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l_rank.visible=false
	main.mis.add_child(l_rank);main.mis.add_child(l_tick)

# ---------------------------------------------------------------- HUD text for main._hud
func objective()->Array:
	if not active: return ["",""]
	var inner:=""
	var title:="أونلاين · "+server_name
	var np:=net.players.size()
	if ph=="idle" or A.is_empty():
		var hint:="المضيف بيختار النشاط · قايمة الأونلاين: Esc أو الموبايل" if not is_host else "اختار نشاط من قايمة الأونلاين (Esc أو الموبايل)"
		return [title,"%d لاعب · %s"%[np,hint],-1]
	if ph=="end":
		return [str(A.n),"الجولة خلصت · النتايج ظاهرة",-1]
	if not in_act: return [str(A.n),"بتتفرج على الجولة · هتشارك في اللي بعدها",int(S.get("t",0))]
	if ph=="count": return [str(A.n),_role_text()+" · هنبدأ بعد %d"%int(ceilf(count_t)),int(S.get("t",A.t))]
	return [str(A.n),_run_text(),int(S.get("t",0))]

func _sc_of(id:int)->int: return int((S.get("sc",{}) as Dictionary).get(str(id),0))

func _run_text()->String:
	var ex:Dictionary=S.get("ex",{});var p:Dictionary=A.p;var me:=str(my_id)
	match str(A.eng):
		"race":
			var pg:=int((ex.get("pg",{}) as Dictionary).get(me,0));var total:=int(ex.get("total",1));var ps:Array=ex.get("ps",[])
			var rank:=ps.find(float(my_id))+1 if ps.has(float(my_id)) else 0
			if (ex.get("fin",{}) as Dictionary).has(me): return "خلّصت! المركز %d"%rank
			var cnt:int=(p.rt as Array).size()-1
			return "نقطة %d/%d · المركز %d/%d%s"%[mini(pg+1,total),total,rank,maxi(1,ps.size()),(" · لفة %d/%d"%[pg/cnt+1,int(p.laps)]) if int(p.laps)>1 else ""]
		"gates": return "بوابة %d/%d · مجموع السرعات %d"%[mini(int((ex.get("pg",{}) as Dictionary).get(me,0))+1,int(ex.get("total",1))),int(ex.get("total",1)),_sc_of(my_id)]
		"drift": return "نقطك %d · اضرب درفت!"%int(drift_total)
		"chase":
			var g:Dictionary=p.goal;var d:=int(Vector2(main.player.position.x-float(g.x),main.player.position.z-float(g.z)).length())
			var held:float=float((ex.get("held",{}) as Dictionary).get(me,0.0))
			if team==1: return "امسك الحرامية! قرّب منهم (٢ ث)"
			return "اوصل للهدف! باقي %d م%s"%[d," · ابعد عن البوليس!" if held>.1 else ""]
		"tag":
			var it:=int(ex.get("it",0))
			if it==my_id: return "إنت القطة! امسك حد!%s"%((" · "+str(int(ex.get("fuse",0)))+" ث") if bool(p.get("hot",false)) else "")
			return "اهرب من %s · نقطك %d"%[_nick_of(it),_sc_of(my_id)]
		"hide":
			var stg:String=str(ex.get("stage","hide"))
			if stg=="hide": return ("استنى لحد ما يخلص الوقت · %d ث"%int(ex.get("ht",0))) if team==1 else ("استخبّى بسرعة! %d ث"%int(ex.get("ht",0)))
			return "دوّر عليهم!" if team==1 else "متتلقيش! نقطك %d"%_sc_of(my_id)
		"dm": return "قتلاتك %d/%d"%[int((ex.get("kills",{}) as Dictionary).get(me,0)),int(ex.get("to",15))]
		"tdm":
			var ts:Array=ex.get("ts",[0,0]);return "الأزرق %d - الأحمر %d · أول لـ %d"%[int(ts[0]),int(ts[1]),int(ex.get("to",25))]
		"gun": return "السلاح %d/%d"%[lvl+1,(p.ladder as Array).size()]
		"surv": return "فاضلين %d · الدايرة %d م"%[(ex.get("al",[]) as Array).size(),int(ex.get("zr",0))]
		"koth":
			var occ:=int(ex.get("occ",0))
			return "نقطك %d/%d · %s"%[_sc_of(my_id),int(p.get("win",100)),("التلة بتاعتك!" if occ==my_id else ("التلة مع "+_nick_of(occ) if occ>0 else ("متنازع عليها!" if occ<0 else "ادخل التلة")))]
		"ctf":
			var caps:Array=ex.get("caps",[0,0]);return "الأعلام: أزرق %d - أحمر %d · أول لـ %d"%[int(caps[0]),int(caps[1]),int(p.caps)]
		"collect": return "عملاتك: %d"%_sc_of(my_id)
		"derby": return "فاضل %d عربية · عربيتك %d%%"%[(ex.get("al",[]) as Array).size(),int(maxf(0.0,main.player.car.hp if main.player.car else 0.0))]
		"deliv":
			var holder:=int(ex.get("h",0))
			if holder==my_id: return "وصّل الطرد للنقطة الخضرا!"
			if holder>0: return "%s معاه الطرد · خده منه بسرعة!"%_nick_of(holder) if false else "%s معاه الطرد"%_nick_of(holder)
			return "خد الطرد من النقطة الزرقا · جولة %d/%d"%[int(ex.get("rd",1)),int(p.rounds)]
		"free": return "اتفسّح ودردش!"
	return ""

func rank_line()->String:
	if not active or ph=="idle" or A.is_empty() or not in_act: return ""
	var eng:String=str(A.eng)
	if eng in ["free"]: return ""
	var ids:=[]
	if eng=="race" and (S.get("ex",{}) as Dictionary).has("ps"): ids=(S.ex.ps as Array).map(func(x): return int(x))
	else:
		ids=net.players.keys();ids.sort_custom(func(a,b): return _sc_of(a)>_sc_of(b))
	var out:=[];var my:=ids.find(my_id)+1
	for i in mini(3,ids.size()):
		out.append("%d %s%s"%[i+1,_nick_of(ids[i]),("" if eng=="race" else " "+str(_sc_of(ids[i])))])
	return " · ".join(out)+(("  |  إنت #%d"%my) if my>3 else "")

func map_points()->Array:
	var out:=[]
	if not active: return out
	for id in peers:
		var pr:Dictionary=peers[id];if float(pr.seen)>6.0: continue
		var tmv:=_team_of(int(id))
		out.append([Vector2((pr.pos as Vector3).x,(pr.pos as Vector3).z),TEAM_COL[tmv] if tmv>=0 else Color("#ffd23f"),_nick_of(int(id))])
	return out

# ---------------------------------------------------------------- frame
func update(dt:float):
	if not active: return
	tm+=dt
	# freeze rules
	frozen=false
	if in_act and ph=="count": frozen=true
	if in_act and ph=="run" and str(A.get("eng",""))=="hide" and team==1 and str(S.get("ex",{}).get("stage",""))=="hide": frozen=true
	if ph=="count":
		count_t-=dt
		var c:=int(ceilf(count_t))
		if c!=last_count and c>0 and c<=3 and in_act: last_count=c;main.msg(str(c),"",.9);main.sfx("click")
	_peers_update(dt)
	snap_t+=dt
	if snap_t>=1.0/SNAP_HZ: snap_t=0.0;_snap_out()
	if is_host and H:
		var P:Player=main.player;var c2:=P.car
		H.set_self(my_id,(c2.position if c2 else P.position),(c2.h if c2 else P.yaw),(c2.speed if c2 else Vector2(P.vel.x,P.vel.z).length()),(c2.key if c2 else ""),float(G.hp))
		H.tick(dt)
		if H.ph=="idle" and H.auto and ph=="idle" and net.players.size()>0 and tm>1.0: _auto_next()
	_mods_tick(dt)
	_zone_tick(dt);_ram_tick(dt);_car_watch(dt)
	if respawn_t>=0.0:
		respawn_t-=dt
		if respawn_t<=0.0: _respawn()
	if spectating: _spectate(dt)
	# drift score for the drift challenge
	if in_act and ph=="run" and str(A.get("eng",""))=="drift":
		var cc:Vehicle=main.player.car
		var live:=float(cc.drift_pts) if cc and cc.drift_pts>25.0 else 0.0
		if int(drift_total+live)!=int(last_drift_sent): last_drift_sent=drift_total+live;net.send_to("host",{"k":"dsc","v":int(last_drift_sent)});if is_host and H: H.drift_score(my_id,last_drift_sent)
	# ticker
	ticker_t-=dt
	if l_tick:
		l_tick.visible=ticker_t>0.0 and ticker!="";l_tick.modulate.a=clampf(ticker_t,0.0,1.0)
	if l_rank:
		var rl:=rank_line();l_rank.text=rl;l_rank.visible=rl!=""
	if ph=="run" and in_act: _update_markers(false)
	for k in markers.keys():
		if str(k).begins_with("coin") or str(k).begins_with("flag"): (markers[k] as Node3D).rotate_y(dt*2.5)
	if tm-float(_info_t)>2.0: _info_t=tm;_push_info()

var last_drift_sent:=0.0
var _info_t:=0.0

func on_bank(pts:int):
	if in_act and ph=="run" and str(A.get("eng",""))=="drift": drift_total+=float(pts)*(1.0)

func _spectate(dt:float):
	main.player.cam_lock=true
	var tgt:Node3D=null;var best:=1e9
	for id in peers:
		var pr:Dictionary=peers[id]
		if pr.dead or float(pr.seen)>3.0: continue
		var d:float=(pr.root as Node3D).position.distance_to(main.player.position)
		if d<best: best=d;tgt=pr.root
	var cam:Camera3D=main.cam
	if tgt:
		var base:=tgt.global_position+Vector3(0,1.6,0)
		var want:=base+Vector3(sin(tm*.3)*7.0,3.0,cos(tm*.3)*7.0)
		cam.global_position=cam.global_position.lerp(want,minf(1.0,dt*3.0));cam.look_at(base,Vector3.UP)

# host: start the next activity (random) after a round when "auto" is on
func _auto_next():
	var all:=OCat.all();var cand:=[]
	for a in all:
		if int(a.min)<=net.players.size() and str(a.cat)!="free": cand.append(a)
	if cand.is_empty(): return
	var a:Dictionary=cand[randi()%cand.size()]
	start_activity(str(a.id),[])

func start_activity(id:String,m:Array)->bool:
	if not is_host or H==null: return false
	var a:=OCat.get_act(id)
	if a.is_empty(): return false
	if H.ph!="idle" and H.ph!="end": return false
	if net.players.size()<int(a.min): status.emit("محتاج %d لاعبين على الأقل"%int(a.min),false);return false
	var mm:Array=(a.mods as Array).duplicate()
	for x in m: if not mm.has(x): mm.append(x)
	H.ph="idle";H.start(a,mm)
	return true

func stop_activity():
	if is_host and H: H.stop()
