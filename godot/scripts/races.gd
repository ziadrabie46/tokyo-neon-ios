class_name Races extends Node3D
# Street events (phone app "سباقات"): time-trial races on random routes with bronze / silver / gold medals,
# the drift attack, and passive speed cameras around the city.

const MEDALS:=["برونز","فضة","دهب"]
const MEDAL_MULT:=[1.0,1.7,2.6]
const RACES:=[
	{"k":"s","n":"سباق قصير","d":"6 نقاط تفتيش في الشوارع القريبة","hops":6,"base":4000},
	{"k":"m","n":"سباق متوسط","d":"10 نقاط تفتيش عبر الحارات","hops":10,"base":9000},
	{"k":"l","n":"ماراثون نيون","d":"16 نقطة عبر المدينة كلها","hops":16,"base":20000},
]
const DRIFTS:=[
	{"k":"d1","n":"تسخين الدرفت","d":"اكسب نقط درفت في 90 ثانية","t":90,"need":[2000,5000,10000],"base":3500},
	{"k":"d2","n":"ملك الدرفت","d":"تحدي أصعب: 120 ثانية ونقط أكتر","t":120,"need":[6000,14000,26000],"base":9000},
]
const CAM_AT:=[Vector2i(1,1),Vector2i(3,2),Vector2i(5,1),Vector2i(7,2),Vector2i(2,4),Vector2i(4,5),Vector2i(6,4),Vector2i(8,5),Vector2i(1,7),Vector2i(3,8),Vector2i(5,7),Vector2i(7,8),Vector2i(9,3),Vector2i(9,7)]

var main:Node
var city:City
var ev:={}               # running event
var marker:Node3D
var ring:MeshInstance3D
var beam:MeshInstance3D
var cams:=[]             # [{pos:Vector3, cd:float}]
var flash:ColorRect
var flash_t:=0.0

func setup(m:Node,c:City):
	main=m;city=c
	marker=Node3D.new();add_child(marker)
	beam=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=1.4;cm.bottom_radius=1.4;cm.height=60;cm.cap_top=false;cm.cap_bottom=false;beam.mesh=cm
	var bm:=StandardMaterial3D.new();bm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;bm.albedo_color=Color(.16,.9,1,.22);bm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;bm.cull_mode=BaseMaterial3D.CULL_DISABLED
	beam.material_override=bm;beam.position.y=30;marker.add_child(beam)
	ring=MeshInstance3D.new();var tm:=TorusMesh.new();tm.inner_radius=5.6;tm.outer_radius=6.4;ring.mesh=tm
	var rm:=StandardMaterial3D.new();rm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;rm.albedo_color=Color(.4,2.2,3.0);ring.material_override=rm;add_child(ring)
	marker.visible=false;ring.visible=false
	_build_cams()
	flash=ColorRect.new();flash.color=Color(1,1,1,0);flash.set_anchors_preset(Control.PRESET_FULL_RECT);flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	(main.get("hud") as Control).add_child(flash)

# ------------------------------------------------------------------ speed cameras
func _build_cams():
	var pole:=StandardMaterial3D.new();pole.albedo_color=Color("#8a8d96");pole.metallic=.6;pole.roughness=.5
	var box:=StandardMaterial3D.new();box.albedo_color=Color("#d9dce2");box.roughness=.4
	var lamp:=StandardMaterial3D.new();lamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;lamp.albedo_color=Color(3,1.2,.2)
	for ij in CAM_AT:
		var x:float=City.rc(ij.x)+City.PITCH*.5;var z:float=City.rc(ij.y)
		var c:=Node3D.new();c.position=Vector3(x,0,z+City.ROAD*.5+1.4);add_child(c)
		var p:=MeshInstance3D.new();var pm:=CylinderMesh.new();pm.top_radius=.12;pm.bottom_radius=.16;pm.height=6.4;p.mesh=pm;p.position.y=3.2;p.material_override=pole;c.add_child(p)
		var arm:=MeshInstance3D.new();var am:=BoxMesh.new();am.size=Vector3(.14,.14,3.2);arm.mesh=am;arm.position=Vector3(0,6.3,-1.5);arm.material_override=pole;c.add_child(arm)
		var h:=MeshInstance3D.new();var hm:=BoxMesh.new();hm.size=Vector3(.9,.55,1.2);h.mesh=hm;h.position=Vector3(0,6.2,-3.1);h.material_override=box;c.add_child(h)
		var l:=MeshInstance3D.new();var lm:=SphereMesh.new();lm.radius=.12;lm.height=.24;l.mesh=lm;l.position=Vector3(.3,6.2,-3.72);l.material_override=lamp;c.add_child(l)
		cams.append({"pos":Vector3(x,0,z),"cd":0.0})

