class_name Missions extends Node3D
# Story missions (same story as the web version) + side jobs. Kinds: seq, race, chase, collect, flight, escape.

signal message(title:String,sub:String)
signal finished(reward:int)

var main:Node
var city:City
var cur:Dictionary={}      # running mission
var marker:Node3D
var beam:MeshInstance3D
var ring:MeshInstance3D
var items:=[]
var timer:=0.0
var hold:=0.0
var chase_car:Vehicle
var police:=[]
var stars:=0
var escape_t:=0.0
var job:Dictionary={}

func story_list()->Array:
	var P:Dictionary=city.places
	var home:Vector2=P.home
	return [
		{"t":"أهلاً في طوكيو","at":home+Vector2(7,-1),"lines":["{p}! أخيراً وصلت طوكيو. البيت ده بقى بيتك، الأوضة فوق.","p:أخيراً وصلت! المدينة دي جامدة أوي.","عندي طلب صغير: فيه طرد مستنيني في محل في أكيهابارا.","هاته لحد هنا. عربيتك الكيري جنب البيت، اضغط F عشان تركبها."],
			"make":func(): return {"kind":"seq","pts":[{"p":city.spot("akiba"),"t":"استلم الطرد من محل في أكيهابارا"},{"p":home+Vector2(0,-3),"t":"رجّع الطرد عند البيت"}],"timer":0,"reward":3000}},
		{"t":"سباق شينجوكو","at":Vector2(City.rc(2)+12,City.rc(2)+12),"lines":["{p}، الشباب في شينجوكو بيقولوا إنك بطيء.","p:سباق؟ أنا مستعد.","فيه سباق شوارع دلوقتي: 7 نقط تفتيش، ومعاك 95 ثانية.","لو كسبت، هعرّفك على صاحبي كين."],
			"make":func(): return {"kind":"race","pts":route(7,2,2),"timer":95,"reward":5000}},
		{"t":"الحرامي","at":Vector2(City.rc(6)+12,City.rc(2)+12),"lines":["يا {p}! واحد خد شنطة الكاميرا وهرب بعربية!","p:فين راح؟ أنا وراه!","لسه قريب. الحقه وقرّب منه لحد ما يقف.","بس براحة، من غير ما تخبط حد."],
			"make":func(): return {"kind":"chase","timer":80,"reward":6000}},
		{"t":"لقطات طوكيو","at":P.get("cross",Vector2(City.rc(2)+11,City.rc(8)+11)),"lines":["عايزين نعمل ألبوم صور لطوكيو.","p:يلا بينا نصوّر.","عدّي على البوابة الحمرا في الحديقة، وبعدين البرج، وبعدين ارجع التقاطع ده.","وخلي بالك من الشجر في الحديقة، صوره حلوة."],
			"make":func(): return {"kind":"seq","pts":[{"p":P.torii,"t":"صوّر البوابة الحمرا في حديقة يويوغي"},{"p":P.tower,"t":"صوّر برج ميناتو"},{"p":P.get("cross",Vector2(City.rc(2)+11,City.rc(8)+11)),"t":"ارجع صوّر تقاطع شيبويا"}],"timer":0,"reward":4000}},
		{"t":"دروس الطيران","at":P.airport+Vector2(-8,0),"lines":["أهلاً في مطار نيون!","p:طيارة؟! بجد؟","الطيارة دي بقت بتاعتك. W تزوّد السرعة، Shift تطلّع، Space تنزّل، وA وD تميل.","عدّي من كل الحلقات في السما، وبعدين انزل على الممر بالراحة."],
			"make":func(): return {"kind":"flight","give":"plane","pts":rings(),"timer":0,"reward":9000}},
		{"t":"سوء تفاهم","at":Vector2(City.rc(5)+12,City.rc(7)+12),"lines":["{p}… فيه سوء تفاهم. الشرطة فاكرين عربيتنا عربية تانية.","p:حاضر… بس متقلقيش.","لحد ما نوضّح، ابعد عنهم لحد ما النجوم تختفي.","وأنا هكلمهم وأفهّمهم."],
			"make":func(): return {"kind":"escape","timer":0,"reward":7000}},
		{"t":"سباق الموتوسيكلات","at":Vector2(City.rc(7)+12,City.rc(8)+12),"lines":["النهارده سباق الموتوسيكلات في غينزا.","p:موتوسيكل؟ ده أنا بحبهم.","جبتلك الكافيه ريسر، اركبه.","10 نقط تفتيش في 120 ثانية. يلا!"],
			"make":func(): return {"kind":"race","give":"caferacer","pts":route(10,7,8),"timer":120,"reward":11000}},
		{"t":"مهرجان المعبد","at":P.shrine+Vector2(3,0),"lines":["{p}! النهارده مهرجان معبد أساكوسا.","p:6 فوانيس؟ سهلة.","الكاهن وزّع 6 فوانيس دهبي في أماكن مختلفة في المدينة.","لمّهم كلهم في 150 ثانية ورجّعهم هنا للمعبد."],
			"make":func(): return {"kind":"collect","pts":collect_pts(6),"timer":150,"after":{"p":P.shrine,"t":"رجّع الفوانيس للمعبد"},"reward":12000}},
		{"t":"أتوبيس الفريق","at":P.gas+Vector2(0,3),"lines":["يا {p}، أتوبيس فريق الكورة عطل عند البنزينة!","p:الفريق في أمان معايا.","الفريق ركب أتوبيس المدينة اللي جنبك، وصّلهم للملعب قبل الماتش.","الأتوبيس تقيل، هدّي في الملفات."],
			"make":func(): return {"kind":"seq","give":"bus","pts":[{"p":P.stadium,"t":"وصّل الفريق لملعب طوكيو","time":110}],"timer":0,"reward":13000}},
		{"t":"غروب أودايبا","at":home+Vector2(7,-1),"lines":["{p}، عمرك ركبت العجلة الكبيرة في أودايبا؟","p:أودايبا؟ يلا بينا.","تعالى نروح الشط نتفرج على المنظر.","ركّبني معاك ويلا قبل ما نتأخر!"],
			"make":func(): return {"kind":"seq","pts":[{"p":P.beach,"t":"وصّل {f} للشط","time":150},{"p":P.ferris+Vector2(-16,8),"t":"اقف مع {f} واتفرجوا على العجلة الكبيرة","hold":4}],"timer":0,"reward":15000,"ride":true}},
		{"t":"ليلة البرج","at":home+Vector2(7,-1),"lines":["{p}… النهارده آخر ليلة قبل ما أسافر.","p:أكيد. يلا بينا.","عايز أشوف طوكيو من فوق البرج معاك.","خدني بالعربية، ولازم نوصل قبل ما الأسانسير يقفل!"],
			"make":func(): return {"kind":"seq","pts":[{"p":P.tower,"t":"وصّل {f} للبرج","time":110}],"timer":0,"reward":20000,"ride":true,
				"end":["شوف المنظر ده… طوكيو كلها منورة.","خد مفتاح الهيزر تيربو، هدية مني. هتلاقيها في جراجك.","وعد: هنكمّل المغامرات لما أرجع."],"gift":"hazer"}},
	]

