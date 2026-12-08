extends Node3D
# Tokyo Neon (Godot) — main game: world, input, HUD, menus, story flow.

var world:Node3D
var city:City
var sky:SkyCycle
var player:Player
var cam:Camera3D
var peds:Peds
var missions:Missions
var cars:=[]
var my_car:Vehicle
var friend:Node3D
var friend_ap:AnimationPlayer
var friend_id:="sophia"
var quality:="high"
var started:=false
var paused:=false
var in_dialog:=false
var dlg_lines:=[]
var dlg_i:=0
var dlg_cb=null
var touch:=false
var menu_t:=0.0
var save_t:=0.0
var wx_t:=60.0
var msg_t:=0.0
var near_action:=""
var engine:AudioStreamPlayer
var engine_pb:AudioStreamGeneratorPlayback
var eng_phase:=0.0
var beep:AudioStreamPlayer

# UI
var ui:CanvasLayer
var root_ui:Control
var hud:Control
var l_money:Label
var l_clock:Label
var l_dist:Label
var l_obj:Label
var l_timer:Label
var l_msg:Label
var l_msub:Label
var l_prompt:Label
var l_speed:Label
var l_stars:Label
var minimap:Control
var dlg_panel:PanelContainer
var dlg_name:Label
var dlg_text:Label
var menu:Control
var pause_menu:Control
var panel_box:Control
var loading:Control
var l_load:Label
var touch_ui:Control
var joy:Control
var joy_knob:Control
var joy_id:=-1
var joy_center:=Vector2.ZERO
var joy_vec:=Vector2.ZERO
var look_id:=-1
var look_last:=Vector2.ZERO
var tbtn:={}
var IN:={"mx":0.0,"my":0.0,"cx":0.0,"cy":0.0,"run":false,"jump_p":false,"gas":0.0,"brake":0.0,"steer":0.0,"hb":false,"pitch":0.0,"wet":0.0}
var mouse_d:=Vector2.ZERO
var bigmap:=false

func _ready():
	quality=str(G.settings.get("quality","high"))
	touch=DisplayServer.is_touchscreen_available()
	if OS.has_feature("mobile") and not G.settings.has("set"): quality="mid"
	_build_ui()
	_show_loading("بنجهز طوكيو…")
	await get_tree().process_frame;await get_tree().process_frame
	world=Node3D.new();world.name="World";add_child(world)
	cam=Camera3D.new();cam.far=7000;cam.fov=64;world.add_child(cam);cam.current=true
	get_viewport().scaling_3d_scale={"high":1.0,"mid":.8,"low":.62}.get(quality,1.0)
	if quality!="high": get_viewport().msaa_3d=Viewport.MSAA_DISABLED
	city=City.new();city.name="City";world.add_child(city);city.build_all(quality)
	_show_loading("بنحط المحلات والشجر…");await get_tree().process_frame
	city.spawn_props()
	city.places["cross"]=Vector2(City.rc(City.SN.x)+11,City.rc(City.SN.y)+11)
	sky=SkyCycle.new();world.add_child(sky);sky.setup(quality,city)
	_show_loading("بنجهز الناس والعربيات…");await get_tree().process_frame
	player=Player.new();world.add_child(player);player.setup(city,cam,Chars.PCH[G.char_id].model)
	var hp:Vector2=city.places.home;player.position=Vector3(hp.x,city.ground_y(hp.x,hp.y),hp.y)
	player.yaw=PI;player.cam_yaw=0
	player.crashed.connect(func(imp): if imp>14: msg("اتخبطت!","",1.2))
	var ntraf:int={"high":40,"mid":26,"low":14}.get(quality,26)
	for i in ntraf:
		var v:=Vehicle.new();world.add_child(v);v.setup(Vehicle.TRAF[i%Vehicle.TRAF.size()],city);v.ai_init();cars.append(v)
	peds=Peds.new();world.add_child(peds);peds.setup(city,{"high":40,"mid":24,"low":12}.get(quality,24))
	missions=Missions.new();world.add_child(missions);missions.setup(self,city)
	missions.message.connect(func(a,b): msg(a,b,3.0))
	missions.finished.connect(func(_r): _place_friend())
	_spawn_my_car()
	_make_friend()
	_audio()
	_hide_loading()
	_show_menu()

# ---------------------------------------------------------------- world helpers
func fmt(s:String)->String:
	var me:String=Chars.PCH[G.char_id].name
	var fr:String="لوجيه" if G.char_id!="lojeh" else "زيجون"
	return s.replace("{p}",me).replace("{f}",fr)

func money_txt(v:int)->String: return UI.money(v)

func _spawn_my_car():
	var k:String=G.settings.get("car",G.owned[0] if G.owned.size() else "kiri")
	if my_car and is_instance_valid(my_car):
		if player.car==my_car: return
		cars.erase(my_car);my_car.queue_free()
	my_car=Vehicle.new();world.add_child(my_car);my_car.setup(k,city);my_car.parked=true
	var p:=player.position;var best:=Vector3(p.x+4,0,p.z+4)
	for a in 16:
		var ang:=a*TAU/16.0;var q:=Vector3(p.x+cos(ang)*5.5,0,p.z+sin(ang)*5.5)
		if not city.solid(q.x,q.z,1.8) and city.ground_y(q.x,q.z)==0: best=q;break
	# face the direction with the most free space ahead (so the car never starts nose-in to a wall)
	var bh:=player.yaw;var bf:=-1.0
	for a in 8:
		var hh:=a*TAU/8.0;var f:=0.0
		while f<30 and not city.solid(best.x+sin(hh)*(f+2),best.z+cos(hh)*(f+2),1.6): f+=1.0
		if f>bf: bf=f;bh=hh
	my_car.position=best;my_car.h=bh;my_car.rotation.y=my_car.h;cars.append(my_car)

