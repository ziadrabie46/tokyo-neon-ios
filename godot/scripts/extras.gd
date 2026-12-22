class_name Extras extends Node3D
# The big update: phone, taxi + delivery shifts, Neon garage (engine / nitro / neon / paint), properties with daily
# income, 30 hidden lucky cats, achievements, car radio, photo mode and a daily reward.

var main:Node
var city:City

# ================================================================ data
const ACH:=[
	["taxi1","أول زبون","وصّلت أول زبون بالتاكسي",1000],
	["taxi10","سواق تاكسي محترف","وصّلت 10 زباين",5000],
	["deliv1","أول أوردر","وصّلت أول طلب ديليفري",1000],
	["deliv10","ديليفري الصاروخ","وصّلت 10 طلبات",5000],
	["cat1","قطة الحظ","لقيت أول قطة حظ دهبي",500],
	["cat10","صياد القطط","لقيت 10 قطط حظ",5000],
	["cat30","كل القطط!","لقيت كل قطط الحظ الـ30",30000],
	["prop1","أول عقار","اشتريت أول عقار في طوكيو",3000],
	["prop6","إمبراطور العقارات","بقيت مالك كل العقارات",50000],
	["tune1","إيد الميكانيكي","عدّلت عربيتك في ورشة نيون",1500],
	["nitro","نيترو!","استخدمت النيترو لأول مرة",1000],
	["speed","أسرع من الريح","وصلت 200 كم/س",4000],
	["drift","ملك الدرفت","درفت 1000 متر في المجموع",5000],
	["dist","لفّيت طوكيو","سوقت 100 كيلو في المجموع",8000],
	["rich","مليونير","معاك مليون ين في جيبك",10000],
	["photo","مصوّر طوكيو","خدت أول صورة في وضع التصوير",1000],
	["radio","دي جي","شغلت الراديو في العربية",500],
	["story","طوكيو بتاعتك","خلّصت القصة الأساسية",5000],
	["wedding","ألف مبروك","خلّصت الفصل التالت (الفرح)",8000],
	["ch4","ملك الليل","خلّصت الفصل الرابع",20000],
	["streak7","أسبوع ورا أسبوع","دخلت اللعبة 7 أيام ورا بعض",7000],
	["kills50","ما تتهزش","هزمت 50 من العصابات",6000],
	["race1","أول ميدالية","كسبت أول ميدالية في سباق أو تحدي",2500],
	["gold3","سواق دهبي","كسبت 3 ميداليات دهب",12000],
	["cams10","ضحية الرادار","اتصوّرت من 10 رادارات",6000],
	["ch5","ملوك الأسفلت","خلّصت الفصل الخامس",30000],
	["wk","شاعر الشارع","خلّصت كل مهمات الشارع الست",30000],
	["lan6","جامع الفوانيس","لقيت 6 فوانيس مخفية في طوكيو",8000],
	["lan24","سيد الفوانيس","لقيت كل فوانيس طوكيو المخفية",40000],
	["storm","ابن العاصفة","سوقت في عاصفة برق",3000],
	["tune9","ميكانيكي الأحلام","ركّبت كل ترقيات العربية (موتور وإطارات وفرامل ومساعدين)",15000],
]
const PROPS:=[
	{"k":"apt","n":"شقة في شيبويا","d":"shibuya","pr":60000,"inc":2500},
	{"k":"cafe","n":"كافيه في أكيهابارا","d":"akiba","pr":90000,"inc":4000},
	{"k":"ramen","n":"مطعم رامن في شينجوكو","d":"shinjuku","pr":120000,"inc":5500},
	{"k":"garage","n":"جراج عربيات في روبونغي","d":"roppongi","pr":150000,"inc":7000},
	{"k":"bar","n":"كافيتريا على الشط","d":"beach","pr":220000,"inc":9500},
	{"k":"pent","n":"بنتهاوس في غينزا","d":"ginza","pr":500000,"inc":21000},
]
const STATIONS:=[["","الراديو مقفول"],["neon","نيون إف إم · سينث ويف"],["lofi","طوكيو لو-فاي · هادي"],["cairo","كايرو بيت · شعبي إلكترو"]]
const PAINT:=[["","الأصلي"],["#c8102e","أحمر"],["#111317","أسود"],["#f2f2f2","أبيض"],["#1f5fd6","أزرق"],["#f0c419","أصفر"],["#7a2fd0","بنفسجي"],["#9aa3ad","فضي"]]
const NEON:=[["","بدون"],["#ff2e88","بينك"],["#29e7ff","سماوي"],["#b56bff","بنفسجي"],["#7cff6b","أخضر"],["#ffd23f","دهبي"]]
const ENG_PR:=[8000,18000,35000]
const NITRO_PR:=25000
const TYRE_PR:=[6000,14000,28000]
const BRK_PR:=[5000,12000,24000]
const SUSP_PR:=[5000,12000,24000]

var garage_p:=Vector2.ZERO
var cats:=[]            # [{n:Node3D, i:int}]
var lans:=[]            # hidden lanterns [{n,i,p}]
var prop_pos:={}        # k -> Vector2
var prop_tags:={}       # k -> Label3D
var gig:={}             # running taxi / delivery shift
var gig_mark:Node3D
var radio:AudioStreamPlayer
var radio_streams:={}
var toast:PanelContainer
var toast_q:=[]
var toast_t:=0.0
var tick:=0.0
# photo mode
var photo:=false
var ph_ui:Control
var ph_filter:ColorRect
var ph_cam:={"yaw":0.0,"pitch":-.2,"dist":5.0,"h":1.4}
var ph_drag:=Vector2(-1,-1)
var ph_f:=0
const FILTERS:=[["عادي",""],["دافي","warm"],["أبيض وأسود","bw"],["نيون","neon"],["سينما","cine"]]

func setup(m:Node,c:City):
	main=m;city=c
	garage_p=Vector2(city.places.get("gas",Vector2(City.bc(7),City.bc(5))))+Vector2(0,-6)
	city.places["garage"]=garage_p
	_place_props();_spawn_cats();_spawn_lans()
	gig_mark=_pillar(Color(1,.8,.15));gig_mark.visible=false;add_child(gig_mark)
	radio=AudioStreamPlayer.new();radio.volume_db=-8;add_child(radio)
	_build_toast()
	# 3D sign over the garage
	var lb:=_sign("ورشة نيون · تيونينج","#b56bff");lb.position=Vector3(garage_p.x,4.2,garage_p.y);add_child(lb)

func _sign(t:String,col:String,size:=56)->Label3D:
	var l:=Label3D.new();l.text=t;UI.fonts();l.font=UI.font_k;l.font_size=size;l.pixel_size=.01;l.modulate=Color(col);l.outline_size=10
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED;l.no_depth_test=false
	return l

func _pillar(col:Color)->Node3D:
	var n:=Node3D.new()
	var mi:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=1.4;cm.bottom_radius=1.4;cm.height=40;cm.cap_top=false;cm.cap_bottom=false;mi.mesh=cm
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(col.r,col.g,col.b,.22);m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	mi.material_override=m;mi.position.y=20;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.add_child(mi)
	return n