const SIDEJOBS:=[
	{"t":"رامن سخن","from":"shinjuku","to":"shibuya","pay":1800,"a":"استلم طلب الرامن من مطعم في شينجوكو","b":"وصّل الرامن لشيبويا قبل ما يبرد"},
	{"t":"زبون مستعجل","from":"shibuya","to":"ginza","pay":2200,"a":"خد الزبون من جنب تقاطع شيبويا","b":"وصّله لمحل الساعات في غينزا"},
	{"t":"طرد إلكترونيات","from":"akiba","to":"roppongi","pay":2000,"a":"استلم الطرد من محل في أكيهابارا","b":"سلّمه لمكتب في روبونغي"},
	{"t":"كلب تايه","from":"park","to":"shinjuku","pay":2400,"a":"لاقي الكلب التايه في الحديقة","b":"رجّعه لصاحبه في شينجوكو"},
	{"t":"ورد الساكورا","from":"park","to":"akiba","pay":1500,"a":"خد بوكيه الساكورا من الحديقة","b":"سلّمه لكافيه في أكيهابارا"},
	{"t":"ضيف البرج","from":"ginza","to":"tower","pay":2400,"a":"استقبل الضيف من غينزا","b":"وصّله لبرج ميناتو"},
	{"t":"تصوير المعبد","from":"roppongi","to":"shrine","pay":2600,"a":"خد المصوّر من روبونغي","b":"وصّله لمعبد أساكوسا"},
	{"t":"مشجع متأخر","from":"akiba","to":"stadium","pay":2800,"a":"خد المشجع من أكيهابارا","b":"وصّله للملعب قبل الماتش"},
]