func give_vehicle(k:String,enter:=false):
	var v:=Vehicle.new();world.add_child(v);v.setup(k,city)
	var p:=player.position
	if k=="plane":
		var a:Vector2=city.places.airport;p=Vector3(City.AF.x0+40,0,City.AF.rz);v.h=PI/2
	else:
		for a in 16:
			var ang:=a*TAU/16.0;var q:=Vector3(p.x+cos(ang)*6,0,p.z+sin(ang)*6)
			if not city.solid(q.x,q.z,2.0): p=q;break
		v.h=player.yaw
	v.position=Vector3(p.x,0,p.z);v.rotation.y=v.h;cars.append(v)
	if player.car: player.exit_car()
	if enter or k=="plane":
		player.position=v.position;player.enter(v)

func _make_friend():
	friend_id="sophia" if G.char_id!="lojeh" else "businessman"
	if friend: friend.queue_free()
	friend=Chars.make(friend_id);world.add_child(friend);friend_ap=Chars.animate(friend);friend_ap.play("idle")
	var tag:=Label3D.new();tag.text="لوجيه" if G.char_id!="lojeh" else "زيجون";tag.font=UI.font_k if UI.font_k else null;UI.fonts();tag.font=UI.font_k
	tag.font_size=64;tag.pixel_size=.006;tag.modulate=Color("#ff2e88");tag.outline_size=12;tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;tag.position.y=2.2;tag.no_depth_test=true;friend.add_child(tag)
	var star:=MeshInstance3D.new();var sm:=PrismMesh.new();sm.size=Vector3(.5,.5,.1);star.mesh=sm;var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(2.5,2,.4);star.material_override=m;star.position.y=2.75;star.rotation.z=PI;star.name="Star";friend.add_child(star)
	_place_friend()

func _place_friend():
	var L:=missions.story_list()
	if G.story>=L.size():
		var h:Vector2=city.places.home;friend.position=Vector3(h.x+7,.18,h.y-1);friend.get_node("Star").visible=false;return
	var at:Vector2=L[G.story].at
	friend.position=Vector3(at.x,city.ground_y(at.x,at.y),at.y);friend.get_node("Star").visible=true

# ---------------------------------------------------------------- frame
func _process(dt:float):
	dt=minf(dt,.05)
	if not sky or not player: return
	if not started:
		if city and cam:
			menu_t+=dt*.05
			cam.global_position=Vector3(sin(menu_t)*420,170,cos(menu_t)*420);cam.look_at(Vector3(0,30,0))
			G.minute=fmod(G.minute+dt*2.0,1440.0);sky.update(dt,cam)
		return
	if paused: return
	_read_input(dt)
	# clock & weather
	G.minute+=dt*1.0
	if G.minute>=1440: G.minute-=1440;G.day+=1
	wx_t-=dt
	if wx_t<=0:
		wx_t=randf_range(240,600);var r:=randf();sky.set_weather("rain" if r<.25 else ("cloudy" if r<.5 else "clear"))
	IN.wet=sky.rain_amt
	if not in_dialog:
		if player.car and player.car.m.type=="plane": _fly(dt)
		else: player.update(dt,IN)
	else:
		player.update(dt,{"mx":0.0,"my":0.0,"cx":0.0,"cy":0.0,"run":false,"jump_p":false,"gas":0.0,"brake":1.0,"steer":0.0,"hb":false,"wet":0.0})
	_traffic(dt)
	var hits:=peds.update(dt,player.position,[player.car] if player.car else [])
	if hits>0: msg("خبطت حد!","خلي بالك من الناس",1.5)
	missions.update(dt,player.position,player.car!=null,player.car)
	if missions.police.size(): missions.police_drive(dt,player.position,IN.wet)
	sky.update(dt,cam)
	if city.ferris: city.ferris.rotate_x(dt*.05)
	_friend(dt)
	_hud(dt)
	_engine_audio()
	save_t+=dt
	if save_t>30: save_t=0;G.save_game()
	IN.jump_p=false

func _fly(dt:float):
	var c:=player.car
	var thr:float=IN.gas-IN.brake
	var err:=c.fly(thr,-float(IN.steer),float(IN.pitch),dt)
	player.position=c.position
	player.cam_yaw-=float(IN.cx)*.005;player.cam_pitch=clampf(player.cam_pitch-float(IN.cy)*.004,-1.1,.35)
	player._camera(dt)
	if err!="":
		msg(err,"",2.5)
		if missions.active() and missions.cur.kind=="flight": missions.fail(err)
		var v:=c;player.car=null;player.model.visible=true;player.position=Vector3(clampf(v.position.x,-City.E2+5,City.E2-5),0,clampf(v.position.z,-City.E2+5,City.AF.z1-5))
		if city.solid(player.position.x,player.position.z,.4):
			var h:Vector2=city.places.airport;player.position=Vector3(h.x,0,h.y)
		cars.erase(v);v.queue_free()