# a sidewalk point in a district (deterministic for a given rng)
func _walk_spot(rng:RandomNumberGenerator,d:String)->Vector2:
	var bs:=[]
	for b in city.blocks:
		if d=="" or b.d==d: bs.append(b)
	if bs.is_empty(): bs=city.blocks
	for t in 60:
		var b:Dictionary=bs[rng.randi()%bs.size()]
		var side:=rng.randi()%4;var o:=City.HL+1.6;var a:=rng.randf_range(-28,28)
		var p:Vector2=Vector2(float(b.cx),float(b.cz))+[Vector2(o,a),Vector2(-o,a),Vector2(a,o),Vector2(a,-o)][side]
		if not city.solid(p.x,p.y,.7): return p
	var b2:Dictionary=bs[0];return Vector2(float(b2.cx)+City.HL+1.6,float(b2.cz))

# ================================================================ properties
func _place_props():
	var rng:=RandomNumberGenerator.new();rng.seed=7331
	for P in PROPS:
		var p:Vector2
		if P.d=="beach": p=Vector2(City.BEACH.x0+8,float(city.places.beach.y)+30)
		else: p=_walk_spot(rng,str(P.d))
		prop_pos[P.k]=p
		var post:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(.12,2.2,.12);post.mesh=bm;post.position=Vector3(p.x,1.1,p.y);add_child(post)
		var bd:=MeshInstance3D.new();var bb:=BoxMesh.new();bb.size=Vector3(1.4,.8,.06);bd.mesh=bb;bd.position=Vector3(p.x,2.2,p.y)
		var bmat:=StandardMaterial3D.new();bmat.albedo_color=Color("#2e9a7a");bmat.emission_enabled=true;bmat.emission=Color("#2e9a7a");bmat.emission_energy_multiplier=.8;bd.material_override=bmat;add_child(bd)
		var l:=_sign("",  "#7cffb0",40);l.pixel_size=.0065;l.position=Vector3(p.x,3.1,p.y);add_child(l);prop_tags[P.k]=l
	_prop_labels()

func _prop_labels():
	for P in PROPS:
		var l:Label3D=prop_tags[P.k]
		if G.props.has(P.k): l.text=str(P.n)+"\nملكك · +¥"+UI.money(int(P.inc))+" كل يوم";l.modulate=Color("#7cff6b")
		else: l.text=str(P.n)+"\nللبيع · ¥"+UI.money(int(P.pr));l.modulate=Color("#ffd23f")

func prop_near(pp:Vector3)->String:
	for k in prop_pos:
		var p:Vector2=prop_pos[k]
		if Vector2(pp.x-p.x,pp.z-p.y).length()<3.2: return str(k)
	return ""

func _pdef(k:String)->Dictionary:
	for P in PROPS:
		if P.k==k: return P
	return {}

func open_prop(k:String):
	var P:=_pdef(k);var box:VBoxContainer=main._open_panel(str(P.n))
	var own:bool=G.props.has(k)
	box.add_child(UI.row(str(P.n),"دخل كل يوم في اللعبة: ¥"+UI.money(int(P.inc))+" · بيتحط في رصيدك لوحده","" if own else "¥"+UI.money(int(P.pr)),"ملكك" if own else "اشتري",func():
		if own: return
		if G.money<int(P.pr): main.msg("الفلوس مش مكفية","",1.5);return
		G.add_money(-int(P.pr));G.props.append(k);G.save_game();_prop_labels();main.sfx("coin");main._close_panel()
		main.msg("مبروك! اشتريت "+str(P.n),"+¥"+UI.money(int(P.inc))+" كل يوم",3.0),(not own) and G.money>=int(P.pr)))
	var tot:=0
	for q in PROPS: if G.props.has(q.k): tot+=int(q.inc)
	main._h3(box,"دخلك اليومي من العقارات: ¥"+UI.money(tot))

func _pay_day():
	if G.last_pay_day<0: G.last_pay_day=G.day;return
	if G.day==G.last_pay_day: return
	var days:=mini(3,G.day-G.last_pay_day);G.last_pay_day=G.day
	var tot:=0
	for P in PROPS: if G.props.has(P.k): tot+=int(P.inc)
	if tot>0 and days>0:
		G.add_money(tot*days);main.sfx("coin");main.msg("دخل العقارات","+¥"+UI.money(tot*days),3.0);G.save_game()

# ================================================================ lucky cats
func _cat_mesh()->Node3D:
	var root:=Node3D.new()
	var gold:=StandardMaterial3D.new();gold.albedo_color=Color("#f3c623");gold.metallic=.9;gold.roughness=.25;gold.emission_enabled=true;gold.emission=Color("#8a6200");gold.emission_energy_multiplier=.9
	var red:=StandardMaterial3D.new();red.albedo_color=Color("#d0202a");red.emission_enabled=true;red.emission=Color("#600000")
	var sp:=func(r:float,p:Vector3,m:Material,sc:=Vector3.ONE):
		var mi:=MeshInstance3D.new();var s:=SphereMesh.new();s.radius=r;s.height=r*2;s.radial_segments=16;s.rings=8;mi.mesh=s;mi.position=p;mi.scale=sc;mi.material_override=m;root.add_child(mi)
	sp.call(.26,Vector3(0,.28,0),gold,Vector3(1,1.05,.9))
	sp.call(.21,Vector3(0,.66,.02),gold)
	sp.call(.07,Vector3(-.2,.36,.12),gold)
	sp.call(.075,Vector3(.21,.86,.06),gold)          # raised paw
	sp.call(.05,Vector3(0,.5,.21),red)               # bell
	var arm:=MeshInstance3D.new();var cy:=CylinderMesh.new();cy.top_radius=.055;cy.bottom_radius=.065;cy.height=.3;cy.radial_segments=10;cy.rings=0;arm.mesh=cy;arm.position=Vector3(.21,.7,.05);arm.material_override=gold;root.add_child(arm)
	for s in [-1,1]:
		var e:=MeshInstance3D.new();var pm:=PrismMesh.new();pm.size=Vector3(.12,.14,.08);e.mesh=pm;e.position=Vector3(s*.12,.86,0);e.rotation.z=-s*.25;e.material_override=gold;root.add_child(e)
	return root

func _spawn_cats():
	var rng:=RandomNumberGenerator.new();rng.seed=4242
	var ds:=["shinjuku","akiba","shibuya","ginza","roppongi","park","tower","shrine","stadium","museum","skytree"]
	var pts:=[]
	for i in 26: pts.append(_walk_spot(rng,str(ds[i%ds.size()])))
	# a few special ones
	pts.append(Vector2(City.BEACH.x0+20,float(city.places.beach.y)-40))
	pts.append(Vector2(City.PIER.x1-6,City.PIER.z))
	pts.append(Vector2(City.AF.x0+30,City.AF.z0+20))
	pts.append(Vector2(city.places.home)+Vector2(-6,-2))
	for i in pts.size():
		var p:Vector2=pts[i]
		var n:=_cat_mesh();n.scale=Vector3.ONE*1.3;n.position=Vector3(p.x,city.ground_y(p.x,p.y)+.05,p.y);add_child(n);Chars.vrange(n,70.0)
		n.visible=not G.cats.has(i)
		cats.append({"n":n,"i":i,"p":p})