func setup(m:Node,c:City):
	main=m;city=c
	marker=Node3D.new();add_child(marker)
	beam=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=1.6;cm.bottom_radius=1.6;cm.height=60;cm.cap_top=false;cm.cap_bottom=false;beam.mesh=cm
	var bm:=StandardMaterial3D.new();bm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;bm.albedo_color=Color(1,.82,.25,.22);bm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;bm.cull_mode=BaseMaterial3D.CULL_DISABLED
	beam.material_override=bm;beam.position.y=30;marker.add_child(beam)
	ring=MeshInstance3D.new();var tm:=TorusMesh.new();tm.inner_radius=5.4;tm.outer_radius=6.2;ring.mesh=tm
	var rm:=StandardMaterial3D.new();rm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;rm.albedo_color=Color(2.5,2,.6);ring.material_override=rm;ring.rotation.x=PI/2;add_child(ring);ring.visible=false
	marker.visible=false

# ---- helpers ----
func route(n:int,i0:int,j0:int)->Array:
	var pts:=[];var i:=i0;var j:=j0;var back:=-1
	for k in n:
		var ds:=Vehicle.dirs_at(i,j,back);var d:int=ds[randi()%ds.size()]
		i+=Vehicle.DV[d].x;j+=Vehicle.DV[d].y;back=(d+2)%4
		pts.append({"p":Vector2(City.rc(i),City.rc(j)),"t":"عدّي من نقطة التفتيش"})
	return pts

func rings()->Array:
	var a:Vector2=city.places.airport;var pts:=[]
	var base:=Vector3(a.x-150,0,City.AF.rz)
	var path:=[Vector3(base.x+260,40,base.z),Vector3(300,70,200),Vector3(100,90,-200),Vector3(-250,80,-250),Vector3(-300,60,200),Vector3(-120,30,City.AF.rz),Vector3(40,2,City.AF.rz)]
	for i in path.size(): pts.append({"p3":path[i],"p":Vector2(path[i].x,path[i].z),"t":"عدّي من الحلقة" if i<path.size()-1 else "انزل على الممر بالراحة"})
	return pts

func collect_pts(n:int)->Array:
	var a:=[]
	for i in n: a.append({"p":city.spot(["shinjuku","akiba","shibuya","ginza","roppongi","park"][randi()%6]),"t":"لمّ الفوانيس الدهبي"})
	return a

# ---- life cycle ----
func active()->bool: return not cur.is_empty()

func start(def:Dictionary,is_story:=true):
	cur=(def.make as Callable).call();cur["def"]=def;cur["story"]=is_story;cur["i"]=0;timer=float(cur.get("timer",0));hold=0.0
	if cur.has("give"): main.give_vehicle(cur.give,true)
	match cur.kind:
		"chase": _spawn_thief()
		"collect": _spawn_items()
		"escape": _start_escape()
	_point()

func _point():
	var k:String=cur.kind
	if k=="collect":
		message.emit(def_t(),"لمّ %d فوانيس" % items.size());return
	if k=="chase" or k=="escape": return
	var pts:Array=cur.pts
	if cur.i>=pts.size(): _done();return
	var pt:Dictionary=pts[cur.i]
	if pt.has("time"): timer=float(pt.time)
	marker.visible=true;var p:Vector2=pt.p;marker.position=Vector3(p.x,0,p.y)
	ring.visible=k=="flight" or k=="race"
	if pt.has("p3"): ring.position=pt.p3;ring.rotation=Vector3(PI/2,0,0)
	elif ring.visible: ring.position=Vector3(p.x,3.2,p.y)