func _traffic(dt:float):
	var pp:=player.position
	for v in cars:
		var c:Vehicle=v
		if c==player.car or c.ai.is_empty() or c.has_meta("cop"): continue
		# stop behind other cars / the player
		var fx:=sin(c.h);var fz:=cos(c.h);var blocked:=false
		for o in cars:
			if o==c: continue
			var dx:float=o.position.x-c.position.x;var dz:float=o.position.z-c.position.z
			var ahead:=dx*fx+dz*fz;var side:=absf(dx*fz-dz*fx)
			if ahead>0 and ahead<c.L*.5+o.L*.5+3.5 and side<2.2: blocked=true;break
		if not blocked and not player.car:
			var dx:=pp.x-c.position.x;var dz:=pp.z-c.position.z;var ahead:=dx*fx+dz*fz
			if ahead>0 and ahead<c.L*.5+4 and absf(dx*fz-dz*fx)<1.8: blocked=true
		c.ai_step(dt,blocked)
		c.visible=Vector2(c.position.x-pp.x,c.position.z-pp.z).length()<420
	# simple car-to-car push for the player's car
	if player.car and player.car.m.type!="plane":
		var me:=player.car
		for o in cars:
			if o==me: continue
			var d:=Vector2(o.position.x-me.position.x,o.position.z-me.position.z);var r:float=(me.L+o.L)*.33
			if d.length()<r and d.length()>.01:
				var n:=d.normalized();var push:float=r-d.length()
				me.position.x-=n.x*push*.6;me.position.z-=n.y*push*.6
				var vn:=me.vx*n.x+me.vz*n.y
				if vn>0:
					me.vx-=n.x*vn*1.4;me.vz-=n.y*vn*1.4
					if vn>8: player.shake=minf(1,vn*.04);sfx("crash")

func _friend(dt:float):
	if not friend: return
	var d:=Vector2(friend.position.x-player.position.x,friend.position.z-player.position.z)
	friend.rotation.y=lerp_angle(friend.rotation.y,atan2(-d.x,-d.y),minf(1,dt*3)) if d.length()<15 else friend.rotation.y
	var st:=friend.get_node("Star");st.rotate_y(dt*2)
	near_action=""
	if in_dialog: return
	if d.length()<3.2 and not player.car and not missions.active() and G.story<missions.story_list().size():
		near_action="talk"
	elif not player.car:
		var dl:Vector2=city.places.dealer
		if Vector2(player.position.x-dl.x,player.position.z-dl.y).length()<4: near_action="dealer"
		else:
			for f in city.food:
				if Vector2(player.position.x-f.x,player.position.z-f.z).length()<3: near_action="food:"+str(f.kind);break
	if near_action=="" and not player.car:
		for v in cars:
			var c:Vehicle=v
			if Vector2(c.position.x-player.position.x,c.position.z-player.position.z).length()<c.L*.5+1.8: near_action="car";break

# ---------------------------------------------------------------- input
func _unhandled_input(e:InputEvent):
	if not started: return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED: mouse_d+=e.relative
	if e is InputEventMouseButton and e.pressed and not touch and not paused and not in_dialog and e.button_index==MOUSE_BUTTON_LEFT: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: _toggle_pause()
			KEY_F,KEY_ENTER when not in_dialog: _act_car()
			KEY_E: _action()
			KEY_M: bigmap=not bigmap;minimap.queue_redraw()
			KEY_1: _call_car()
			KEY_J: _jobs()
			KEY_SPACE when in_dialog: _dlg_next()
			KEY_ENTER when in_dialog: _dlg_next()
			KEY_SPACE: IN.jump_p=true
	if e is InputEventScreenTouch or e is InputEventScreenDrag: _touch(e)
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A: IN.jump_p=true if not in_dialog else false;if in_dialog: _dlg_next()
			JOY_BUTTON_Y: _act_car()
			JOY_BUTTON_X: _action()
			JOY_BUTTON_START: _toggle_pause()

func _read_input(dt:float):
	var k:=func(a:Key,b:Key)->float: return 1.0 if (Input.is_key_pressed(a) or Input.is_key_pressed(b)) else 0.0
	var mx:float=k.call(KEY_D,KEY_RIGHT)-k.call(KEY_A,KEY_LEFT)
	var my:float=k.call(KEY_W,KEY_UP)-k.call(KEY_S,KEY_DOWN)
	var jx:=Input.get_joy_axis(0,JOY_AXIS_LEFT_X);var jy:=-Input.get_joy_axis(0,JOY_AXIS_LEFT_Y)
	if absf(jx)>.15: mx=jx
	if absf(jy)>.15: my=jy
	if joy_id>=0: mx=joy_vec.x;my=-joy_vec.y
	IN.mx=mx;IN.my=my
	IN.run=Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0,JOY_BUTTON_LEFT_SHOULDER) or tbtn.get("run",false)
	var rt:=Input.get_joy_axis(0,JOY_AXIS_TRIGGER_RIGHT);var lt:=Input.get_joy_axis(0,JOY_AXIS_TRIGGER_LEFT)
	IN.gas=maxf(maxf(my,0),rt);IN.brake=maxf(maxf(-my,0),lt)
	IN.steer=mx;IN.hb=Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0,JOY_BUTTON_B) or tbtn.get("hb",false)
	IN.pitch=(1.0 if Input.is_key_pressed(KEY_SHIFT) or tbtn.get("up",false) else 0.0)-(1.0 if Input.is_key_pressed(KEY_SPACE) or tbtn.get("down",false) else 0.0)
	var rx:=Input.get_joy_axis(0,JOY_AXIS_RIGHT_X);var ry:=Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y)
	IN.cx=mouse_d.x+(rx*900*dt if absf(rx)>.15 else 0.0);IN.cy=mouse_d.y+(ry*600*dt if absf(ry)>.15 else 0.0);mouse_d=Vector2.ZERO