func _cats(dt:float,pp:Vector3):
	var t:=Time.get_ticks_msec()/1000.0
	for c in cats:
		var n:Node3D=c.n
		if G.cats.has(int(c.i)): n.visible=false;continue
		var d:=Vector2(pp.x-float(c.p.x),pp.z-float(c.p.y)).length()
		n.visible=d<150
		if not n.visible: continue
		n.rotation.y=t*1.6+float(c.i);n.position.y=city.ground_y(c.p.x,c.p.y)+.15+sin(t*3+float(c.i))*.08
		if d<2.4 and main.interiors.inside==null:
			G.cats.append(int(c.i));n.visible=false;G.stat.cats=G.cats.size()
			main.fx.sparks(n.position+Vector3(0,.5,0),20,5);main.sfx("coin")
			var bonus:=1000
			var msg2:="+¥1,000 · %d من %d"%[G.cats.size(),cats.size()]
			if G.cats.size()%10==0: bonus+=10000;msg2="مكافأة! +¥11,000 · %d من %d"%[G.cats.size(),cats.size()]
			G.add_money(bonus);main.msg("لقيت قطة حظ دهبي!",msg2,2.6);G.save_game()

# ================================================================ hidden lanterns (24 across Tokyo)
func _lantern_mesh()->Node3D:
	var root:=Node3D.new()
	var red:=StandardMaterial3D.new();red.albedo_color=Color("#e0301c");red.emission_enabled=true;red.emission=Color("#ff5a1a");red.emission_energy_multiplier=2.2;red.roughness=.6
	var gold:=StandardMaterial3D.new();gold.albedo_color=Color("#f3c623");gold.metallic=.8;gold.roughness=.3;gold.emission_enabled=true;gold.emission=Color("#8a6200");gold.emission_energy_multiplier=.8
	var body:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=.34;sm.height=.78;sm.radial_segments=14;sm.rings=8;body.mesh=sm;body.position=Vector3(0,1.15,0);body.material_override=red;root.add_child(body)
	for y in [1.52,.78]:
		var cap:=MeshInstance3D.new();var cy:=CylinderMesh.new();cy.top_radius=.16;cy.bottom_radius=.16;cy.height=.07;cy.radial_segments=10;cy.rings=0;cap.mesh=cy;cap.position=Vector3(0,y,0);cap.material_override=gold;root.add_child(cap)
	var tas:=MeshInstance3D.new();var tc:=CylinderMesh.new();tc.top_radius=.01;tc.bottom_radius=.05;tc.height=.32;tc.radial_segments=6;tc.rings=0;tas.mesh=tc;tas.position=Vector3(0,.58,0);tas.material_override=gold;root.add_child(tas)
	# a faint beam so a lantern can be spotted from across a street
	var bm:=MeshInstance3D.new();var bc:=CylinderMesh.new();bc.top_radius=.05;bc.bottom_radius=.22;bc.height=12.0;bc.radial_segments=8;bc.rings=0;bm.mesh=bc;bm.position=Vector3(0,7.0,0)
	var mm:=StandardMaterial3D.new();mm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mm.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;mm.albedo_color=Color(1.0,.45,.12,.16);mm.cull_mode=BaseMaterial3D.CULL_DISABLED;bm.material_override=mm;bm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(bm)
	return root

func _spawn_lans():
	var rng:=RandomNumberGenerator.new();rng.seed=9191
	var ds:=["shinjuku","akiba","shibuya","ginza","roppongi","park","tower","shrine","stadium","museum","skytree","beach"]
	for i in 24:
		var p:Vector2=_walk_spot(rng,str(ds[i%ds.size()]))
		if i==23: p=Vector2(City.PIER.x1-10,City.PIER.z)
		var n:=_lantern_mesh();n.position=Vector3(p.x,city.ground_y(p.x,p.y)+.02,p.y);add_child(n);Chars.vrange(n,120.0)
		n.visible=not G.lan.has(i)
		lans.append({"n":n,"i":i,"p":p})

func _lans(dt:float,pp:Vector3):
	var t:=Time.get_ticks_msec()/1000.0
	for c in lans:
		var n:Node3D=c.n
		if G.lan.has(int(c.i)): n.visible=false;continue
		var d:=Vector2(pp.x-float(c.p.x),pp.z-float(c.p.y)).length()
		n.visible=d<150
		if not n.visible: continue
		n.rotation.y=t*.9+float(c.i);n.position.y=city.ground_y(c.p.x,c.p.y)+.02+absf(sin(t*2.2+float(c.i)))*.12
		if d<2.6 and main.interiors.inside==null: _take_lantern(c)

func _take_lantern(c:Dictionary):
	var n:Node3D=c.n;G.lan.append(int(c.i));n.visible=false;G.stat.lan=G.lan.size()
	main.fx.sparks(n.position+Vector3(0,1.2,0),26,6);main.sfx("coin")
	var k:int=G.lan.size();var bonus:=1500;var m2:="+¥1,500 · %d من %d"%[k,lans.size()]
	if k==lans.size():
		bonus+=60000;m2="كل الفوانيس! +¥61,500 · طيارة هدية";if not G.owned.has("plane"): G.owned.append("plane")
		main.fireworks_show(n.position+Vector3(20,0,-30),30.0)
	elif k%6==0: bonus+=12000;m2="مكافأة! +¥13,500 · %d من %d"%[k,lans.size()]
	G.add_money(bonus);main.msg("لقيت فانوس مخفي!",m2,2.8);G.save_game()

func near_lans(pp:Vector3,r:float)->Array:
	var a:=[]
	for c in lans:
		if G.lan.has(int(c.i)): continue
		if Vector2(pp.x-float(c.p.x),pp.z-float(c.p.y)).length()<r: a.append(c.p)
	return a

# radar hint: cats within 60 m show as small gold dots
func near_cats(pp:Vector3,r:float)->Array:
	var a:=[]
	for c in cats:
		if G.cats.has(int(c.i)): continue
		if Vector2(pp.x-float(c.p.x),pp.z-float(c.p.y)).length()<r: a.append(c.p)
	return a

# ================================================================ garage (tuning)
func garage_near(pp:Vector3)->bool:
	return Vector2(pp.x-garage_p.x,pp.z-garage_p.y).length()<7.5

func _car_key()->String:
	var c:Vehicle=main.player.car
	if c and c==main.my_car and G.owned.has(c.key): return c.key
	return ""

func tune_of(k:String)->Dictionary:
	if not G.tune.has(k): G.tune[k]={"eng":0,"nitro":false,"neon":"","paint":"","tyre":0,"brk":0,"susp":0}
	return G.tune[k]