func _cams(dt:float,car:Vehicle):
	for cm in cams:
		cm.cd=maxf(0.0,float(cm.cd)-dt)
	if car==null or car.m.type=="plane": return
	var kmh:=absf(car.speed)*3.6
	if kmh<105.0: return
	for cm in cams:
		if float(cm.cd)>0.0: continue
		var d:=Vector2(car.position.x-cm.pos.x,car.position.z-cm.pos.z).length()
		if d<9.0:
			cm.cd=30.0;flash_t=.35
			var pay:=int((kmh-95.0)*25.0)
			G.add_money(pay);G.stat.cams=int(G.stat.get("cams",0))+1;G.save_game()
			main.sfx("check");main.msg("رادار! %d كم/س"%int(kmh),"+¥"+UI.money(pay)+" · رادار رقم %d"%int(G.stat.cams),2.4)

# ------------------------------------------------------------------ events
func active()->bool: return not ev.is_empty()

func _nearest_node(p:Vector3)->Vector2i:
	var i:=clampi(roundi((p.x+City.HALF)/City.PITCH),0,City.N);var j:=clampi(roundi((p.z+City.HALF)/City.PITCH),0,City.N)
	return Vector2i(i,j)

func _can_start()->bool:
	if main.missions.active() or not main.missions.job.is_empty(): main.msg("خلّص اللي في إيدك الأول","",1.6);return false
	if main.extras.busy(): main.extras.stop_gig()
	var c:Vehicle=main.player.car
	if c==null or c.m.type=="plane":
		main._call_car();main.msg("اركب عربيتك وابدأ التحدي من الموبايل تاني","",2.4);return false
	return true

func start_race(def:Dictionary):
	if active(): stop("اتلغى السباق");return
	if not _can_start(): return
	var pp:Vector3=main.player.position
	var n0:=_nearest_node(pp);var i:=n0.x;var j:=n0.y;var back:=-1
	var pts:=[];var total:=Vector2(pp.x,pp.z).distance_to(Vector2(City.rc(i),City.rc(j)))
	for k in int(def.hops):
		var ds:=Vehicle.dirs_at(i,j,back);var d:int=ds[randi()%ds.size()]
		i+=Vehicle.DV[d].x;j+=Vehicle.DV[d].y;back=(d+2)%4
		pts.append(Vector2(City.rc(i),City.rc(j)));total+=City.PITCH
	var gold:=total/24.0+3.0;var silver:=total/19.0+3.0;var bronze:=total/15.0+4.0
	ev={"kind":"race","def":def,"pts":pts,"i":0,"t":0.0,"len":total,"lim":[bronze,silver,gold],"out":0.0}
	_point();main.msg(str(def.n),"الدهب %d ث · الفضة %d ث · البرونز %d ث"%[int(gold),int(silver),int(bronze)],3.4);main.sfx("check")

func start_drift(def:Dictionary):
	if active(): stop("اتلغى التحدي");return
	if not _can_start(): return
	if main.player.car.m.type!="car": main.msg("التحدي ده للعربيات بس","",1.8);return
	ev={"kind":"drift","def":def,"t":float(def.t),"bank":0.0,"out":0.0}
	marker.visible=false;ring.visible=false
	main.msg(str(def.n),"الدهب %d نقطة · الفضة %d · البرونز %d"%[int(def.need[2]),int(def.need[1]),int(def.need[0])],3.4);main.sfx("check")

func stop(why:="",quiet:=false):
	if ev.is_empty(): return
	ev={};marker.visible=false;ring.visible=false
	if why!="" and not quiet: main.msg(why,"",1.8)

func _point():
	var pts:Array=ev.pts
	if ev.i>=pts.size(): return
	var p:Vector2=pts[ev.i];marker.visible=true;marker.position=Vector3(p.x,0,p.y)
	ring.visible=true;ring.position=Vector3(p.x,3.2,p.y);ring.rotation=Vector3(PI/2,0,0)
	if ev.i+1<pts.size(): ring.rotation=Vector3(PI/2,0,0)

func target()->Variant:
	if ev.is_empty() or ev.kind!="race": return null
	var pts:Array=ev.pts
	return pts[ev.i] if ev.i<pts.size() else null

func on_bank(pts:int):
	if not ev.is_empty() and ev.kind=="drift": ev.bank=float(ev.bank)+float(pts)

func drift_score()->int:
	if ev.is_empty() or ev.kind!="drift": return 0
	var live:=0.0;var c:Vehicle=main.player.car
	if c and c.drift_pts>25.0: live=c.drift_pts
	return int(float(ev.bank)+live)