func _touch(e:InputEvent):
	var vs:=get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x<vs.x*.4 and e.position.y>vs.y*.35 and joy_id<0:
				joy_id=e.index;joy_center=e.position;joy.position=e.position-joy.size/2;joy.visible=true;joy_vec=Vector2.ZERO
			elif look_id<0 and e.position.x>=vs.x*.4: look_id=e.index;look_last=e.position
		else:
			if e.index==joy_id: joy_id=-1;joy_vec=Vector2.ZERO;joy.visible=true;joy.position=Vector2(70,vs.y-250);joy_knob.position=joy.size/2-joy_knob.size/2
			if e.index==look_id: look_id=-1
	elif e is InputEventScreenDrag:
		if e.index==joy_id:
			var d:Vector2=(e.position-joy_center)/80.0
			if d.length()>1: d=d.normalized()
			joy_vec=d;joy_knob.position=joy.size/2-joy_knob.size/2+d*70
		elif e.index==look_id:
			mouse_d+=(e.position-look_last)*1.6;look_last=e.position

func _act_car():
	if not started or paused or in_dialog: return
	if player.car:
		if player.car.m.type=="plane" and player.car.alt>.5: msg("لازم تنزل الأول","",1.5);return
		if not player.exit_car(): msg("مفيش مكان تنزل فيه","",1.2)
		return
	var best:Vehicle=null;var bd:=99.0
	for v in cars:
		var c:Vehicle=v;var d:=Vector2(c.position.x-player.position.x,c.position.z-player.position.z).length()
		if d<c.L*.5+2.2 and d<bd: bd=d;best=c
	if best:
		if not best.ai.is_empty() and best!=my_car:
			best.ai={};msg("خدت العربية!","",1.2)
		player.enter(best)

func _action():
	if in_dialog: _dlg_next();return
	if near_action=="talk":
		var L:=missions.story_list();var def:Dictionary=L[G.story]
		dialog(def.lines,func(): missions.start(def))
	elif near_action=="dealer": _open_dealer()
	elif near_action.begins_with("food:"):
		var price:=800
		if G.money<price: msg("الفلوس مش مكفية","",1.5);return
		G.add_money(-price);G.hp=100;msg("أكلت أكلة حلوة!","-¥800 · الصحة رجعت 100%",2)
	elif near_action=="car": _act_car()

func _call_car():
	if player.car: return
	_spawn_my_car();msg("عربيتك جت!","",1.5)

func _jobs():
	if missions.active() or not missions.job.is_empty(): msg("خلّص اللي في إيدك الأول","",1.5);return
	missions.start_job()

# ---------------------------------------------------------------- dialog
func dialog(lines:Array,cb):
	dlg_lines=lines;dlg_i=0;dlg_cb=cb;in_dialog=true;dlg_panel.visible=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;_dlg_show()

func _dlg_show():
	var l:String=dlg_lines[dlg_i];var me:=l.begins_with("p:")
	dlg_name.text=Chars.PCH[G.char_id].name if me else ("لوجيه" if G.char_id!="lojeh" else "زيجون")
	dlg_name.add_theme_color_override("font_color",Color(Chars.PCH[G.char_id].col) if me else Color("#ff2e88"))
	dlg_text.text=fmt(l.substr(2) if me else l)

func _dlg_next():
	dlg_i+=1
	if dlg_i>=dlg_lines.size():
		in_dialog=false;dlg_panel.visible=false
		if dlg_cb is Callable: (dlg_cb as Callable).call()
		return
	_dlg_show()

# ---------------------------------------------------------------- HUD
func msg(a:String,b:String="",t:=2.5):
	l_msg.text=a;l_msub.text=b;msg_t=t

func sfx(k:String):
	if not beep: return
	var gen:=AudioStreamWAV.new();gen.format=AudioStreamWAV.FORMAT_16_BITS;gen.mix_rate=22050
	var n:=int(22050*.18);var data:=PackedByteArray();data.resize(n*2)
	var f:=1320.0 if k=="check" else 110.0
	for i in n:
		var t:=float(i)/22050.0;var env:=exp(-t*(14.0 if k=="check" else 9.0))
		var v:=sin(TAU*f*t)*env*(.35 if k=="check" else .0)+((randf()-.5)*env*.6 if k=="crash" else 0.0)
		data.encode_s16(i*2,int(clampf(v,-1,1)*32000))
	gen.data=data;beep.stream=gen;beep.play()

func _audio():
	engine=AudioStreamPlayer.new();var g:=AudioStreamGenerator.new();g.mix_rate=22050;g.buffer_length=.1;engine.stream=g;engine.volume_db=-14;add_child(engine);engine.play()
	engine_pb=engine.get_stream_playback()
	beep=AudioStreamPlayer.new();beep.volume_db=-6;add_child(beep)