func def_t()->String: return str(cur.def.t) if cur.has("def") else ""

func objective()->String:
	if cur.is_empty():
		return str(job.get("txt","")) if not job.is_empty() else ""
	var k:String=cur.kind
	if k=="chase": return "الحق الحرامي وقرّب منه"
	if k=="escape": return "ابعد عن الشرطة لحد ما النجوم تختفي (%d نجوم)"%stars
	if k=="collect":
		var left:=0
		for it in items: if (it as Node3D).visible: left+=1
		if left==0 and cur.has("after"): return main.fmt(str(cur.after.t))
		return "لمّ الفوانيس الدهبي: فاضل %d"%left
	var pts:Array=cur.pts
	if cur.i<pts.size(): return main.fmt(str(pts[cur.i].t))+("  (%d/%d)"%[cur.i+1,pts.size()] if k=="race" or k=="flight" else "")
	return ""

func target()->Variant:
	if not job.is_empty(): return job.p
	if cur.is_empty(): return null
	if cur.kind=="chase" and chase_car: return Vector2(chase_car.position.x,chase_car.position.z)
	if cur.kind=="collect":
		for it in items:
			if (it as Node3D).visible: return Vector2(it.position.x,it.position.z)
		return cur.after.p if cur.has("after") else null
	if cur.kind=="escape": return null
	var pts:Array=cur.pts
	return pts[cur.i].p if cur.i<pts.size() else null

func update(dt:float,pp:Vector3,in_car:bool,car:Vehicle):
	beam.rotate_y(dt)
	if not job.is_empty(): _job(dt,pp,in_car);return
	if cur.is_empty(): return
	if timer>0:
		timer-=dt
		if timer<=0: fail("خلص الوقت!");return
	var k:String=cur.kind
	match k:
		"seq","race","flight":
			var pts:Array=cur.pts;var pt:Dictionary=pts[cur.i]
			var p:Vector2=pt.p;var d:=Vector2(pp.x-p.x,pp.z-p.y).length()
			var r:=8.0 if k=="race" else (12.0 if k=="flight" else 5.0)
			if k=="flight" and pt.has("p3"): d=pp.distance_to(pt.p3)
			if d<r:
				if pt.has("hold"):
					hold+=dt
					if hold<float(pt.hold): return
				hold=0;cur.i+=1;main.sfx("check")
				if k=="flight" and cur.i>=pts.size() and car and absf(car.speed)>30: fail("هبوط جامد!");return
				_point()
		"chase":
			if not chase_car: return
			var d:=Vector2(pp.x-chase_car.position.x,pp.z-chase_car.position.z).length()
			if d<7 and in_car:
				hold+=dt
				if hold>2.0: chase_car.ai={};chase_car.speed=0;chase_car.parked=true;_done()
			else: hold=maxf(0,hold-dt*.5)
			if d>260: fail("الحرامي هرب!")
		"collect":
			var left:=0
			for it in items:
				var n:Node3D=it
				if not n.visible: continue
				n.rotate_y(dt*2)
				if Vector2(pp.x-n.position.x,pp.z-n.position.z).length()<3.5: n.visible=false;main.sfx("check")
				else: left+=1
			if left==0:
				if cur.has("after"):
					marker.visible=true;var a:Vector2=cur.after.p;marker.position=Vector3(a.x,0,a.y)
					if Vector2(pp.x-a.x,pp.z-a.y).length()<6: _done()
				else: _done()
		"escape":
			var near:=999.0
			for pc in police: near=minf(near,Vector2(pp.x-pc.position.x,pp.z-pc.position.z).length())
			if near>120: escape_t+=dt
			else: escape_t=0
			if escape_t>4 and stars>0: stars-=1;escape_t=0
			if stars<=0: _clear_police();_done()