func open_garage():
	var k:=_car_key()
	if k=="":
		var box0:VBoxContainer=main._open_panel("ورشة نيون")
		box0.add_child(UI.row("الورشة بتعدّل عربياتك بس","هات عربيتك (زرار العربية فوق) وادخل بيها هنا","","",Callable()));return
	var c:Vehicle=main.my_car;var T:=tune_of(k)
	var box:VBoxContainer=main._open_panel("ورشة نيون · "+str(c.m.name))
	main._h3(box,"الموتور")
	var lv:=int(T.eng)
	for i in 3:
		var done:=lv>i;var can:=lv==i and G.money>=int(ENG_PR[i])
		box.add_child(UI.row("موتور مرحلة %d"%(i+1),"سرعة أعلى %d٪ · تسارع أعلى %d٪"%[7*(i+1),13*(i+1)],"" if done else "¥"+UI.money(int(ENG_PR[i])),"متركّب" if done else "ركّب",func():
			if G.money<int(ENG_PR[i]) or lv!=i: return
			G.add_money(-int(ENG_PR[i]));T.eng=i+1;_tuned(c,T);open_garage(),can))
	main._h3(box,"التحكم (إطارات · فرامل · مساعدين)")
	var parts:=[["tyre","إطارات","تماسك أعلى في اللفات والدرفت",TYRE_PR],["brk","فرامل","وقوف أسرع وثبات أكتر",BRK_PR],["susp","مساعدين","ثبات أعلى والذيل بيسيب أقل",SUSP_PR]]
	for pt in parts:
		var pk:String=pt[0];var prs:Array=pt[3];var plv:=int(T.get(pk,0))
		for i in 3:
			var pdone:=plv>i;var pcan:=plv==i and G.money>=int(prs[i])
			box.add_child(UI.row("%s مرحلة %d"%[pt[1],i+1],str(pt[2]),"" if pdone else "¥"+UI.money(int(prs[i])),"متركّب" if pdone else "ركّب",func():
				if G.money<int(prs[i]) or plv!=i: return
				G.add_money(-int(prs[i]));T[pk]=i+1;_tuned(c,T);open_garage(),pcan))
	main._h3(box,"نيترو")
	var hn:bool=bool(T.nitro)
	box.add_child(UI.row("نيترو","Shift أو N في العربية (زرار «نيترو» في الموبايل) · بيشحن لوحده","" if hn else "¥"+UI.money(NITRO_PR),"متركّب" if hn else "ركّب",func():
		if hn or G.money<NITRO_PR: return
		G.add_money(-NITRO_PR);T.nitro=true;_tuned(c,T);open_garage(),(not hn) and G.money>=NITRO_PR))
	main._h3(box,"بوية · ¥4,000")
	main._srow(box,"اللون",UI.seg(PAINT,str(T.paint),func(v):
		if str(v)==str(T.paint): return
		if G.money<4000: main.msg("الفلوس مش مكفية","",1.5);return
		G.add_money(-4000);T.paint=str(v);_tuned(c,T,true);open_garage()))
	main._h3(box,"نيون تحت العربية · ¥6,000")
	main._srow(box,"النيون",UI.seg(NEON,str(T.neon),func(v):
		if str(v)==str(T.neon): return
		if str(v)!="" and G.money<6000: main.msg("الفلوس مش مكفية","",1.5);return
		if str(v)!="": G.add_money(-6000)
		T.neon=str(v);_tuned(c,T);open_garage()))
	main._h3(box,"صيانة")
	var dmg:=c.hp<99.0
	box.add_child(UI.row("تصليح العربية","الحالة %d%%"%int(c.hp),"¥1,500" if dmg else "","صلّح" if dmg else "سليمة",func():
		if G.money<1500: return
		G.add_money(-1500);c.hp=100.0;G.save_game();main.msg("العربية زي الفل","",1.6);open_garage(),dmg and G.money>=1500))

func _tuned(c:Vehicle,T:Dictionary,repaint:=false):
	if repaint:
		# a fresh car makes the original paint come back when "الأصلي" is chosen
		main._respawn_my_car_here()
	else: c.apply_tune(T)
	main.sfx("reload");G.save_game();unlock("tune1")

# ================================================================ taxi / delivery shifts
func busy()->bool: return not gig.is_empty()

func start_gig(kind:String):
	if main.missions.active() or not main.missions.job.is_empty(): main.msg("خلّص اللي في إيدك الأول","",1.6);return
	if busy(): stop_gig();return
	if main.races.active(): main.races.stop("",true)
	if main.player.car==null:
		if kind=="deliv": main.give_vehicle("scooter",true);main.msg("خد سكوتر الديليفري","",1.8)
		else: main._call_car();main.msg("اركب عربيتك وابدأ الوردية","",2.2)
	gig={"kind":kind,"stage":0,"n":0,"earn":0,"t":0.0}
	_next_fare()

func stop_gig():
	if gig.is_empty(): return
	if gig.has("ped") and is_instance_valid(gig.ped): (gig.ped as Node3D).queue_free()
	var n:int=gig.n;var e:int=gig.earn
	gig={};gig_mark.visible=false
	main.msg("الوردية خلصت","%d توصيلة · كسبت ¥%s"%[n,UI.money(e)],3.0)

func _rand_far(pp:Vector3,dmin:float,dmax:float,rng:=RandomNumberGenerator.new())->Vector2:
	rng.randomize()
	var best:=Vector2.ZERO
	for t in 40:
		var p:=_walk_spot(rng,"")
		var d:=Vector2(pp.x-p.x,pp.z-p.y).length()
		best=p
		if d>dmin and d<dmax: break
	return best

func _next_fare():
	var pp:Vector3=main.player.position
	if gig.has("ped") and is_instance_valid(gig.ped): (gig.ped as Node3D).queue_free()
	gig.stage=0;gig.t=0.0
	if gig.kind=="taxi":
		var a:=_rand_far(pp,120,420);gig.p=a
		var ped:=Chars.make(str(Chars.PEDS[randi()%Chars.PEDS.size()]));add_child(ped);ped.position=Vector3(a.x,city.ground_y(a.x,a.y),a.y)
		var ap:=Chars.animate(ped);if ap: ap.play("idle")
		gig.ped=ped
		gig.txt="روح خد الزبون (العلامة الصفرا)"
	else:
		var fs:=[]
		for f in city.food: if str(f.kind) in ["ramen","cafe","konbini"]: fs.append(f)
		var best=fs[0];var bd:=1e9
		for f in fs:
			var d:=Vector2(pp.x-float(f.x),pp.z-float(f.z)).length()
			if d>60 and d<bd: bd=d;best=f
		gig.p=Vector2(float(best.x),float(best.z));gig.shop=str(best.kind)
		gig.txt="استلم الأوردر من "+{"ramen":"مطعم الرامن","cafe":"الكافيه","konbini":"الكونبيني"}.get(gig.shop,"المحل")
	gig_mark.visible=true;var p:Vector2=gig.p;gig_mark.position=Vector3(p.x,0,p.y)
	main.msg("تاكسي" if gig.kind=="taxi" else "ديليفري",gig.txt,2.4)

const TAXI_TALK:=["الله يخليك بسرعة، متأخر على الشغل!","طوكيو بالليل حلوة أوي، صح؟","إنت مصري؟ أنا بحب الكشري!","ممكن تعلّي الراديو شوية؟","براحة على المطبات لو سمحت…","شفت السكاي تري من قريب؟ تحفة."]