func _engine_audio():
	if not engine_pb: return
	var on:=player.car!=null
	var sp:=absf(player.car.speed) if on else 0.0
	var f:=40.0+fmod(sp*2.2,26.0)*3.0+sp*.9
	var amp:=.16+minf(.2,IN.gas*.2) if on else 0.0
	var n:=engine_pb.get_frames_available()
	for i in n:
		eng_phase=fmod(eng_phase+f/22050.0,1.0)
		var v:=(sin(eng_phase*TAU)+.5*sin(eng_phase*TAU*2.0)+.25*(randf()-.5))*amp
		engine_pb.push_frame(Vector2(v,v))

func _hud(dt:float):
	l_money.text="¥"+UI.money(G.money)
	l_clock.text=G.clock_text()+" · "+str(SkyCycle.WX[sky.weather].name)
	var d:=City.dist_of(player.position.x,player.position.z);l_dist.text=City.DN.get(d,"");l_dist.add_theme_color_override("font_color",Color(City.DC.get(d,"#ffffff")))
	var ob:=missions.objective()
	if ob=="" and not missions.active():
		var L:=missions.story_list()
		ob=("القصة: "+str(L[G.story].t)+" — روح لـ"+("لوجيه" if G.char_id!="lojeh" else "زيجون")+" (النجمة الدهبي)") if G.story<L.size() else "خلّصت القصة! اضغط J لشغلانة أو لف في طوكيو"
	l_obj.text=ob
	l_timer.text=("⏱ %d"%int(ceil(missions.timer))) if missions.active() and missions.timer>0 else ""
	l_stars.text="★".repeat(missions.stars)
	if msg_t>0:
		msg_t-=dt;l_msg.modulate.a=clampf(msg_t*2,0,1);l_msub.modulate.a=l_msg.modulate.a
	else: l_msg.modulate.a=0;l_msub.modulate.a=0
	var pr:={"talk":"اتكلم مع "+("لوجيه" if G.char_id!="lojeh" else "زيجون"),"dealer":"معرض العربيات","car":"اركب العربية"}
	var key:="[E] " if not touch else ""
	if near_action.begins_with("food:"): l_prompt.text=key+"كُل (¥800)"
	elif near_action=="car": l_prompt.text=("[F] " if not touch else "")+pr.car
	elif near_action!="": l_prompt.text=key+str(pr[near_action])
	else: l_prompt.text=""
	if player.car:
		var c:=player.car
		l_speed.text=("%d كم/س" % int(absf(c.speed)*3.6))+("\nارتفاع %d م"%int(c.alt) if c.m.type=="plane" else "")
	else: l_speed.text=""
	minimap.queue_redraw()
	if touch_ui:
		tbtn_vis()

func tbtn_vis():
	var incar:=player.car!=null
	for n in touch_ui.get_children():
		if n.has_meta("car"): n.visible=incar
		if n.has_meta("foot"): n.visible=not incar