func _done():
	var reward:int=int(cur.get("reward",0))
	if G.char_id=="lojeh": reward=int(reward*1.5)
	marker.visible=false;ring.visible=false
	var was_story:bool=cur.story;var def:Dictionary=cur.get("def",{})
	for it in items: it.queue_free()
	items.clear()
	if chase_car: chase_car.queue_free();chase_car=null
	var gift:String=cur.get("gift","")
	cur={}
	G.add_money(reward)
	if was_story: G.story+=1
	if gift!="" and not G.owned.has(gift): G.owned.append(gift)
	G.save_game()
	message.emit("المهمة خلصت!","+¥%s"%main.money_txt(reward))
	finished.emit(reward)
	if def.has("make"):
		var probe:Dictionary=(def.make as Callable).call()
		if probe.has("end"): main.dialog(probe.end,null)

func fail(why:String):
	message.emit("المهمة فشلت",why)
	marker.visible=false;ring.visible=false
	for it in items: it.queue_free()
	items.clear()
	if chase_car: chase_car.queue_free();chase_car=null
	_clear_police();cur={};job={}

func _spawn_thief():
	var v:=Vehicle.new();main.world.add_child(v);v.setup("hazer",city);v.ai_init()
	var pp:Vector3=main.player.position
	# start on a lane near the player
	for t in 30:
		v.ai_init()
		var d:=Vector2(v.position.x-pp.x,v.position.z-pp.z).length()
		if d>40 and d<90: break
	v.ai.cruise=19.0;chase_car=v;main.cars.append(v)

func _spawn_items():
	for pt in cur.pts:
		var n:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=.6;sm.height=1.4;n.mesh=sm
		var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(3,2.2,.5);n.material_override=m
		var p:Vector2=pt.p;n.position=Vector3(p.x,1.6,p.y);add_child(n);items.append(n)
		var l:=OmniLight3D.new();l.light_color=Color("#ffd23f");l.omni_range=8;l.light_energy=2;n.add_child(l)

func _start_escape():
	stars=3;escape_t=0
	var pp:Vector3=main.player.position
	for i in 3:
		var v:=Vehicle.new();main.world.add_child(v);v.setup("police",city)
		var a:=randf()*TAU;var p:=Vector2(pp.x+cos(a)*70,pp.z+sin(a)*70)
		for t in 20:
			if not city.solid(p.x,p.y,2): break
			a=randf()*TAU;p=Vector2(pp.x+cos(a)*70,pp.z+sin(a)*70)
		v.position=Vector3(p.x,0,p.y);v.h=atan2(pp.x-p.x,pp.z-p.y);v.set_meta("cop",true);police.append(v);main.cars.append(v)

func _clear_police():
	for v in police:
		main.cars.erase(v);v.queue_free()
	police.clear();stars=0

func police_drive(dt:float,pp:Vector3,wet:float):
	for v in police:
		var to:=Vector2(pp.x-v.position.x,pp.z-v.position.z)
		var want:=atan2(to.x,to.y);var diff:=wrapf(want-v.h,-PI,PI)
		var thr:=1.0 if to.length()>8 else 0.0
		v.drive(thr*.92,clampf(diff*2.0,-1,1),absf(diff)>1.2 and absf(v.speed)>12,dt,wet)

# ---- side jobs ----
func start_job():
	if active(): return
	var j:Dictionary=SIDEJOBS[randi()%SIDEJOBS.size()]
	var a:=_place_of(j.from);var b:=_place_of(j.to)
	job={"def":j,"stage":0,"p":a,"b":b,"txt":j.a,"t":0.0}
	marker.visible=true;marker.position=Vector3(a.x,0,a.y)
	message.emit("شغلانة: "+j.t,j.a)

func _place_of(k:String)->Vector2:
	if city.places.has(k) and not ["park"].has(k): return city.places[k]
	return city.spot(k)

func _job(dt:float,pp:Vector3,in_car:bool):
	var p:Vector2=job.p
	if Vector2(pp.x-p.x,pp.z-p.y).length()<6:
		if job.stage==0:
			job.stage=1;job.p=job.b;job.txt=job.def.b;var b:Vector2=job.b;marker.position=Vector3(b.x,0,b.y);main.sfx("check")
			message.emit(job.def.t,job.def.b)
		else:
			var pay:int=int(job.def.pay);G.add_money(pay);G.jobs_done+=1;G.save_game()
			message.emit("الشغلانة خلصت!","+¥%s"%main.money_txt(pay));job={};marker.visible=false