func _gig(dt:float,pp:Vector3):
	if gig.is_empty(): return
	var car:Vehicle=main.player.car
	var p:Vector2=gig.p;var d:=Vector2(pp.x-p.x,pp.z-p.y).length()
	gig_mark.rotate_y(dt)
	if gig.has("ped") and is_instance_valid(gig.ped) and gig.stage==0:
		var ped:Node3D=gig.ped;ped.rotation.y=atan2(pp.x-ped.position.x,pp.z-ped.position.z)
	if gig.stage==1:
		gig.t=float(gig.t)-dt
		if float(gig.t)<=0:
			main.msg("الوقت خلص!","الزبون نزل زعلان ومدفعش" if gig.kind=="taxi" else "الأكل برد… الزبون لغى الأوردر",2.6);main.sfx("click");_next_fare();return
	var stopped:bool=car!=null and absf(car.speed)<3.5
	if gig.kind=="deliv" and gig.stage==0: stopped=car==null or absf(car.speed)<3.5
	if d<(7.0 if gig.kind=="taxi" else 6.0) and stopped:
		if gig.stage==0:
			if gig.kind=="taxi" and car==null: return
			gig.stage=1;main.sfx("check")
			if gig.has("ped") and is_instance_valid(gig.ped): (gig.ped as Node3D).queue_free();gig.erase("ped")
			var b:=_rand_far(pp,250,750);gig.b=b;gig.p=b;gig.dist=Vector2(pp.x-b.x,pp.z-b.y).length()
			gig.t=float(gig.dist)/(11.0 if gig.kind=="taxi" else 9.0)+22.0;gig.t0=gig.t
			gig.txt=("وصّل الزبون" if gig.kind=="taxi" else "وصّل الأوردر")+" (%d م)"%int(gig.dist)
			gig_mark.position=Vector3(b.x,0,b.y)
			if gig.kind=="taxi": main.msg("الزبون ركب",TAXI_TALK[randi()%TAXI_TALK.size()],3.0)
			else: main.msg("استلمت الأوردر","وصّله قبل ما يبرد!",2.4)
		else:
			var left:float=gig.t;var base:int=int(600+float(gig.dist)*4.0) if gig.kind=="taxi" else int(450+float(gig.dist)*3.2)
			var tip:=int(left*25.0)
			if gig.kind=="deliv" and car and car.key=="scooter": tip+=200
			var pay:=base+tip;G.add_money(pay);gig.n=int(gig.n)+1;gig.earn=int(gig.earn)+pay
			if gig.kind=="taxi": G.stat.taxi=int(G.stat.taxi)+1
			else: G.stat.deliv=int(G.stat.deliv)+1
			main.sfx("coin");main.msg("+¥"+UI.money(pay),"الأجرة ¥%s · بقشيش ¥%s · رقم %d في الوردية"%[UI.money(base),UI.money(tip),int(gig.n)],2.8)
			G.save_game();_next_fare()

func gig_objective()->Array:
	if gig.is_empty(): return []
	var t:="وردية تاكسي" if gig.kind=="taxi" else "وردية ديليفري"
	t+=" · %d · ¥%s"%[int(gig.n),UI.money(int(gig.earn))]
	var o:String=gig.txt
	if gig.stage==1: o+=" · ⏱ %d"%int(gig.t)
	elif gig.kind=="taxi" and main.player.car==null: o="اركب عربية عشان تشتغل تاكسي"
	return [t,o]

# ================================================================ radio
func _stream(k:String)->AudioStream:
	if radio_streams.has(k): return radio_streams[k]
	var s:AudioStream=load("res://music/%s.ogg"%k)
	if s is AudioStreamOggVorbis: (s as AudioStreamOggVorbis).loop=true
	radio_streams[k]=s;return s

func radio_next():
	G.radio=(G.radio+1)%STATIONS.size();_radio_apply(true);G.save_game()
	if G.radio>0: unlock("radio")

func _radio_apply(announce:=false):
	var on:bool=main.player.car!=null and G.radio>0 and not photo
	var k:String=STATIONS[G.radio][0]
	if on:
		var s:=_stream(k)
		if radio.stream!=s: radio.stream=s;radio.play(randf()*30.0)
		elif not radio.playing: radio.play()
	elif radio.playing: radio.stop()
	radio.volume_db=linear_to_db(maxf(.0001,float(G.settings.get("radio",70))/100.0))-6
	if announce: main.msg(str(STATIONS[G.radio][1]),"R أو زرار «راديو» تغيّر المحطة" if G.radio>0 else "",2.0)

# ================================================================ achievements + toast
func _build_toast():
	toast=PanelContainer.new();toast.add_theme_stylebox_override("panel",UI.box(Color(.06,.07,.08,.92),6,16,8,UI.GOLD,2))
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP);toast.grow_horizontal=Control.GROW_DIRECTION_BOTH;toast.offset_top=-90;toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var v:=VBoxContainer.new();v.name="VBoxContainer";v.add_theme_constant_override("separation",0);toast.add_child(v)
	var a:=UI.label("إنجاز جديد!",13,UI.GOLD,2);a.name="A";a.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;v.add_child(a)
	var b:=UI.label("",19,Color.WHITE,2);b.name="B";b.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;v.add_child(b)
	var c:=UI.label("",13,Color("#cfc8e8"),1);c.name="C";c.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;v.add_child(c)
	main.root_ui.add_child(toast);toast.visible=false

func unlock(k:String):
	if G.ach.has(k): return
	for a in ACH:
		if a[0]==k:
			G.ach.append(k);G.add_money(int(a[3]));G.save_game()
			toast_q.append([str(a[1]),str(a[2])+" · +¥"+UI.money(int(a[3]))]);return

func _toast(dt:float):
	if toast_t>0:
		toast_t-=dt
		var k:=clampf(minf(float(toast.get_meta("d",3.2))-toast_t,toast_t)*3.0,0,1)
		toast.offset_top=lerpf(-90,64,k);toast.offset_bottom=toast.offset_top
		if toast_t<=0: toast.visible=false
		toast.visible=toast_t>0 and not photo
	elif not toast_q.is_empty() and not main.in_dialog and not photo:
		var it:Array=toast_q.pop_front()
		(toast.get_node("VBoxContainer/B") as Label).text=it[0];(toast.get_node("VBoxContainer/C") as Label).text=it[1]
		var dur:=3.2 if toast_q.size()<2 else 2.2
		toast.visible=true;toast_t=dur;toast.set_meta("d",dur);main.sfx("ach")

func _check():
	var S:Dictionary=G.stat
	if int(S.taxi)>=1: unlock("taxi1")
	if int(S.taxi)>=10: unlock("taxi10")
	if int(S.deliv)>=1: unlock("deliv1")
	if int(S.deliv)>=10: unlock("deliv10")
	if G.cats.size()>=1: unlock("cat1")
	if G.cats.size()>=10: unlock("cat10")
	if G.cats.size()>=cats.size() and cats.size()>0: unlock("cat30")
	if G.props.size()>=1: unlock("prop1")
	if G.props.size()>=PROPS.size(): unlock("prop6")
	if float(S.nitro)>.5: unlock("nitro")
	if float(S.top)>=200: unlock("speed")
	if float(S.drift)>=1000: unlock("drift")
	if float(S.dist)>=100000: unlock("dist")
	if G.money>=1000000: unlock("rich")
	if int(S.photos)>=1: unlock("photo")
	if G.story>=main.missions.story_list().size(): unlock("story")
	if G.ch2>=main.missions.ch2_list().size(): unlock("wedding")
	if G.ch4>=main.missions.ch4_list().size(): unlock("ch4")
	if G.ch5>=main.missions.ch5_list().size(): unlock("ch5")
	if G.wk>=main.missions.wk_list().size(): unlock("wk")
	if G.lan.size()>=6: unlock("lan6")
	if G.lan.size()>=24: unlock("lan24")
	if main.sky.weather=="storm" and main.player.car!=null and float(main.player.car.speed)>12.0: unlock("storm")
	if not G.races.is_empty(): unlock("race1")
	if int(S.get("gold",0))>=3: unlock("gold3")
	if int(S.get("cams",0))>=10: unlock("cams10")
	for tk in G.tune:
		var TT:Dictionary=G.tune[tk]
		if int(TT.get("eng",0))>=3 and int(TT.get("tyre",0))>=3 and int(TT.get("brk",0))>=3 and int(TT.get("susp",0))>=3 and bool(TT.get("nitro",false)): unlock("tune9")
	if G.streak>=7: unlock("streak7")
	if G.kills>=50: unlock("kills50")