# ---------------------------------------------------------------- UI building
func _build_ui():
	ui=CanvasLayer.new();add_child(ui)
	root_ui=Control.new();root_ui.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.theme=UI.theme();root_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE;ui.add_child(root_ui)
	hud=Control.new();hud.set_anchors_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.visible=false;root_ui.add_child(hud)
	l_money=UI.label("¥0",40,Color("#8dff6a"),2);l_money.set_anchors_preset(Control.PRESET_TOP_RIGHT);l_money.position=Vector2(-330,8);l_money.size=Vector2(310,56);l_money.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;hud.add_child(l_money)
	l_clock=UI.label("",20,Color("#f2eefc"),1);l_clock.set_anchors_preset(Control.PRESET_TOP_RIGHT);l_clock.position=Vector2(-330,62);l_clock.size=Vector2(310,30);l_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;hud.add_child(l_clock)
	l_stars=UI.label("",30,Color("#ffd23f"),2);l_stars.set_anchors_preset(Control.PRESET_TOP_RIGHT);l_stars.position=Vector2(-330,92);l_stars.size=Vector2(310,36);l_stars.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;hud.add_child(l_stars)
	minimap=Control.new();minimap.position=Vector2(16,16);minimap.size=Vector2(200,200);minimap.draw.connect(_draw_map);minimap.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(minimap)
	l_dist=UI.label("",20,Color.WHITE,2);l_dist.position=Vector2(16,218);l_dist.size=Vector2(200,30);hud.add_child(l_dist)
	l_obj=UI.label("",22,Color("#ffffff"),1);l_obj.set_anchors_preset(Control.PRESET_CENTER_TOP);l_obj.position=Vector2(-420,14);l_obj.size=Vector2(840,70);l_obj.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hud.add_child(l_obj)
	l_timer=UI.label("",34,Color("#ffd23f"),2);l_timer.set_anchors_preset(Control.PRESET_CENTER_TOP);l_timer.position=Vector2(-100,84);l_timer.size=Vector2(200,46);hud.add_child(l_timer)
	l_msg=UI.label("",54,Color("#ffd23f"),2);l_msg.set_anchors_preset(Control.PRESET_CENTER);l_msg.position=Vector2(-500,-150);l_msg.size=Vector2(1000,80);hud.add_child(l_msg)
	l_msub=UI.label("",26,Color.WHITE,1);l_msub.set_anchors_preset(Control.PRESET_CENTER);l_msub.position=Vector2(-500,-75);l_msub.size=Vector2(1000,40);hud.add_child(l_msub)
	l_prompt=UI.label("",26,Color.WHITE,2);l_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);l_prompt.position=Vector2(-300,-190);l_prompt.size=Vector2(600,44);hud.add_child(l_prompt)
	l_speed=UI.label("",34,Color("#29e7ff"),2);l_speed.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT);l_speed.position=Vector2(-300,-120);l_speed.size=Vector2(280,100);l_speed.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;hud.add_child(l_speed)
	# top buttons (pause, phone jobs, my car, map)
	var bar:=HBoxContainer.new();bar.set_anchors_preset(Control.PRESET_CENTER_TOP);bar.position=Vector2(-260,120);bar.size=Vector2(520,50);bar.alignment=BoxContainer.ALIGNMENT_CENTER;bar.add_theme_constant_override("separation",10);hud.add_child(bar)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT);bar.position=Vector2(240 if not touch else 20,-64);bar.alignment=BoxContainer.ALIGNMENT_BEGIN
	if touch: bar.set_anchors_preset(Control.PRESET_TOP_LEFT);bar.position=Vector2(232,16)
	for b in [["⏸",_toggle_pause],["شغلانة",_jobs],["عربيتي",_call_car],["الخريطة",func(): bigmap=not bigmap]]:
		var bt:=UI.button(b[0],b[1],18);bar.add_child(bt)
	# dialog
	dlg_panel=PanelContainer.new();dlg_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);dlg_panel.position=Vector2(-460,-230);dlg_panel.size=Vector2(920,170);dlg_panel.visible=false;hud.add_child(dlg_panel)
	var vb:=VBoxContainer.new();dlg_panel.add_child(vb)
	dlg_name=UI.label("",26,Color("#ff2e88"),2);dlg_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;vb.add_child(dlg_name)
	dlg_text=UI.label("",24,Color.WHITE,1);dlg_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;dlg_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;dlg_text.custom_minimum_size=Vector2(860,70);vb.add_child(dlg_text)
	var nx:=UI.button("كمّل ◀",_dlg_next,20);nx.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;vb.add_child(nx)
	if touch: _touch_ui()
	# loading
	loading=ColorRect.new();(loading as ColorRect).color=Color("#0b0714");loading.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.add_child(loading)
	var t:=UI.label("طوكيو نيون",84,Color("#ff2e88"),2);t.set_anchors_preset(Control.PRESET_CENTER);t.position=Vector2(-400,-140);t.size=Vector2(800,120);loading.add_child(t)
	var t2:=UI.label("TOKYO · NEON",26,Color("#29e7ff"),2);t2.set_anchors_preset(Control.PRESET_CENTER);t2.position=Vector2(-400,-30);t2.size=Vector2(800,40);loading.add_child(t2)
	l_load=UI.label("",24,Color.WHITE,1);l_load.set_anchors_preset(Control.PRESET_CENTER);l_load.position=Vector2(-400,40);l_load.size=Vector2(800,40);loading.add_child(l_load)

func _show_loading(t:String): loading.visible=true;l_load.text=t
func _hide_loading(): loading.visible=false

func _touch_ui():
	touch_ui=Control.new();touch_ui.set_anchors_preset(Control.PRESET_FULL_RECT);touch_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(touch_ui)
	joy=Panel.new();joy.size=Vector2(180,180);var sb:=StyleBoxFlat.new();sb.bg_color=Color(1,1,1,.08);sb.border_color=Color(1,1,1,.35);sb.set_border_width_all(3);sb.set_corner_radius_all(90);joy.add_theme_stylebox_override("panel",sb)
	joy.mouse_filter=Control.MOUSE_FILTER_IGNORE;touch_ui.add_child(joy)
	joy_knob=Panel.new();joy_knob.size=Vector2(76,76);var kb:=StyleBoxFlat.new();kb.bg_color=Color(1,1,1,.4);kb.set_corner_radius_all(38);joy_knob.add_theme_stylebox_override("panel",kb);joy_knob.mouse_filter=Control.MOUSE_FILTER_IGNORE;joy.add_child(joy_knob)
	joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT);joy.position=Vector2(70,-250);joy_knob.position=joy.size/2-joy_knob.size/2
	var B:=func(txt:String,pos:Vector2,cb:Callable,hold:String,meta:String):
		var b:=Button.new();b.text=txt;b.add_theme_font_size_override("font_size",24);b.size=Vector2(110,110);b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT);b.position=pos;b.focus_mode=Control.FOCUS_NONE
		if hold!="":
			b.button_down.connect(func(): tbtn[hold]=true);b.button_up.connect(func(): tbtn[hold]=false)
		else: b.pressed.connect(cb)
		if meta!="": b.set_meta(meta,true)
		touch_ui.add_child(b)
	B.call("نط",Vector2(-140,-150),func(): IN.jump_p=true,"","foot")
	B.call("جري",Vector2(-270,-150),Callable(),"run","foot")
	B.call("E",Vector2(-140,-280),_action,"","foot")
	B.call("اركب",Vector2(-270,-280),_act_car,"","foot")
	B.call("فرامل\nيد",Vector2(-140,-150),Callable(),"hb","car")
	B.call("انزل",Vector2(-270,-150),_act_car,"","car")
	B.call("طلّع",Vector2(-140,-280),Callable(),"up","car")
	B.call("نزّل",Vector2(-270,-280),Callable(),"down","car")