func objective()->Array:
	if ev.is_empty(): return []
	if ev.kind=="race":
		var lim:Array=ev.lim;var t:float=ev.t
		var med:=_medal_now()
		var s:="الدهب %d ث · الفضة %d ث · البرونز %d ث"%[int(lim[2]),int(lim[1]),int(lim[0])]
		return [str(ev.def.n)+" · نقطة %d/%d"%[mini(int(ev.i)+1,(ev.pts as Array).size()),(ev.pts as Array).size()],"%s · الميدالية دلوقتي: %s"%[s,MEDALS[med] if med>=0 else "—"],t]
	var need:Array=ev.def.need;var sc:=drift_score()
	return [str(ev.def.n),"نقطك %d · برونز %d · فضة %d · دهب %d"%[sc,int(need[0]),int(need[1]),int(need[2])],float(ev.t)]

func _medal_now()->int:
	var lim:Array=ev.lim;var t:float=ev.t
	if t<=float(lim[2]): return 2
	if t<=float(lim[1]): return 1
	if t<=float(lim[0]): return 0
	return -1

func _finish(medal:int,score:int=0):
	var def:Dictionary=ev.def;var kind:String=ev.kind;var t:float=ev.t
	var pay:=int(float(def.base)*float(MEDAL_MULT[maxi(0,medal)])) if medal>=0 else 0
	var key:String=str(def.k)
	ev={};marker.visible=false;ring.visible=false
	if medal<0:
		main.msg("خلص الوقت!","ما وصلتش للبرونز · جرّب تاني",2.8);main.sfx("click");return
	G.add_money(pay)
	var old:int=int(G.races.get(key,-1))
	if medal>old: G.races[key]=medal
	if medal==2: G.stat.gold=int(G.stat.get("gold",0))+1
	G.save_game();main.sfx("coin")
	var sub:="+¥"+UI.money(pay)
	if kind=="race": sub+=" · الوقت %.1f ث"%t
	else: sub+=" · %d نقطة"%score
	main.msg("ميدالية "+str(MEDALS[medal])+"!",sub,3.2)

func update(dt:float,pp:Vector3,car:Vehicle):
	if flash_t>0.0:
		flash_t-=dt;flash.color.a=clampf(flash_t/.35,0.0,1.0)*.8
	elif flash.color.a>0.0: flash.color.a=0.0
	_cams(dt,car)
	if ev.is_empty(): return
	if main.missions.active():
		stop("اتلغى التحدي",true);return
	if car==null or car.m.type=="plane":
		ev.out=float(ev.out)+dt
		if float(ev.out)>8.0: stop("سبت العربية · التحدي اتلغى");return
	else: ev.out=0.0
	marker.rotate_y(dt)
	if ev.kind=="race":
		ev.t=float(ev.t)+dt
		var lim:Array=ev.lim
		if float(ev.t)>float(lim[0])+6.0: _finish(-1);return
		var pts:Array=ev.pts;var p:Vector2=pts[ev.i]
		if Vector2(pp.x-p.x,pp.z-p.y).length()<9.0:
			ev.i=int(ev.i)+1;main.sfx("check")
			if ev.i>=pts.size(): _finish(_medal_now())
			else: _point()
	else:
		ev.t=float(ev.t)-dt
		if float(ev.t)<=0.0:
			var sc:=drift_score();var need:Array=ev.def.need
			var m:=-1
			for k in 3:
				if sc>=int(need[k]): m=k
			_finish(m,sc)

func best_txt(k:String)->String:
	var m:int=int(G.races.get(k,-1))
	return ("أحسن ميدالية: "+str(MEDALS[m])) if m>=0 else "لسه ما كسبتش ميدالية"

# ------------------------------------------------------------------ phone menu
func open_menu():
	var box:VBoxContainer=main._open_panel("سباقات وتحديات")
	if active():
		box.add_child(UI.row("إلغاء اللي شغال",str(objective()[0]),"","إلغاء",func(): main._close_panel();stop("اتلغى التحدي"),true))
	main._h3(box,"سباقات الوقت · ميدالية برونز وفضة ودهب · الوقت بيتحسب على عربيتك")
	for d in RACES:
		var def:Dictionary=d
		box.add_child(UI.row(str(def.n),str(def.d)+" · "+best_txt(str(def.k)),"حتى ¥"+UI.money(int(float(def.base)*MEDAL_MULT[2])),"ابدأ",func(): main._close_panel();start_race(def),true))
	main._h3(box,"تحدي الدرفت · نقطك بتزيد كل ما الدرفت يطول ويتسرّع")
	for d in DRIFTS:
		var def2:Dictionary=d
		box.add_child(UI.row(str(def2.n),str(def2.d)+" · "+best_txt(str(def2.k)),"حتى ¥"+UI.money(int(float(def2.base)*MEDAL_MULT[2])),"ابدأ",func(): main._close_panel();start_drift(def2),true))
	main._h3(box,"رادارات السرعة")
	box.add_child(UI.row("رادار طوكيو","14 رادار رمادي على الشوارع · عدّي قدامه بأكتر من 105 كم/س واكسب · اتصوّرت %d مرة"%int(G.stat.get("cams",0)),"","",Callable()))