# ================================================================ daily reward
func daily():
	var today:=Time.get_date_string_from_system()
	if G.daily==today: return
	var yest:=Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system())-86400)
	G.streak=G.streak+1 if G.daily==yest else 1
	G.daily=today
	var r:=1500*mini(G.streak,7)
	G.add_money(r);G.save_game()
	main.msg_later("مكافأة اليوم: +¥"+UI.money(r),"يوم %d ورا بعض · ادخل بكرة عشان تزيد"%G.streak,2.0)

# ================================================================ per-frame
func update(dt:float):
	var P:Player=main.player;var pp:Vector3=P.position
	_toast(dt)
	if photo: _photo_cam(dt);return
	if not main.started or main.paused: return
	var c:Vehicle=P.car
	if c:
		var sp:=absf(c.speed)
		G.stat.dist=float(G.stat.dist)+sp*dt
		G.stat.top=maxf(float(G.stat.top),sp*3.6)
		if c.slip>4 and sp>8 and c.m.type=="car": G.stat.drift=float(G.stat.drift)+sp*dt
		if c.boosting:
			G.stat.nitro=float(G.stat.nitro)+dt
			var f:=Vector3(sin(c.h),0,cos(c.h));var r:=Vector3(f.z,0,-f.x)
			for s in [-1.0,1.0]:
				main.fx.emit(FX.ADD,c.position-f*(c.L*.5+.15)+Vector3(0,.4,0)+r*s*c.W*.22,-f*9+Vector3(randf()-.5,randf()*.5,randf()-.5),.22,.55,.1,Color(.5,.8,3.2))
	if main.interiors.inside==null: _cats(dt,pp);_lans(dt,pp)
	_gig(dt,pp)
	tick+=dt
	if tick>1.0:
		tick=0;_check();_pay_day();_radio_apply()

# ================================================================ phone
func open_phone():
	if main.online.active: main.online.ui.open_hub();return
	var box:VBoxContainer=main._open_panel("الموبايل")
	var grid:=GridContainer.new();var vs:Vector2=main.get_viewport().get_visible_rect().size
	grid.columns=clampi(int((minf(760.0,vs.x-32)-40)/150.0),2,5);grid.add_theme_constant_override("h_separation",10);grid.add_theme_constant_override("v_separation",10);box.add_child(grid)
	var apps:=[
		["تاكسي","اقفل الوردية" if busy() and gig.kind=="taxi" else "وصّل زباين واكسب","#e0b000",func(): main._close_panel();start_gig("taxi")],
		["ديليفري","اقفل الوردية" if busy() and gig.kind=="deliv" else "وصّل أكل بالسكوتر","#d0482a",func(): main._close_panel();start_gig("deliv")],
		["سباقات","ميداليات · درفت · رادار","#e0452a",func(): main.races.open_menu()],
		["أونلاين","سيرفرات · +100 نشاط","#1fa2ff",func(): main.online.ui.open_menu()],
		["مهمات الشارع","%d من %d · فوانيس %d/%d"%[mini(G.wk,main.missions.wk_list().size()),main.missions.wk_list().size(),G.lan.size(),lans.size()],"#2a9d8f",func(): main.open_wk()],
		["شغلانة","توصيلة سريعة","#2a8ad0",func(): main._close_panel();main._jobs()],
		["عربيتك","تجيلك لحد عندك","#2a8aa0",func(): main._close_panel();main._call_car()],
		["عقارات","%d من %d"%[G.props.size(),PROPS.size()],"#2e9a7a",open_props],
		["إنجازات","%d من %d"%[G.ach.size(),ACH.size()],"#c9a227",open_ach],
		["إحصائيات","قطط الحظ %d/%d"%[G.cats.size(),cats.size()],"#7a4ac0",open_stats],
		["راديو",str(STATIONS[G.radio][1]).split(" · ")[0],"#d04a8a",func(): radio_next();open_phone()],
		["كاميرا","وضع التصوير","#3a3b44",func(): main._close_panel();photo_mode(true)],
		["الجديد","التحديث الكبير","#5a4ad0",open_news],
	]
	if Ads.rewarded_ready():   # Android only, when an ad is loaded
		apps.append(["هدية","شوف إعلان وخد ¥3,000","#2e9a3a",func():
			main._close_panel()
			Ads.show_rewarded(func(): G.add_money(3000);G.save_game();main.msg("+¥3,000","شكراً على الدعم!",2.5))])
	for a in apps:
		var b:=Button.new();b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size=Vector2(132,96);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var col:=Color(str(a[2]))
		b.add_theme_stylebox_override("normal",UI.box(col.darkened(.35),10,8,8,col,2));b.add_theme_stylebox_override("hover",UI.box(col.darkened(.15),10,8,8,Color.WHITE,2));b.add_theme_stylebox_override("pressed",UI.box(col,10,8,8,Color.WHITE,2))
		b.pressed.connect(a[3]);grid.add_child(b)
		var v:=VBoxContainer.new();v.set_anchors_preset(Control.PRESET_FULL_RECT);v.alignment=BoxContainer.ALIGNMENT_CENTER;v.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(v)
		var t:=UI.label(str(a[0]),19,Color.WHITE,2);t.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;v.add_child(t)
		var s:=UI.label(str(a[1]),12,Color(1,1,1,.8),1);s.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;s.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;v.add_child(s)

func open_props():
	var box:VBoxContainer=main._open_panel("عقارات طوكيو")
	main._h3(box,"روح للعلامة الخضرا على الخريطة واشتري من هناك · الدخل بينزل كل يوم في اللعبة")
	for P in PROPS:
		var own:bool=G.props.has(P.k);var k:String=P.k
		box.add_child(UI.row(str(P.n),("ملكك · " if own else "")+"+¥"+UI.money(int(P.inc))+" كل يوم","" if own else "¥"+UI.money(int(P.pr)),"علّم على الخريطة",func():
			main.wpt=prop_pos[k];main._close_panel();main.msg("اتعلّم على الخريطة",str(P.n),1.8),true))

func open_ach():
	var box:VBoxContainer=main._open_panel("الإنجازات")
	main._h3(box,"%d من %d · كل إنجاز معاه فلوس"%[G.ach.size(),ACH.size()])
	for a in ACH:
		var ok:bool=G.ach.has(a[0])
		var r:=UI.row(("✔ " if ok else "")+str(a[1]),str(a[2]),"¥"+UI.money(int(a[3])),"اتفتح" if ok else "مقفول",func(): pass,false)
		if not ok: r.modulate=Color(1,1,1,.55)
		box.add_child(r)

