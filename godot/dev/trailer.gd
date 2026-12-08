extends Node
# Trailer: scripted shots recorded with Godot Movie Maker.
#   dev/run.sh res://dev/trailer.tscn 3000 1280x720  (with GDARGS="--write-movie /path/out.avi --fixed-fps 30")
var M
const FPS:=30.0
var cam_fn=null       # Callable(t:float) that places M.cam; null = game camera
var shot_t:=0.0
var layer:CanvasLayer
var fadeb:ColorRect
var drive:=false
var steer_sign:=1.0

func _ready():
	process_priority=1000
	G.minute=21*60;G.story=11;G.ch2=0;G.money=48250;G.wp={"own":{},"sl":["",""],"cur":0};G.hp=100;G.char_id="zigoon"
	M=load("res://main.tscn").instantiate();add_child(M)
	layer=CanvasLayer.new();layer.layer=120;add_child(layer)
	fadeb=ColorRect.new();fadeb.color=Color.BLACK;fadeb.set_anchors_preset(Control.PRESET_FULL_RECT);fadeb.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(fadeb)
	while M.menu==null: await get_tree().process_frame
	M._play();M.sky.set_weather("clear");await sec(.2)
	M.hud.visible=false;M.root_ui.visible=false
	await run()
	get_tree().quit()

func sec(t:float):
	for i in int(round(t*FPS)): await get_tree().process_frame

func _process(dt:float):
	shot_t+=dt
	G.minute=21*60+10 # keep it night (neon)
	if cam_fn is Callable and M and M.cam: (cam_fn as Callable).call(shot_t)
	if drive and M.player.car: _autopilot()

func shot(f):
	cam_fn=f;shot_t=0.0

func fade(a:float,b:float,t:float):
	fadeb.color.a=a;var tw:=create_tween();tw.tween_property(fadeb,"color:a",b,t)

func look(p:Vector3,at:Vector3,fov:=60.0):
	M.cam.global_position=p;M.cam.look_at(at,Vector3.UP);M.cam.fov=fov

# big Arabic title card (non-blocking)
func title(big:String,small:="",hold:=2.2,pos:="center",col:=Color("#ff2e88")):
	UI.fonts()
	var box:=VBoxContainer.new();box.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.alignment=BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT);box.add_theme_constant_override("separation",0)
	if pos=="low": box.offset_top=360
	layer.add_child(box);layer.move_child(box,0)
	var a:=Label.new();a.text=big;a.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	a.add_theme_font_override("font",UI.font_k);a.add_theme_font_size_override("font_size",96 if pos=="center" else 58)
	a.add_theme_color_override("font_color",col);a.add_theme_constant_override("outline_size",18);a.add_theme_color_override("font_outline_color",Color(0,0,0,.85))
	a.add_theme_color_override("font_shadow_color",Color(col.r,col.g,col.b,.5));a.add_theme_constant_override("shadow_outline_size",40);a.add_theme_constant_override("shadow_offset_x",0);a.add_theme_constant_override("shadow_offset_y",0)
	box.add_child(a)
	if small!="":
		var b:=Label.new();b.text=small;b.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_override("font",UI.font_b);b.add_theme_font_size_override("font_size",34)
		b.add_theme_color_override("font_color",Color.WHITE);b.add_theme_constant_override("outline_size",10);b.add_theme_color_override("font_outline_color",Color(0,0,0,.85))
		box.add_child(b)
	box.modulate.a=0.0;box.scale=Vector2(1.06,1.06);box.pivot_offset=Vector2(640,360)
	var tw:=create_tween();tw.set_parallel(true);tw.tween_property(box,"modulate:a",1.0,.35);tw.tween_property(box,"scale",Vector2.ONE,hold+.7)
	tw.tween_property(box,"modulate:a",0.0,.35).set_delay(.35+hold)
	tw.chain().tween_callback(box.queue_free)

func _autopilot():
	# keep the car on the x=lane road heading -z
	var c:Vehicle=M.player.car
	var want:=PI;var err:=wrapf(want-c.h,-PI,PI)
	var lat:float=(c.position.x-lane_x)
	M.joy_id=99;M.joy_vec=Vector2(clampf((err*1.6+lat*.12*(-1.0))*steer_sign,-1,1),-1.0)