func _draw_map():
	var c:=minimap;var full:=bigmap
	var vs:=get_viewport().get_visible_rect().size
	if full: c.position=Vector2(vs.x/2-vs.y*.42,vs.y*.08);c.size=Vector2(vs.y*.84,vs.y*.84)
	else: c.position=Vector2(16,16);c.size=Vector2(200,200)
	var S:=c.size.x;var rng:=1000.0 if full else 260.0;var sc:=S/(rng*2)
	var ctr:=Vector2.ZERO if full else Vector2(player.position.x,player.position.z)
	var P:=func(x:float,z:float)->Vector2: return Vector2(S/2+(x-ctr.x)*sc,S/2+(z-ctr.y)*sc)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color(.05,.04,.1,.85))
	for b in city.blocks:
		var p0:Vector2=P.call(b.cx-City.HL,b.cz-City.HL);var p1:Vector2=P.call(b.cx+City.HL,b.cz+City.HL)
		var r:=Rect2(p0,p1-p0)
		if r.end.x<0 or r.end.y<0 or r.position.x>S or r.position.y>S: continue
		r=r.intersection(Rect2(Vector2.ZERO,c.size))
		var col:=Color(City.DC.get(b.d,"#555"));col=col.darkened(.72);col.a=.95
		if b.d=="park": col=Color(.15,.35,.18)
		c.draw_rect(r,col)
	# beach and airport
	for rr in [[City.E2,-City.HALF,City.E2+48,City.HALF-80,Color(.5,.45,.3)],[City.AF.x0,City.AF.z0,City.AF.x1,City.AF.z1,Color(.22,.2,.28)]]:
		var a:Vector2=P.call(rr[0],rr[1]);var b2:Vector2=P.call(rr[2],rr[3]);var r2:=Rect2(a,b2-a).intersection(Rect2(Vector2.ZERO,c.size))
		if r2.size.x>0 and r2.size.y>0: c.draw_rect(r2,rr[4])
	# friend star, dealer, target
	if friend and friend.get_node("Star").visible: _dot(c,P.call(friend.position.x,friend.position.z),Color("#ffd23f"),6,S)
	var dl:Vector2=city.places.dealer;_dot(c,P.call(dl.x,dl.y),Color("#8dff6a"),4,S)
	var tg=missions.target()
	if tg!=null: _dot(c,P.call(tg.x,tg.y),Color("#ff2e88"),7,S,true)
	for v in missions.police: _dot(c,P.call(v.position.x,v.position.z),Color("#4a8cff"),5,S)
	# player arrow
	var pp:Vector2=P.call(player.position.x,player.position.z);var a2:float=player.car.h if player.car else player.yaw
	var f:=Vector2(sin(a2),cos(a2));var r3:=Vector2(f.y,-f.x)
	c.draw_colored_polygon(PackedVector2Array([pp+f*9,pp-f*6+r3*6,pp-f*3,pp-f*6-r3*6]),Color.WHITE)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#ff2e88"),false,2.0)

func _dot(c:Control,p:Vector2,col:Color,r:float,S:float,clampit:=false):
	if clampit: p=p.clamp(Vector2(6,6),Vector2(S-6,S-6))
	elif p.x<0 or p.y<0 or p.x>S or p.y>S: return
	c.draw_circle(p,r,col)

# ---------------------------------------------------------------- menus
func _show_menu():
	started=false;hud.visible=false
	if menu: menu.queue_free()
	menu=Control.new();menu.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.add_child(menu)
	var t:=UI.label("طوكيو نيون",96,Color("#ff2e88"),2);t.set_anchors_preset(Control.PRESET_CENTER_TOP);t.position=Vector2(-500,50);t.size=Vector2(1000,140);menu.add_child(t)
	var t2:=UI.label("TOKYO · NEON — Godot",26,Color("#29e7ff"),2);t2.set_anchors_preset(Control.PRESET_CENTER_TOP);t2.position=Vector2(-500,180);t2.size=Vector2(1000,40);menu.add_child(t2)
	var vb:=VBoxContainer.new();vb.set_anchors_preset(Control.PRESET_CENTER);vb.position=Vector2(-170,-40);vb.size=Vector2(340,300);vb.add_theme_constant_override("separation",14);menu.add_child(vb)
	vb.add_child(UI.button("العب" if G.story==0 else "كمّل",_play,32))
	vb.add_child(UI.button("الشخصيات",_open_chars,26))
	vb.add_child(UI.button("الإعدادات",_open_settings,26))
	if not OS.has_feature("web") and not OS.has_feature("mobile"): vb.add_child(UI.button("خروج",func(): G.save_game();get_tree().quit(),22))

func _play():
	if menu: menu.queue_free();menu=null
	started=true;hud.visible=true
	if not touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var h:Vector2=city.places.home
	player.position=Vector3(h.x,city.ground_y(h.x,h.y),h.y);player.cam_yaw=0;player.yaw=PI
	cam.global_position=player.position+Vector3(0,3,5)
	if G.story==0: msg("أهلاً في طوكيو!","روح للنجمة الدهبي واتكلم مع "+("لوجيه" if G.char_id!="lojeh" else "زيجون"),4)