func open_stats():
	var box:VBoxContainer=main._open_panel("إحصائياتك")
	var S:Dictionary=G.stat
	for it in [["قطط الحظ","%d من %d"%[G.cats.size(),cats.size()]],["فوانيس مخفية","%d من %d"%[G.lan.size(),lans.size()]],["زباين التاكسي",str(int(S.taxi))],["طلبات الديليفري",str(int(S.deliv))],
		["المسافة","%.1f كم"%(float(S.dist)/1000.0)],["أعلى سرعة","%d كم/س"%int(S.top)],["درفت","%d م"%int(S.drift)],["نيترو","%d ثانية"%int(S.nitro)],
		["العصابات","%d"%G.kills],["الفلوس اللي كسبتها","¥"+UI.money(int(S.earned))],["الصور","%d"%int(S.photos)],["أيام ورا بعض","%d"%G.streak],
		["العقارات","%d من %d"%[G.props.size(),PROPS.size()]],["العربيات","%d"%G.owned.size()]]:
		box.add_child(UI.row(str(it[0]),str(it[1]),"","",Callable()))

func open_news():
	var box:VBoxContainer=main._open_panel("التحديث الكبير")
	main._h3(box,"الجديد في الإصدار ده · مهمات الشارع")
	for it in [["6 مهمات شارع جديدة","من الموبايل: «مهمات الشارع»: رامن الفجر · درفت الشتا · ليلة الفوانيس (هدية لايتبودي 4×4) · سارق الفانوس الكبير · سباق العاصفة · زعيم الفوانيس (هدية العربية المصفّحة)"],
		["24 فانوس مخفي","دوّر عليهم في أزقة طوكيو: نقطة برتقالي على الخريطة لما تقرّب. مكافأة كل 6، وآخر فانوس: طيارة هدية"],
		["عاصفة نيون","طقس جديد: مطر تقيل وبرق بيضوّي المدينة ورعد من بعيد. بيظهر في الطقس العشوائي وتقدر تختاره من الإعدادات"],
		["صيد الفوانيس","نشاط مفتوح: 6 فوانيس في 110 ثانية وسلّمهم للمعبد · ¥4,500 كل مرة"],
		["ضرب النار على الرجلين","في الأونلاين: عراك وفرق وسلاح بالدور وآخر واحد بقت على الرجلين بدل العربية"],
		["4 إنجازات جديدة","شاعر الشارع · جامع الفوانيس · سيد الفوانيس · ابن العاصفة"]]:
		box.add_child(UI.row(str(it[0]),str(it[1]),"","",Callable()))
	main._h3(box,"التحديث اللي قبله · الأونلاين")
	for it in [["اعمل سيرفر","من القايمة الرئيسية أو الموبايل: «أونلاين». سمّي السيرفر واحط كلمة سر لو عايز · لحد 16 لاعب"],
		["ادخل سيرفر","اكتب اسم السيرفر (وكلمة السر لو عليه قفل) أو اختار من السيرفرات المفتوحة"],
		["أكتر من 100 نشاط","سباقات، رادار وسرعة، درفت، مطاردة بوليس وحرامية، قطة وفار، استغماية، ضرب نار، فرق، آخر واحد، ملك التلة، الأعلام، غنايم، تصادم، توصيل وفسحة"],
		["27 مود","جاذبية القمر، نيترو، ضربة واحدة، عمالقة وأقزام، أرض زلقة، ليل ومطر، أشباح، أسلحة محددة، نقط مضاعفة وغيرها · المضيف بيضيفها على أي نشاط"],
		["مع بعض","اللاعبين بيشوفوا بعض مشي وبالعربيات، بيضربوا بعض، بيدردشوا (T)، والجوايز بتنزل فلوس في حسابك"],
		["الريلاي","الأونلاين محتاج ريلاي صغير على النت (مجاني على Render) · الخطوات في godot/server/README.md"]]:
		box.add_child(UI.row(str(it[0]),str(it[1]),"","",Callable()))
	main._h3(box,"التحديث اللي قبله · سواقة جديدة بالكامل")
	for it in [["سواقة جديدة","ناقل حركة أوتوماتيك بـ5 سرعات وعداد لفات · الدرفت بيتحسب نقط وفلوس · الأرصفة والنجيلة والرمل بتأثّر على العربية"],
		["أنواع الدفع","الفينكس دفع خلفي بيسيّح الذيل · الهيزر دفع رباعي ثابت · العربيات الصغيرة دفع أمامي"],
		["كاميرات","V: كاميرا قريبة · بعيدة · من الكبوت · B: بص ورا · H: كلاكس · L: أنوار"],
		["علامات الكاوتش","علامات على الأسفلت ودخان وتراب · أنوار العربية بالليل"],
		["أزرار اللمس الجديدة","عجلة قيادة أو أسهم أو عصا · دواسات بنزين وفرامل · أشكال مختلفة لكل زرار وأيقونات · من الإعدادات تغيّر الحجم والشفافية"],
		["سباقات وتحديات","من الموبايل: 3 سباقات وقت بميداليات · تحدي درفت · 14 رادار سرعة"],
		["ورشة محدّثة","إطارات وفرامل ومساعدين (3 مراحل لكل واحد) بتحسّن التحكم فعلاً"],
		["الفصل الخامس","ملوك الأسفلت: 5 مهمات سواقة جديدة بعد الفصل الرابع · هدية: كافيه ريسر"],
		["5 إنجازات جديدة","ميداليات · الرادار · الفصل الخامس · ميكانيكي الأحلام"]]:
		box.add_child(UI.row(str(it[0]),str(it[1]),"","",Callable()))
	main._h3(box,"وقبله")
	for it in [["الموبايل","زرار الموبايل فوق (أو P): تاكسي، ديليفري، عقارات، إنجازات، راديو، كاميرا"],
		["وردية تاكسي","خد الزباين من الرصيف ووصّلهم قبل الوقت ما يخلص · بقشيش على السرعة"],
		["وردية ديليفري","استلم من الرامن والكافيه ووصّل بالسكوتر"],
		["ورشة نيون","جنب البنزينة: موتور 3 مراحل، نيترو، بوية، نيون تحت العربية، تصليح"],
		["عقارات","6 أماكن للبيع في المدينة بتجيبلك دخل كل يوم"],
		["30 قطة حظ","مستخبية في طوكيو كلها · كل 10 ليهم مكافأة كبيرة"],
		["22 إنجاز","بفلوس مع كل إنجاز"],
		["راديو العربية","3 محطات: نيون إف إم، طوكيو لو-فاي، كايرو بيت · R أو زرار «راديو»"],
		["وضع التصوير","K أو من الموبايل: فلاتر، تغيير الوقت، وحفظ الصورة"],
		["الفصل الرابع","ليالي الياكوزا: 5 مهمات جديدة بعد الفرح"],
		["مكافأة كل يوم","ادخل كل يوم والمكافأة تكبر"]]:
		box.add_child(UI.row(str(it[0]),str(it[1]),"","",Callable()))