var lane_x:=-4.5

func run():
	var C=M.city;var P:Player=M.player
	# --- 1. black -> aerial push over the city
	var sk:Vector2=C.places.skytree
	shot(func(t:float): var a:=.9+t*.045;look(Vector3(sk.x+sin(a)*520,210-t*6,sk.y+cos(a)*520),Vector3(sk.x*.4,40,sk.y*.4),55))
	fade(1,0,1.6);await sec(1.2)
	title("مدينة ما بتنامش","",2.0,"center",Color.WHITE);await sec(3.6)
	# --- 2. skytree orbit + logo
	shot(func(t:float): var a:=2.2+t*.12;look(Vector3(sk.x+sin(a)*150,30+t*14,sk.y+cos(a)*150),Vector3(sk.x,95+t*10,sk.y),58))
	await sec(.6);title("طوكيو نيون","TOKYO · NEON CITY",2.4);await sec(3.8)
	# --- 3. neon street dolly (Shibuya crossing)
	var sx:float=-City.HALF+City.SN.x*City.PITCH;var sz:float=-City.HALF+City.SN.y*City.PITCH
	shot(func(t:float): look(Vector3(sx-60+t*9,7.5,sz+3),Vector3(sx+t*9,4,sz-14),62))
	await sec(.5);title("عالم مفتوح كامل","شوارع · ناس · عربيات · ليل ونهار",2.4,"low");await sec(3.7)
	# --- 4. driving gameplay + drift
	M.root_ui.visible=true;M.hud.visible=true
	M._spawn_my_car();var car:Vehicle=M.my_car
	car.position=Vector3(lane_x,0,330);car.h=PI;car.rotation.y=PI
	P.position=car.position;M._act_car();shot(null)
	steer_sign=1.0;drive=true
	await sec(.5)
	# figure out the steering sign: nudge and see which way heading moves
	var h0:float=car.h;M.joy_id=99;M.joy_vec=Vector2(1,-1);drive=false;await sec(.25)
	steer_sign=-1.0 if wrapf(car.h-h0,-PI,PI)>0 else 1.0 # steer +1 should reduce error when err>0
	drive=true
	title("سوق أي عربية","",1.8,"low",Color("#29e7ff"))
	await sec(4.0)
	drive=false;M.tbtn["hb"]=true;M.joy_vec=Vector2(1,-1)
	await sec(1.6)
	M.tbtn["hb"]=false;M.joy_id=-1;M.joy_vec=Vector2.ZERO;await sec(.6)
	# --- 5. dialog cutscene with the friend
	fade(0,1,.3);await sec(.35)
	if P.car: P.exit_car()
	var hm:Vector2=C.places.home
	P.position=Vector3(hm.x+2,0,hm.y-4);P.yaw=0;P.cam_yaw=PI;M.friend.position=Vector3(hm.x+2,0,hm.y-2.2)
	M.dialog(["يا زيجون! الليلة دي هتبقى طويلة.","p:قول اللي عندك يا لوجيه.","الفرح بكرة… ولسه قدامنا مشاوير كتير في طوكيو!"],null)
	fade(1,0,.4)
	await sec(2.4);M._dlg_next();await sec(2.2);M._dlg_next();await sec(2.6)
	M.dlg_i=99;M._dlg_next();await sec(.3)
	# --- 6. combat
	fade(0,1,.25);await sec(.3)
	M.weapons.give("pistol");M.weapons.give("rifle");G.wp.cur=2
	var p0:=Vector3(sx+10,0,sz+20);P.position=p0;P.cam_yaw=PI;P.cam_pitch=-.06;M.hud.visible=true
	for i in 3: M.weapons.spawn_thug(p0.x-4+i*4,p0.z-16-i*2,"pistol",{"alert":true})
	M.aim_toggle=true;fade(1,0,.3)
	title("دافع عن نفسك","مسدسات · رشاشات · عصابات",2.0,"low",Color("#ffd23f"))
	for k in 75:
		var e=null
		for q in M.weapons.enemies:
			if not q.dead: e=q;break
		if e!=null:
			var want:=atan2(P.position.x-float(e.x),P.position.z-float(e.z))
			P.cam_yaw=lerp_angle(P.cam_yaw,want,.25)
			if k%4==0: M.weapons.cd=0;M.weapons.shoot()
		await sec(1.0/FPS*1.0)
	await sec(1.2);M.aim_toggle=false;G.hp=100
	# --- 7. interiors
	for kind in ["ramen","konbini","museum"]:
		fade(0,1,.2);await sec(.25)
		M.interiors.enter(kind);M.l_msg.text="";var R:Dictionary=M.interiors.inside
		var ox:float=R.ox;var oz:float=R.oz;var w:float=R.w;var d:float=R.d;var h:float=R.h
		M.hud.visible=false
		shot(func(t:float): var a:=t*.35-.5;look(Vector3(ox+sin(a)*w*.32,h*.6,oz+d*.38),Vector3(ox-sin(a)*w*.2,h*.35,oz-d*.3),70))
		fade(1,0,.25)
		if kind=="ramen": title("ادخل المحلات","رامن · كونبيني · متحف · كافيه · ورد · محل سلاح",2.6,"low",Color("#ff7a2e"))
		await sec(1.6)
	fade(0,1,.2);await sec(.25);M.interiors.leave(true);shot(null)
	# --- 8. train
	var tr:Dictionary=M.trains.trains[0];var g:Node3D=tr.g;var dir:float=tr.dir
	g.position.z=clampf(g.position.z,-200,200)
	var gz:float=g.position.z;var gx:float=g.position.x
	shot(func(t:float): look(Vector3(gx+12,1.6,gz+dir*70),Vector3(gx,4,g.position.z),55))
	fade(1,0,.25);title("قطر · طيارة · عجل","",1.8,"low",Color("#b56bff"));await sec(3.2)
	# --- 9. explosion
	fade(0,1,.2);await sec(.25)
	var v:Vehicle=null
	for c in M.cars:
		if c!=M.my_car and c.visible and c.ai.size()>0: v=c;break
	if v==null: v=M.cars[1]
	v.ai={};v.speed=0;var vp:=v.position
	P.position=vp+Vector3(14,0,14)
	shot(func(t:float): look(vp+Vector3(sin(.8+t*.1)*16,3.2+t*.4,cos(.8+t*.1)*16),vp+Vector3(0,1.5,0),55))
	fade(1,0,.2);await sec(.6);M._explode(v);await sec(2.2)
	# --- 10. fireworks finale
	fade(0,1,.3);await sec(.35)
	var fp:Vector2=C.places.ferris
	M.fireworks_show(Vector3(fp.x,0,fp.y),30,true);P.position=Vector3(fp.x-80,0,fp.y)
	shot(func(t:float): look(Vector3(fp.x-130+t*3,6+t*1.2,fp.y+70-t*4),Vector3(fp.x,55,fp.y),60))
	fade(1,0,.5);await sec(.8);title("وفرح في آخر الحكاية","3 فصول · قصة لوجيه وزيجون",2.6,"low",Color("#ff2e88"));await sec(4.2)
	# --- 11. end card
	shot(func(t:float): var a:=t*.06;look(Vector3(sin(a)*600,240,cos(a)*600),Vector3(0,20,0),55))
	var dim:=ColorRect.new();dim.color=Color(0,0,0,0);dim.set_anchors_preset(Control.PRESET_FULL_RECT);layer.add_child(dim);layer.move_child(dim,0)
	create_tween().tween_property(dim,"color:a",.55,.8)
	M.root_ui.visible=false
	await sec(.3);title("طوكيو نيون","العبها دلوقتي ببلاش · itch.io",3.6)
	await sec(.9);title("ويندوز · ماك · لينكس · أندرويد · آيفون · المتصفح","",2.6,"low",Color("#f0c419"))
	await sec(3.6);fade(0,1,.8);await sec(1.0)