func _toggle_pause():
	if not started: return
	if panel_box: panel_box.queue_free();panel_box=null;return
	paused=not paused
	if paused:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		pause_menu=PanelContainer.new();pause_menu.set_anchors_preset(Control.PRESET_CENTER);pause_menu.position=Vector2(-200,-220);pause_menu.size=Vector2(400,440);root_ui.add_child(pause_menu)
		var vb:=VBoxContainer.new();vb.add_theme_constant_override("separation",12);pause_menu.add_child(vb)
		vb.add_child(UI.label("متوقفة",40,Color("#ffd23f"),2))
		vb.add_child(UI.button("كمّل",_toggle_pause,26))
		vb.add_child(UI.button("الشخصيات",_open_chars,24))
		vb.add_child(UI.button("الإعدادات",_open_settings,24))
		vb.add_child(UI.button("احفظ واطلع للقائمة",func(): G.save_game();_toggle_pause();_show_menu(),22))
	else:
		if pause_menu: pause_menu.queue_free();pause_menu=null
		if not touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _panel(title:String)->VBoxContainer:
	if panel_box: panel_box.queue_free()
	panel_box=PanelContainer.new();panel_box.set_anchors_preset(Control.PRESET_CENTER);panel_box.position=Vector2(-420,-300);panel_box.size=Vector2(840,600);root_ui.add_child(panel_box)
	var vb:=VBoxContainer.new();vb.add_theme_constant_override("separation",10);panel_box.add_child(vb)
	vb.add_child(UI.label(title,36,Color("#ff2e88"),2))
	var sc:=ScrollContainer.new();sc.custom_minimum_size=Vector2(780,440);sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;vb.add_child(sc)
	var inner:=VBoxContainer.new();inner.size_flags_horizontal=Control.SIZE_EXPAND_FILL;inner.add_theme_constant_override("separation",8);sc.add_child(inner)
	vb.add_child(UI.button("رجوع",func(): panel_box.queue_free();panel_box=null,22))
	return inner

func _open_chars():
	var box:=_panel("الشخصيات")
	for id in Chars.PCH:
		var c:Dictionary=Chars.PCH[id];var ok:bool=G.story>=int(c.unlock)
		var row:=VBoxContainer.new();box.add_child(row)
		var b:=UI.button(("✔ " if id==G.char_id else "")+str(c.name)+("" if ok else "  🔒 (بعد مهمة %d)"%int(c.unlock)),func(): _pick_char(id),24);b.disabled=not ok;row.add_child(b)
		var d:=UI.label(str(c.bio)+"\n"+str(c.perk),17,Color(.85,.85,.9),0);d.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;d.custom_minimum_size=Vector2(760,0);d.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;row.add_child(d)

func _pick_char(id:String):
	G.char_id=id;G.save_game();player.set_model(Chars.PCH[id].model);_make_friend()
	if panel_box: panel_box.queue_free();panel_box=null
	msg("دلوقتي بتلعب بـ"+str(Chars.PCH[id].name),"",2)

func _open_settings():
	var box:=_panel("الإعدادات")
	box.add_child(UI.label("الجودة (بتتطبق لما تفتح اللعبة تاني)",22,Color.WHITE,1))
	for q in [["high","عالية — أحلى شكل"],["mid","متوسطة — أسرع"],["low","خفيفة — للموبايلات الضعيفة"]]:
		box.add_child(UI.button(("✔ " if quality==q[0] else "")+q[1],func(): G.settings.quality=q[0];G.settings.set=1;G.save_game();_open_settings(),22))
	box.add_child(UI.label("الطقس",22,Color.WHITE,1))
	for w in ["clear","cloudy","rain"]:
		box.add_child(UI.button(str(SkyCycle.WX[w].name),func(): sky.set_weather(w),22))
	box.add_child(UI.label("التحكم: WASD/الأسهم للمشي والسواقة · Shift جري · Space نط/فرامل يد · F اركب/انزل · E اتكلم/اشتري · 1 عربيتك · J شغلانة · M الخريطة · Esc إيقاف",17,Color(.8,.8,.9),0))
	(box.get_child(box.get_child_count()-1) as Label).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	(box.get_child(box.get_child_count()-1) as Label).custom_minimum_size=Vector2(760,0)

func _open_dealer():
	paused=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var box:=_panel("معرض عربيات تاناكا")
	panel_box.tree_exited.connect(func(): paused=false;if started and not touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED)
	var disc:=.85 if G.char_id=="tanaka" else 1.0
	for k in Vehicle.CFG:
		var c:Dictionary=Vehicle.CFG[k]
		if int(c.price)<=0 or k=="plane": continue
		var price:=int(int(c.price)*disc);var own:=G.owned.has(k)
		var t:=str(c.name)+" — "+str(c.d)+("   ✔ عندك" if own else "   ¥"+UI.money(price))
		box.add_child(UI.button(t,func():
			if own: G.settings.car=k;G.save_game();msg("اخترت "+str(c.name),"اضغط 1 عشان تجيلك",2);return
			if G.money<price: msg("الفلوس مش مكفية","",1.5);return
			G.add_money(-price);G.owned.append(k);G.settings.car=k;G.save_game();msg("مبروك! "+str(c.name),"اضغط 1 عشان تجيلك",2.5);_open_dealer(),20))

func _notification(what:int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_APPLICATION_PAUSED: G.save_game()