# ================================================================ photo mode
const FSHADER:="""shader_type canvas_item;
uniform sampler2D scr:hint_screen_texture,filter_linear;
uniform int mode=0;
void fragment(){
	vec3 c=texture(scr,SCREEN_UV).rgb;
	if(mode==1){c=c*vec3(1.12,1.0,.82)+vec3(.03,.01,0.);}
	else if(mode==2){float g=dot(c,vec3(.3,.59,.11));c=vec3(g)*1.08;c=(c-.5)*1.2+.5;}
	else if(mode==3){c=vec3(c.r*1.15+c.b*.15,c.g*.85,c.b*1.3+c.r*.1);c=(c-.5)*1.15+.5;}
	else if(mode==4){c=(c-.5)*1.12+.5;c*=vec3(1.02,1.0,.95);}
	vec2 d=SCREEN_UV-.5;float v=1.0-dot(d,d)*(mode==4?1.6:.7);
	if(mode==4 && (SCREEN_UV.y<.1 || SCREEN_UV.y>.9)) c=vec3(0.);
	COLOR=vec4(c*v,1.0);
}"""

func photo_mode(on:bool):
	if on==photo: return
	if on and (main.in_dialog or not main.started): return
	photo=on
	if on:
		main.paused=true;main.hud.visible=false;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		var P:Player=main.player
		ph_cam={"yaw":P.cam_yaw,"pitch":-.15,"dist":5.0 if P.car==null else 8.0,"h":1.4 if P.car==null else 1.1}
		_ph_build();_radio_apply()
	else:
		if ph_ui: ph_ui.queue_free();ph_ui=null
		if ph_filter: ph_filter.queue_free();ph_filter=null
		main.paused=false;main.hud.visible=true
		if not main.touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _ph_build():
	ph_filter=ColorRect.new();ph_filter.set_anchors_preset(Control.PRESET_FULL_RECT);ph_filter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var sm:=ShaderMaterial.new();var sh:=Shader.new();sh.code=FSHADER;sm.shader=sh;ph_filter.material=sm;main.root_ui.add_child(ph_filter);ph_filter.visible=false
	ph_ui=Control.new();ph_ui.set_anchors_preset(Control.PRESET_FULL_RECT);main.root_ui.add_child(ph_ui)
	var drag:=Control.new();drag.set_anchors_preset(Control.PRESET_FULL_RECT);drag.gui_input.connect(_ph_input);ph_ui.add_child(drag)
	var bar:=HBoxContainer.new();bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);bar.grow_horizontal=Control.GROW_DIRECTION_BOTH;bar.grow_vertical=Control.GROW_DIRECTION_BEGIN;bar.offset_top=-70;bar.offset_bottom=-16;bar.add_theme_constant_override("separation",8);ph_ui.add_child(bar)
	var x:=UI.button("اقفل",func(): photo_mode(false),15);bar.add_child(x)
	var fb:=UI.button("فلتر: "+str(FILTERS[ph_f][0]),func(): pass,15);fb.pressed.connect(func():
		ph_f=(ph_f+1)%FILTERS.size();fb.text="فلتر: "+str(FILTERS[ph_f][0]);(ph_filter.material as ShaderMaterial).set_shader_parameter("mode",ph_f);ph_filter.visible=ph_f>0);bar.add_child(fb)
	var tb:=UI.button("الوقت +3 ساعات",func(): G.minute=fmod(G.minute+180.0,1440.0);main.sky.update(0.016,main.cam),15);bar.add_child(tb)
	var sh_b:=UI.button("صوّر",_snap,17);sh_b.add_theme_stylebox_override("normal",UI.box(UI.GOLD,4,22,8));for k in ["font_color","font_hover_color","font_pressed_color"]: sh_b.add_theme_color_override(k,Color("#111"))
	bar.add_child(sh_b)
	var tip:=UI.label("اسحب عشان تلف · العجلة أو + و − للتقريب",13,Color.WHITE,1);UI.shade(tip,3);tip.name="Tip";tip.set_anchors_preset(Control.PRESET_CENTER_TOP);tip.grow_horizontal=Control.GROW_DIRECTION_BOTH;tip.offset_top=14;ph_ui.add_child(tip)
	var zb:=VBoxContainer.new();zb.set_anchors_preset(Control.PRESET_CENTER_RIGHT);zb.grow_horizontal=Control.GROW_DIRECTION_BEGIN;zb.grow_vertical=Control.GROW_DIRECTION_BOTH;zb.offset_right=-16;ph_ui.add_child(zb)
	zb.add_child(UI.button("+",func(): ph_cam.dist=clampf(float(ph_cam.dist)*.8,1.6,40.0),22));zb.add_child(UI.button("−",func(): ph_cam.dist=clampf(float(ph_cam.dist)*1.25,1.6,40.0),22))

func _ph_input(e:InputEvent):
	if e is InputEventMouseButton:
		var mb:=e as InputEventMouseButton
		if mb.button_index==MOUSE_BUTTON_WHEEL_UP: ph_cam.dist=clampf(float(ph_cam.dist)*.9,1.6,40.0)
		elif mb.button_index==MOUSE_BUTTON_WHEEL_DOWN: ph_cam.dist=clampf(float(ph_cam.dist)*1.1,1.6,40.0)
		elif mb.button_index==MOUSE_BUTTON_LEFT: ph_drag=mb.position if mb.pressed else Vector2(-1,-1)
	elif e is InputEventMouseMotion and ph_drag.x>=0:
		var r:=(e as InputEventMouseMotion).relative
		ph_cam.yaw=float(ph_cam.yaw)-r.x*.006;ph_cam.pitch=clampf(float(ph_cam.pitch)-r.y*.004,-1.2,.5)
	elif e is InputEventScreenDrag:
		var r2:=(e as InputEventScreenDrag).relative
		ph_cam.yaw=float(ph_cam.yaw)-r2.x*.006;ph_cam.pitch=clampf(float(ph_cam.pitch)-r2.y*.004,-1.2,.5)
	elif e is InputEventMagnifyGesture: ph_cam.dist=clampf(float(ph_cam.dist)/(e as InputEventMagnifyGesture).factor,1.6,40.0)

func _photo_cam(_dt:float):
	var P:Player=main.player;var cam:Camera3D=main.cam
	var t:=P.position+Vector3(0,float(ph_cam.h),0)
	var a:float=ph_cam.yaw;var b:float=ph_cam.pitch;var d:float=ph_cam.dist
	var dir:=Vector3(sin(a)*cos(b),-sin(b),cos(a)*cos(b))
	var pos:=t+dir*d;pos.y=maxf(pos.y,.3)
	cam.global_position=pos;cam.look_at(t,Vector3.UP);cam.fov=55

func _snap():
	ph_ui.visible=false
	await get_tree().process_frame;await get_tree().process_frame
	var img:=main.get_viewport().get_texture().get_image()
	ph_ui.visible=true
	DirAccess.make_dir_recursive_absolute("user://photos")
	var nm:="tokyo_neon_%s.png"%Time.get_datetime_string_from_system().replace(":","-")
	var path:="user://photos/"+nm
	img.save_png(path)
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(),nm,"image/png")
	G.stat.photos=int(G.stat.photos)+1;G.save_game();main.sfx("shutter")
	var flash:=ColorRect.new();flash.color=Color.WHITE;flash.set_anchors_preset(Control.PRESET_FULL_RECT);flash.mouse_filter=Control.MOUSE_FILTER_IGNORE;main.root_ui.add_child(flash)
	var tw:=create_tween();tw.tween_property(flash,"color:a",0.0,.35);tw.tween_callback(flash.queue_free)
	(ph_ui.get_node("Tip") as Label).text="الصورة اتحفظت · "+(ProjectSettings.globalize_path(path) if not OS.has_feature("web") else "اتنزّلت على جهازك")
	_check()
