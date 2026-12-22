extends Node3D
# Tokyo Neon (Godot) — main game: world, input, HUD, menus, story flow.

var world:Node3D
var city:City
var sky:SkyCycle
var player:Player
var cam:Camera3D
var peds:Peds
var missions:Missions
var weapons:Weapons
var interiors:Interiors
var fx:FX
var trains:Trains
var extras:Extras
var races:Races
var online:Online
var fw_show:={}
var aim_toggle:=false
var sfx_pool:=[]
var sfx_cache:={}
var fade_rect:ColorRect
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
var l_drift:Label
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
var touch_ui:TouchUI
var safe_l:=0.0      # notch / cut-out insets in viewport units (phones)
var safe_r:=0.0
var mis:VBoxContainer
var joy_id:=-1
var joy_center:=Vector2.ZERO
var joy_vec:=Vector2.ZERO
var look_id:=-1
var look_last:=Vector2.ZERO
var tbtn:={}
var IN:={"fire":false,"aim":false,"mx":0.0,"my":0.0,"cx":0.0,"cy":0.0,"run":false,"jump_p":false,"gas":0.0,"brake":0.0,"steer":0.0,"hb":false,"pitch":0.0,"wet":0.0}
var mouse_d:=Vector2.ZERO
var bigmap:=false

func _ready():
	quality=str(G.settings.get("quality","high"))
	touch=DisplayServer.is_touchscreen_available() or OS.get_environment("TN_TOUCH")=="1"
	if OS.has_feature("mobile") and not G.settings.has("set"): quality="mid"
	_build_ui()
	_show_loading("بنجهز طوكيو…")
	await get_tree().process_frame;await get_tree().process_frame
	world=Node3D.new();world.name="World";add_child(world)
	cam=Camera3D.new();cam.far=7000;cam.fov=64;world.add_child(cam);cam.current=true
	get_viewport().scaling_3d_scale={"high":1.0,"mid":.8,"low":.62}.get(quality,1.0)
	if quality!="high": get_viewport().msaa_3d=Viewport.MSAA_DISABLED
	Chars.VR_K={"high":1.0,"mid":.8,"low":.62}.get(quality,1.0)
	get_viewport().mesh_lod_threshold={"high":1.0,"mid":2.0,"low":4.0}.get(quality,1.0)
	city=City.new();city.name="City";world.add_child(city);city.build_all(quality)
	_show_loading("بنحط المحلات والشجر…");await get_tree().process_frame
	city.spawn_props();city.vrange_labels()
	city.places["cross"]=Vector2(City.rc(City.SN.x)+11,City.rc(City.SN.y)+11)
	sky=SkyCycle.new();world.add_child(sky);sky.setup(quality,city);sky.thunder.connect(func(): sfx("thunder",1.0))
	_show_loading("بنجهز الناس والعربيات…");await get_tree().process_frame
	player=Player.new();world.add_child(player);player.setup(city,cam,Chars.PCH[G.char_id].model)
	var hp:Vector2=city.places.home;player.position=Vector3(hp.x,city.ground_y(hp.x,hp.y),hp.y)
	player.yaw=PI;player.cam_yaw=0
	player.crashed.connect(_on_crash)
	var ntraf:int={"high":40,"mid":26,"low":14}.get(quality,26)
	for i in ntraf:
		var v:=Vehicle.new();world.add_child(v);v.setup(Vehicle.TRAF[i%Vehicle.TRAF.size()],city);v.ai_init();cars.append(v)
	trains=Trains.new();trains.name="Trains";world.add_child(trains);trains.setup(quality)
	peds=Peds.new();peds.name="Peds";world.add_child(peds);peds.setup(city,{"high":40,"mid":24,"low":12}.get(quality,24))
	fx=FX.new();fx.name="FX";world.add_child(fx);fx.setup(quality)
	weapons=Weapons.new();weapons.name="Weapons";world.add_child(weapons);weapons.setup(self,city,fx);_touch_layout()
	_show_loading("بنجهز المحلات من جوه…");await get_tree().process_frame
	interiors=Interiors.new();interiors.name="Interiors";world.add_child(interiors);interiors.setup(self,city)
	missions=Missions.new();missions.name="Missions";world.add_child(missions);missions.setup(self,city)
	missions.message.connect(func(a,b): msg(a,b,3.0))
	missions.finished.connect(func(_r): _place_friend();get_tree().create_timer(4.0).timeout.connect(func(): Ads.mission_done(started and not paused and panel_box==null and not in_dialog and not weapons.dead)))
	extras=Extras.new();extras.name="Extras";world.add_child(extras);extras.setup(self,city)
	races=Races.new();races.name="Races";world.add_child(races);races.setup(self,city)
	online=Online.new();online.name="Online";world.add_child(online);online.setup(self,city)
	_spawn_my_car()
	_make_friend()
	_audio();_apply_vol()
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
	if G.tune.has(k): my_car.apply_tune(G.tune[k])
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

# rebuild the player's car in place (after a paint change the original paint has to come back)
func _respawn_my_car_here():
	var o:=my_car;if not o or not is_instance_valid(o): return
	var v:=Vehicle.new();world.add_child(v);v.setup(o.key,city);v.position=o.position;v.h=o.h;v.rotation.y=o.h;v.hp=o.hp;v.nitro=o.nitro
	if G.tune.has(o.key): v.apply_tune(G.tune[o.key])
	var inside:=player.car==o
	cars.erase(o);o.queue_free();my_car=v;cars.append(v)
	if inside: player.enter(v)
	else: v.parked=true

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
		var h:Vector2=city.places.home;friend.position=Vector3(h.x+7,.18,h.y-1);friend.get_node("Star").visible=G.ch2<missions.ch2_list().size() or G.ch4<missions.ch4_list().size() or G.ch5<missions.ch5_list().size();return
	var at:Vector2=L[G.story].at
	friend.position=Vector3(at.x,city.ground_y(at.x,at.y),at.y);friend.get_node("Star").visible=true

# ---------------------------------------------------------------- frame
func _process(dt:float):
	dt=minf(dt,.05)
	if not sky or not player: return
	# bottom banner (Android only): never over menus, panels, cut-scenes, photo mode or the death screen
	Ads.set_wanted(started and not paused and panel_box==null and not in_dialog and extras!=null and not extras.photo and not weapons.dead and interiors.inside==null)
	if not started:
		if city and cam:
			menu_t+=dt*.05
			cam.global_position=Vector3(sin(menu_t)*420,170,cos(menu_t)*420);cam.look_at(Vector3(0,30,0))
			G.minute=fmod(G.minute+dt*2.0,1440.0);sky.update(dt,cam)
		return
	if extras: extras.update(dt)
	if paused or bigmap:
		if online.active: online.update(dt)
		return
	_read_input(dt)
	# clock & weather
	G.minute+=dt*1.0
	if G.minute>=1440: G.minute-=1440;G.day+=1
	wx_t-=dt
	if wx_t<=0 and not online.active:
		wx_t=randf_range(240,600);var r:=randf();sky.set_weather("storm" if r<.1 else ("rain" if r<.28 else ("cloudy" if r<.52 else "clear")))
	IN.wet=sky.rain_amt
	player.aim=weapons.aiming() and not player.car
	player.indoor=interiors.solid if interiors.inside!=null else Callable()
	if not in_dialog and not weapons.dead and not online.frozen:
		if player.car and player.car.m.type=="plane": _fly(dt)
		else: player.update(dt,IN)
	else:
		player.update(dt,{"mx":0.0,"my":0.0,"cx":0.0,"cy":0.0,"run":false,"jump_p":false,"gas":0.0,"brake":1.0,"steer":0.0,"hb":false,"wet":0.0})
	# safety net: never touch a car that was freed somewhere else
	for v in cars:
		if not is_instance_valid(v): cars=cars.filter(func(x): return is_instance_valid(x));break
	if my_car!=null and not is_instance_valid(my_car): my_car=null
	var outside:bool=interiors.inside==null
	if outside and not online.active:
		_traffic(dt)
		var hits:=peds.update(dt,player.position,[player.car] if player.car else [])
		if hits>0:
			msg("خبطت حد!","خلي بالك من الناس",1.5)
			if not (missions.active() and missions.cur.get("combat",false)): missions.add_star(1)
	weapons.update(dt)
	_dialog_update(dt)
	interiors.update(dt)
	trains.update(dt,cam)
	_effects(dt)
	missions.update(dt,player.position,player.car!=null,player.car)
	races.update(dt,player.position,player.car)
	if online.active: online.update(dt)
	if missions.police.size() and outside: missions.police_drive(dt,player.position,IN.wet)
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
	if interiors.inside!=null:
		var sp=interiors.spot_near(player.position)
		if sp!=null and player.seat==null: near_action="spot"
		return
	if d.length()<3.2 and not player.car and not missions.active() and G.story<missions.story_list().size():
		near_action="talk"
	elif d.length()<3.2 and not player.car and not missions.active() and G.story>=missions.story_list().size() and G.ch2<missions.ch2_list().size():
		near_action="ch2"
	elif d.length()<3.2 and not player.car and not missions.active() and G.story>=missions.story_list().size() and G.ch2>=missions.ch2_list().size() and G.ch4<missions.ch4_list().size():
		near_action="ch4"
	elif d.length()<3.2 and not player.car and not missions.active() and G.story>=missions.story_list().size() and G.ch2>=missions.ch2_list().size() and G.ch4>=missions.ch4_list().size() and G.ch5<missions.ch5_list().size():
		near_action="ch5"
	elif not player.car and interiors.door_near(player.position)!=null:
		near_action="door"
	elif not player.car:
		var dl:Vector2=city.places.dealer
		if Vector2(player.position.x-dl.x,player.position.z-dl.y).length()<4: near_action="dealer"
		else:
			for f in city.food:
				if Vector2(player.position.x-f.x,player.position.z-f.z).length()<3: near_action="food:"+str(f.kind);break
	if near_action=="" and extras.garage_near(player.position) and (player.car==null or absf(player.car.speed)<4): near_action="garage"
	if near_action=="" and not player.car:
		var pk:=extras.prop_near(player.position)
		if pk!="": near_action="prop:"+pk
	if near_action=="" and not player.car:
		for v in cars:
			var c:Vehicle=v
			if Vector2(c.position.x-player.position.x,c.position.z-player.position.z).length()<c.L*.5+1.8: near_action="car";break
	if online.active and near_action!="car": near_action=""

# ---------------------------------------------------------------- input
func _unhandled_input(e:InputEvent):
	if not started: return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED: mouse_d+=e.relative
	if e is InputEventMouseButton and e.pressed and not touch and in_dialog and e.button_index==MOUSE_BUTTON_LEFT: _dlg_next();return
	if e is InputEventMouseButton and e.pressed and not touch and not paused and not in_dialog and e.button_index==MOUSE_BUTTON_LEFT and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: _toggle_pause() if not extras.photo else extras.photo_mode(false)
			KEY_P when not in_dialog and not paused: extras.open_phone()
			KEY_T when online.active and not in_dialog and not paused: online.ui.open_hub("chat")
			KEY_K when not in_dialog: extras.photo_mode(not extras.photo)
			KEY_F,KEY_ENTER when not in_dialog: _act_car()
			KEY_E: _action()
			KEY_M: _toggle_map()
			KEY_V: _cycle_cam()
			KEY_H: _horn()
			KEY_L: _lights()
			KEY_1: _call_car()
			KEY_J: _jobs()
			KEY_Q: weapons.cycle()
			KEY_R: extras.radio_next() if player.car else weapons.reload()
			KEY_G: open_wm() if interiors.inside!=null and interiors.inside.kind=="guns" else null
			KEY_SPACE when in_dialog: _dlg_next()
			KEY_ENTER when in_dialog: _dlg_next()
			KEY_SPACE: IN.jump_p=true
	if e is InputEventScreenTouch or e is InputEventScreenDrag: _touch(e)
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A: IN.jump_p=true if not in_dialog else false;if in_dialog: _dlg_next()
			JOY_BUTTON_Y: _act_car()
			JOY_BUTTON_X: _action()
			JOY_BUTTON_RIGHT_SHOULDER: weapons.cycle()
			JOY_BUTTON_DPAD_UP: extras.radio_next() if player.car else weapons.reload()
			JOY_BUTTON_BACK: extras.open_phone()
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
	IN.run=Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0,JOY_BUTTON_LEFT_SHOULDER) or tbtn.get("run",false) or (joy_id>=0 and joy_vec.length()>.93)
	var rt:=Input.get_joy_axis(0,JOY_AXIS_TRIGGER_RIGHT);var lt:=Input.get_joy_axis(0,JOY_AXIS_TRIGGER_LEFT)
	IN.gas=maxf(maxf(my,0),rt);IN.brake=maxf(maxf(-my,0),lt)
	IN.steer=mx
	if touch_ui and touch_ui.steer_on(): IN.steer=touch_ui.steer
	IN.hb=Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0,JOY_BUTTON_B) or tbtn.get("hb",false)
	IN.pitch=(1.0 if Input.is_key_pressed(KEY_SHIFT) or tbtn.get("up",false) else 0.0)-(1.0 if Input.is_key_pressed(KEY_SPACE) or tbtn.get("down",false) else 0.0)
	var cap:=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not paused and not in_dialog
	var foot:=player.car==null
	IN.fire=(cap and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or (foot and rt>.5) or (not foot and Input.is_joy_button_pressed(0,JOY_BUTTON_RIGHT_SHOULDER) and false) or tbtn.get("fire",false)
	IN.aim=(cap and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) or (foot and lt>.5) or aim_toggle
	if foot: IN.gas=maxf(my,0);IN.brake=maxf(-my,0)
	player.look_back=(player.car!=null) and (Input.is_key_pressed(KEY_B) or tbtn.get("back",false))
	if tbtn.get("gas",false): IN.gas=1.0
	if tbtn.get("brake",false): IN.brake=1.0
	if player.car: player.car.want_boost=(not foot) and (Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_N) or Input.is_joy_button_pressed(0,JOY_BUTTON_LEFT_SHOULDER) or tbtn.get("nitro",false)) and player.car.m.type!="plane"
	var rx:=Input.get_joy_axis(0,JOY_AXIS_RIGHT_X);var ry:=Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y)
	IN.cx=mouse_d.x+(rx*900*dt if absf(rx)>.15 else 0.0);IN.cy=mouse_d.y+(ry*600*dt if absf(ry)>.15 else 0.0);mouse_d=Vector2.ZERO
	if online.active:
		if panel_box!=null:   # a menu is open over the live world: don't drive / walk while typing
			IN.mx=0.0;IN.my=0.0;IN.gas=0.0;IN.brake=1.0 if player.car else 0.0;IN.steer=0.0;IN.run=false;IN.hb=false;IN.fire=false;IN.cx=0.0;IN.cy=0.0
		elif online.invert:
			IN.steer=-float(IN.steer)

func _cycle_cam():
	if not player.car or player.car.m.type=="plane": return
	player.cam_mode=(player.cam_mode+1)%3
	msg(Player.CAM_NAMES[player.cam_mode],"",1.0)

var horn_t:=0.0
func _horn():
	if player.car==null or horn_t>0: return
	horn_t=.35;sfx("horn")
	# pedestrians and traffic ahead react to the horn
	for v in cars:
		var c:Vehicle=v
		if c!=player.car and not c.ai.is_empty() and c.position.distance_to(player.car.position)<30: c.ai.wait=.0

func _lights():
	if player.car==null: return
	var c:=player.car;c.hl_on=not c.hl_on;c.set_headlights(c.hl_on)
	msg("الأنوار شغالة" if c.hl_on else "الأنوار مقفولة","",1.0)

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
	elif near_action=="ch2":
		var i:int=G.ch2;var def:Dictionary=missions.ch2_list()[i];def["ch2"]=i
		dialog(def.lines,func(): missions.start(def,false);msg(str(def.t),"الفصل %s"%("التاني" if i<5 else "التالت (الفرح)"),2.5))
	elif near_action=="door":
		var dd=interiors.door_near(player.position)
		if dd!=null: fade(func(): interiors.enter(str(dd.kind)))
	elif near_action=="spot":
		var sp=interiors.spot_near(player.position)
		if sp!=null:
			if str(sp.txt)=="اخرج": fade(func(): interiors.leave())
			else: (sp.fn as Callable).call()
	elif near_action=="ch4":
		var i4:int=G.ch4;var def4:Dictionary=missions.ch4_list()[i4];def4["ch4"]=i4
		if extras.busy(): extras.stop_gig()
		dialog(def4.lines,func(): missions.start(def4,false);msg(str(def4.t),"الفصل الرابع · ليالي الياكوزا",2.5))
	elif near_action=="ch5":
		var i5:int=G.ch5;var def5:Dictionary=missions.ch5_list()[i5];def5["ch5"]=i5
		if extras.busy(): extras.stop_gig()
		dialog(def5.lines,func(): missions.start(def5,false);msg(str(def5.t),"الفصل الخامس · ملوك الأسفلت",2.5))
	elif near_action=="garage": extras.open_garage()
	elif near_action.begins_with("prop:"): extras.open_prop(near_action.substr(5))
	elif near_action=="dealer": _open_dealer()
	elif near_action.begins_with("food:"):
		var price:=800
		if G.money<price: msg("الفلوس مش مكفية","",1.5);return
		G.add_money(-price);G.hp=100;msg("أكلت أكلة حلوة!","-¥800 · الصحة رجعت 100%",2)
	elif near_action=="car": _act_car()

func _call_car():
	if player.car: return
	if online.active and online.in_act and online.ph!="idle": msg("مش وقته","",1.0);return
	_spawn_my_car();msg("عربيتك جت!","",1.5)

func _jobs():
	if online.active: online.ui.open_hub();return
	if races.active(): races.stop("",true)
	if missions.active() or not missions.job.is_empty(): msg("خلّص اللي في إيدك الأول","",1.5);return
	missions.start_job()

# ---------------------------------------------------------------- dialog
# ---------------------------------------------------------------- HUD
func sfx(k:String,vol:=1.0):
	if sfx_pool.is_empty() or vol<.03: return
	if not sfx_cache.has(k): sfx_cache[k]=_make_sfx(k)
	var pl:AudioStreamPlayer=null
	for p in sfx_pool:
		if not (p as AudioStreamPlayer).playing: pl=p;break
	if pl==null: pl=sfx_pool[randi()%sfx_pool.size()]
	pl.stream=sfx_cache[k];pl.volume_db=linear_to_db(vol)-4;pl.pitch_scale=randf_range(.94,1.06);pl.play()

func sfx_at(k:String,p:Vector3):
	sfx(k,maxf(0,1.0-p.distance_to(cam.global_position)/130.0)*.8)

func _make_sfx(k:String)->AudioStreamWAV:
	var rate:=22050;var dur:float={"shot":.38,"reload":.6,"door":.35,"crash":.5,"boom":1.6,"fw":1.4,"horn":.5,"coin":.45,"ach":.9,"shutter":.25,"thunder":2.8}.get(k,.18)
	var gen:=AudioStreamWAV.new();gen.format=AudioStreamWAV.FORMAT_16_BITS;gen.mix_rate=rate
	var n:=int(rate*dur);var data:=PackedByteArray();data.resize(n*2);var lp:=0.0
	for i in n:
		var t:=float(i)/rate;var v:=0.0
		match k:
			"check": v=sin(TAU*1320*t)*exp(-t*14)*.35
			"shot":
				var nz:=randf()*2-1;var cut:=lerpf(.9,.08,minf(1,t/.2));lp+=(nz-lp)*cut
				v=lp*exp(-t*13)*.9+sin(TAU*lerpf(150,42,minf(1,t/.13))*t)*exp(-t*20)*.6
			"click": v=(1.0 if fmod(t*1800,1)<.5 else -1.0)*exp(-t*90)*.15
			"reload": v=((1.0 if fmod(t*1800,1)<.5 else -1.0)*exp(-t*90)+(1.0 if fmod(t*1200,1)<.5 else -1.0)*exp(-maxf(0,t-.35)*90)*(1.0 if t>.35 else 0.0))*.12
			"hit": v=sin(TAU*lerpf(220,70,minf(1,t/.08))*t)*exp(-t*28)*.5
			"thud": lp+=((randf()*2-1)-lp)*.06;v=lp*exp(-t*18)*1.6+sin(TAU*80*t)*exp(-t*20)*.4
			"whoosh": lp+=((randf()*2-1)-lp)*.2;v=lp*sin(PI*minf(1,t/.18))*.4
			"door": v=sin(TAU*520*t)*exp(-t*9)*.15+sin(TAU*390*maxf(0,t-.12))*exp(-maxf(0,t-.12)*9)*.15*(1.0 if t>.12 else 0.0)
			"crash": v=(randf()-.5)*exp(-t*9)*1.2
			"horn": v=(signf(sin(TAU*415*t))*.5+signf(sin(TAU*349*t))*.5)*.16*minf(1,t*40)*minf(1,(.5-t)*20)
			"coin": v=(sin(TAU*988*t)*(1.0 if t<.08 else 0.0)+sin(TAU*1319*t)*(1.0 if t>=.08 else 0.0))*exp(-maxf(0,t-.08)*7)*.28
			"ach":
				var nt:=[523.0,659.0,784.0,1047.0];var ix:=mini(3,int(t/.12))
				v=(sin(TAU*nt[ix]*t)+.4*sin(TAU*nt[ix]*2*t))*exp(-(t-ix*.12)*(5.0 if ix==3 else 9.0))*.22
			"shutter": lp+=((randf()*2-1)-lp)*.5;v=lp*(exp(-t*60)+exp(-maxf(0,t-.11)*60)*(1.0 if t>.11 else 0.0))*.5
			"thunder":   # low rumble: filtered noise, a sharp crack first, then it rolls away
				lp+=((randf()*2-1)-lp)*.015;v=lp*(exp(-t*1.3)*5.5+(exp(-t*40)*.0)+maxf(0,sin(t*3.0))*exp(-t*.8)*1.2)+(randf()*2-1)*exp(-t*50)*.3
			"boom","fw": lp+=((randf()*2-1)-lp)*.05;v=lp*exp(-t*(3.0 if k=="boom" else 4.5))*2.2
			_: v=sin(TAU*660*t)*exp(-t*14)*.2
		data.encode_s16(i*2,int(clampf(v,-1,1)*32000))
	gen.data=data;return gen

func _audio():
	engine=AudioStreamPlayer.new();var g:=AudioStreamGenerator.new();g.mix_rate=22050;g.buffer_length=.1;engine.stream=g;engine.volume_db=-14;add_child(engine);engine.play()
	engine_pb=engine.get_stream_playback()
	beep=AudioStreamPlayer.new();beep.volume_db=-6;add_child(beep)
	for i in 8:
		var p:=AudioStreamPlayer.new();add_child(p);sfx_pool.append(p)
	# voice-over: pre-generated lines (dev/voice_gen.py) + loudness envelopes for lip sync
	vo=AudioStreamPlayer.new();add_child(vo)
	if FileAccess.file_exists("res://voice/env.json"):
		var d=JSON.parse_string(FileAccess.get_file_as_string("res://voice/env.json"))
		if d is Dictionary: vo_env=d

# ---------------------------------------------------------------- voice-over + lip sync
var vo:AudioStreamPlayer
var vo_env:={}
var vo_key:=""
var vo_len:=0.0
var talker:Node3D
func _jaw_of(n:Node3D)->JawMod:
	if n==null or not is_instance_valid(n): return null
	if n.has_meta("jawm"): return n.get_meta("jawm")
	var sk:=Chars.skel_of(n)
	if sk==null: return null
	var m:=JawMod.new();sk.add_child(m);n.set_meta("jawm",m);return m
func _vo_say(vid:String,txt:String):
	vo.stop();vo_key="";vo_len=0.0
	var k:=(vid+"|"+txt).md5_text();var path:="res://voice/%s.ogg"%k
	if float(G.settings.get("vo",100))<=0 or not ResourceLoader.exists(path): return
	var s:AudioStream=load(path)
	vo.stream=s;vo.volume_db=linear_to_db(maxf(.0001,float(G.settings.get("vo",100))/100.0));vo.play()
	vo_key=k;vo_len=s.get_length()
func _vo_level()->float:
	# 0..1 mouth opening for the current line: real loudness when we have audio, a talking rhythm otherwise
	if vo_key!="" and vo.playing and vo_env.has(vo_key):
		var e:String=vo_env[vo_key];var i:=int(vo.get_playback_position()*30.0)
		if i>=0 and i<e.length(): return clampf(float("0123456789abcdefghij".find(e[i]))/19.0,0,1)
		return 0.0
	if vo_key=="" and dlg_lines.size()>dlg_i:
		var est:=maxf(1.6,str(dlg_lines[dlg_i]).length()*.06)
		if dlg_t<est: return clampf((sin(dlg_t*17.0)*.5+.5)*(sin(dlg_t*5.3)*.35+.65),0,1)
	return 0.0
func _jaw_all(v:float,who:Node3D):
	for n in [player.model if player else null,friend]:
		var m:=_jaw_of(n)
		if m: m.open=v if n==who else 0.0

func _engine_audio():
	if not engine_pb: return
	var on:=player.car!=null
	var sp:=absf(player.car.speed) if on else 0.0
	var cr:=player.car.rpm if (on and player.car.m.type!="plane") else 0.0
	var f:=40.0+fmod(sp*2.2,26.0)*3.0+sp*.9
	if on and player.car.m.type!="plane": f=38.0+cr*135.0+float(player.car.gear)*4.0
	var amp:=.16+minf(.2,IN.gas*.2) if on else 0.0
	if on and player.car.boosting: amp+=.06
	var n:=engine_pb.get_frames_available()
	for i in n:
		eng_phase=fmod(eng_phase+f/22050.0,1.0)
		var v:=(sin(eng_phase*TAU)+.5*sin(eng_phase*TAU*2.0)+.25*(randf()-.5))*amp
		engine_pb.push_frame(Vector2(v,v))

# ---------------------------------------------------------------- UI building
# ---------------------------------------------------------------- menus
func _notification(what:int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_APPLICATION_PAUSED: G.save_game()

# ---------------------------------------------------------------- v2: weapons, shops, effects, chapter 2/3
func fr_name()->String: return "لوجيه" if G.char_id!="lojeh" else "زيجون"

func give_vehicle_at(k:String,p:Vector3):
	var v:=Vehicle.new();world.add_child(v);v.setup(k,city);v.position=p;v.h=randf()*TAU;v.rotation.y=v.h;v.parked=true;cars.append(v)
	get_tree().create_timer(160).timeout.connect(func(): if is_instance_valid(v) and v!=player.car: cars.erase(v);v.queue_free())

func msg_later(a:String,b:String,t:float):
	get_tree().create_timer(3.2).timeout.connect(func(): msg(a,b,t))

func fade(cb:Callable):
	if not fade_rect:
		fade_rect=ColorRect.new();fade_rect.color=Color(0,0,0,0);fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT);fade_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE;root_ui.add_child(fade_rect)
	var tw:=create_tween();tw.tween_property(fade_rect,"color:a",1.0,.25);tw.tween_callback(cb);tw.tween_property(fade_rect,"color:a",0.0,.35)

func fireworks_show(p:Vector3,dur:float,fest:=false):
	fw_show={"p":Vector3(p.x,70,p.z),"r":70.0 if not fest else 120.0,"t":dur,"cd":.2,"fest":fest}

func _on_crash(imp:float):
	if imp>14: msg("اتخبطت!","",1.2)
	var c:=player.car
	if not c: return
	fx.sparks(c.position+Vector3(sin(c.h),0,cos(c.h))*c.L*.45,int(clampf(imp,6,40)),clampf(imp*.5,6,16))
	sfx("crash",clampf(imp/30.0,.3,1.0))
	if c.m.type!="plane":
		c.hp-=imp*.7
		if c.hp<=0: _explode(c)

func _explode(c:Vehicle):
	if c.burnt: return
	c.burnt=true;fx.explosion(c.position);sfx_at("boom",c.position)
	if player.car==c:
		player.exit_car();weapons.hurt(45)
	elif player.position.distance_to(c.position)<7: weapons.hurt(30)
	c.ai={};c.parked=true;c.speed=0;c.vx=0;c.vz=0
	for mi in c.find_children("*","MeshInstance3D",true,false):
		var m:MeshInstance3D=mi;m.material_overlay=_burnt_mat()
	for e in weapons.enemies:
		if not e.dead and Vector2(float(e.x)-c.position.x,float(e.z)-c.position.z).length()<6: weapons._dmg_en(e,999,(Vector3(e.x,0,e.z)-c.position).normalized())
	for p in peds.list:
		if p.down<=0 and (p.m as Node3D).position.distance_to(c.position)<6: peds.kill(p,((p.m as Node3D).position-c.position).normalized())
	get_tree().create_timer(40).timeout.connect(func(): if is_instance_valid(c) and c!=player.car and c!=my_car: cars.erase(c);c.queue_free())
	if c==my_car: msg("عربيتك اتحرقت!","اضغط 1 عشان تجيلك واحدة جديدة",2.5)

var _bm:StandardMaterial3D
func _burnt_mat()->StandardMaterial3D:
	if not _bm: _bm=StandardMaterial3D.new();_bm.albedo_color=Color(.04,.035,.03,.85);_bm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;_bm.roughness=1
	return _bm

var fx_t:=0.0
var skid_t:=0.0
var drift_show:=0.0
var drift_bank_t:=0.0
var drift_bank_txt:=""
func _effects(dt:float):
	fx_t+=dt
	horn_t=maxf(0,horn_t-dt)
	var c:=player.car
	if c and c.last_drift>0.0:
		var pts:=int(c.last_drift);c.last_drift=0.0
		var pay:=int(pts/12.0)
		races.on_bank(pts);missions.on_bank(pts)
		if online.active: online.on_bank(pts)
		if pay>0:
			G.add_money(pay);G.stat.drift=float(G.stat.drift)+float(pts)*.02
			drift_bank_txt="درفت  %d  ·  +¥%s"%[pts,UI.money(pay)];drift_bank_t=2.6
	if c and c.m.type!="plane" and not c.burnt:
		var f:=Vector3(sin(c.h),0,cos(c.h));var r:=Vector3(f.z,0,-f.x)
		var rear:=c.position-f*c.L*.36
		if (c.slip>4 and absf(c.speed)>5) or (IN.hb and absf(c.speed)>6):
			var amt:=clampf((c.slip-3)/8.0,.25,1.0)
			fx.tire_smoke(rear+r*c.W*.4,amt,sky.rain_amt);fx.tire_smoke(rear-r*c.W*.4,amt,sky.rain_amt)
			if sky.rain_amt>.3: fx.splash(rear+r*c.W*.4)
			if c.surf<2 and c.m.type=="car" and skid_t<=0.0:
				skid_t=.035;var sa:=clampf((c.slip-3)/10.0,.15,.65)
				fx.skid(rear+r*c.W*.4,atan2(c.vx,c.vz) if Vector2(c.vx,c.vz).length()>2 else c.h,sa);fx.skid(rear-r*c.W*.4,atan2(c.vx,c.vz) if Vector2(c.vx,c.vz).length()>2 else c.h,sa)
		skid_t-=dt
		if c.surf>=2 and absf(c.speed)>6: fx.dust(rear+r*c.W*.4,.7,c.surf==3);fx.dust(rear-r*c.W*.4,.7,c.surf==3)
		if fmod(fx_t,.12)<dt and absf(c.speed)<12: fx.exhaust(c.position-f*(c.L*.5+.1)+Vector3(0,.35,0)+r*c.W*.25,-f)
		if c.hp<40 and randf()<dt*14: fx.emit(FX.ALPHA,c.position+f*c.L*.35+Vector3(0,1,0),Vector3(randf()-.5,2,randf()-.5),1.6,.4,2.2,Color(.15,.15,.16,.5),-.2,.6)
	for v in cars:
		var cc:Vehicle=v
		if cc.burnt and randf()<dt*10 and cc.visible: fx.emit(FX.ADD if randf()<.4 else FX.ALPHA,cc.position+Vector3(randf()-.5,1.2,randf()-.5),Vector3(randf()-.5,2.4,randf()-.5),1.2,.6,2.4,Color(3,1.2,.3) if randf()<.4 else Color(.1,.1,.1,.55),-.3,.5)
	if interiors.inside!=null: return
	var cp:=cam.global_position
	# rain splashes around the camera
	if sky.rain_amt>.3:
		for i in int(sky.rain_amt*3):
			var p:=cp+Vector3(randf_range(-14,14),0,randf_range(-14,14));p.y=city.ground_y(p.x,p.z)+.02;fx.splash(p)
	# cherry blossom petals in the park and at the shrine
	for k in ["park","shrine"]:
		if city.places.has(k):
			var pp:Vector2=city.places[k]
			if Vector2(cp.x-pp.x,cp.z-pp.y).length()<90 and randf()<dt*22:
				fx.petal(Vector3(pp.x+randf_range(-30,30),randf_range(5,11),pp.y+randf_range(-30,30)))
	# steam from ramen shops
	for f2 in city.food:
		if f2.kind=="ramen" and randf()<dt*5 and Vector2(cp.x-float(f2.x),cp.z-float(f2.z)).length()<60: fx.steam(Vector3(f2.x,2.6,f2.z))
	# fireworks: shows + the Saturday-night festival over Odaiba
	var hm:=fmod(G.minute,1440.0);var fest:=G.day%7==5 and hm>=1230 and hm<1320
	if fest and fw_show.is_empty():
		var fp:Vector2=city.places.ferris;fireworks_show(Vector3(fp.x+40,0,fp.y+60),1e9,true)
		if G.fest_seen!=G.day: G.fest_seen=G.day;msg("مهرجان الألعاب النارية!","كل سبت بالليل فوق أودايبا · روح اتفرّج",4)
	if not fest and fw_show.get("fest",false): fw_show={}
	if not fw_show.is_empty():
		fw_show.t=float(fw_show.t)-dt;fw_show.cd=float(fw_show.cd)-dt
		if float(fw_show.cd)<=0:
			fw_show.cd=.35+randf()*.7
			for k2 in (2 if randf()<.3 else 1):
				var bp:Vector3=fw_show.p+Vector3((randf()-.5)*float(fw_show.r),randf()*30,(randf()-.5)*float(fw_show.r))
				fx.firework(bp);get_tree().create_timer(minf(2,bp.distance_to(cp)/340.0)).timeout.connect(func(): sfx("fw",clampf(1.0-bp.distance_to(cam.global_position)/900.0,.05,.5)))
		if float(fw_show.t)<=0: fw_show={}

# ---------------------------------------------------------------- shop panels

# ================================================================ UI (same look as the web version)
var l_mt:Label
var l_md:Label
var hint_box:PanelContainer
var l_hint_k:Label
var l_hint:Label
var keysbar:HFlowContainer
var keys_sig:=""
var dash:Control
var tbar:HBoxContainer
var stars_c:Control
var cine_top:ColorRect
var cine_bot:ColorRect
var sub_l:RichTextLabel
var skip_b:Button
var dlg_t:=0.0
var cut_key:=""
var cut_kt:=0.0
var cut_on:=false
var portraits:={}

# on phones the UI is laid out in the web's CSS pixels: scale the canvas so 1 unit ≈ 1 CSS px
func _ui_scale():
	if not touch: return
	var win:=get_window()
	var sc:=DisplayServer.screen_get_scale()
	var h:=float(win.size.y)
	var css_h:=h/sc if sc>1.01 else h*160.0/maxf(160.0,float(DisplayServer.screen_get_dpi()))
	if OS.get_environment("TN_CSSH")!="": css_h=float(OS.get_environment("TN_CSSH"))
	css_h=clampf(css_h,360.0,900.0)
	var w:=float(win.size.x)
	var vh:=720.0 if w/maxf(1.0,h)>=1280.0/720.0 else 1280.0*h/maxf(1.0,w)
	win.content_scale_factor=clampf(vh/css_h,1.0,2.4)

func _off(c:Control,l:float,t:float,r:float,b:float):
	c.offset_left=l;c.offset_top=t;c.offset_right=r;c.offset_bottom=b

func _build_ui():
	_ui_scale()
	ui=CanvasLayer.new();add_child(ui)
	root_ui=Control.new();root_ui.layout_direction=Control.LAYOUT_DIRECTION_LTR;root_ui.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.theme=UI.theme();root_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE;ui.add_child(root_ui)
	hud=Control.new();hud.set_anchors_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.visible=false;root_ui.add_child(hud)
	# radar (top-left, square)
	minimap=Control.new();minimap.position=Vector2(16,12);minimap.size=Vector2(172,172);minimap.clip_contents=true;minimap.draw.connect(_draw_map);minimap.mouse_filter=Control.MOUSE_FILTER_STOP;minimap.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT: map_z=1.8 if map_z==1.0 else (.6 if map_z==1.8 else 1.0));hud.add_child(minimap)
	# money / wanted stars / clock (top-right)
	l_money=UI.label("¥0",30,UI.GREEN,2);UI.shade(l_money,5);l_money.set_anchors_preset(Control.PRESET_TOP_RIGHT);_off(l_money,-336,4,-16,48);l_money.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;l_money.text_direction=Control.TEXT_DIRECTION_LTR;hud.add_child(l_money)
	stars_c=Control.new();stars_c.set_anchors_preset(Control.PRESET_TOP_RIGHT);_off(stars_c,-136,46,-16,68);stars_c.mouse_filter=Control.MOUSE_FILTER_IGNORE;stars_c.draw.connect(_draw_stars);hud.add_child(stars_c)
	l_clock=UI.label("",13,Color(1,1,1,.92),2);UI.shade(l_clock,3);l_clock.set_anchors_preset(Control.PRESET_TOP_RIGHT);_off(l_clock,-336,68,-16,88);l_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;hud.add_child(l_clock)
	l_stars=UI.label("",1,Color.WHITE,0);l_stars.visible=false;hud.add_child(l_stars)
	# round icon buttons (top-centre)
	tbar=HBoxContainer.new();tbar.set_anchors_preset(Control.PRESET_CENTER_TOP);tbar.add_theme_constant_override("separation",6);tbar.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(tbar)
	for it in [["map",_toggle_map],["phone",func(): extras.open_phone()],["car",_call_car],["char",_open_chars],["pause",_toggle_pause]]:
		tbar.add_child(_ib(str(it[0]),it[1]))
	_off(tbar,-113,10,113,50)
	# district + mission timer
	l_dist=UI.label("",16,Color.WHITE,2);UI.shade(l_dist,4);l_dist.set_anchors_preset(Control.PRESET_CENTER_TOP);_off(l_dist,-300,56,300,82);hud.add_child(l_dist)
	l_timer=UI.label("",16,UI.GOLD,2);UI.shade(l_timer,4);l_timer.set_anchors_preset(Control.PRESET_CENTER_TOP);_off(l_timer,-300,78,300,102);l_timer.text_direction=Control.TEXT_DIRECTION_LTR;hud.add_child(l_timer)
	# objective: bottom-centre on desktop, under the top bar on phones
	mis=VBoxContainer.new();mis.add_theme_constant_override("separation",0);mis.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(mis)
	l_mt=UI.label("",14,UI.GOLD,2);UI.shade(l_mt,3);mis.add_child(l_mt)
	l_md=UI.label("",18 if not touch else 15,Color.WHITE,1);UI.shade(l_md,4);l_md.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;mis.add_child(l_md)
	if touch: mis.set_anchors_preset(Control.PRESET_CENTER_TOP);_off(mis,-230,104,230,164)
	else: mis.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);mis.grow_vertical=Control.GROW_DIRECTION_BEGIN;_off(mis,-320,-84,320,-22)
	l_obj=l_md
	# big centre message
	l_msg=UI.label("",36,UI.GOLD,2);UI.shade(l_msg,6);l_msg.set_anchors_preset(Control.PRESET_HCENTER_WIDE);l_msg.anchor_top=.24 if not touch else 0.0;l_msg.anchor_bottom=l_msg.anchor_top;l_msg.offset_top=0 if not touch else 172;l_msg.offset_bottom=50 if not touch else 210;if touch: l_msg.add_theme_font_size_override("font_size",28);l_msg.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hud.add_child(l_msg)
	l_drift=UI.label("",30,Color("#ff8a2e"),2);UI.shade(l_drift,6);l_drift.set_anchors_preset(Control.PRESET_HCENTER_WIDE);l_drift.anchor_top=.17 if not touch else 0.0;l_drift.anchor_bottom=l_drift.anchor_top;l_drift.offset_top=0 if not touch else 168;l_drift.offset_bottom=44 if not touch else 202;l_drift.visible=false;if touch: l_drift.add_theme_font_size_override("font_size",26)
	hud.add_child(l_drift)
	l_msub=UI.label("",15,Color.WHITE,2);UI.shade(l_msub,4);l_msub.set_anchors_preset(Control.PRESET_HCENTER_WIDE);l_msub.anchor_top=l_msg.anchor_top;l_msub.anchor_bottom=l_msg.anchor_top;l_msub.offset_top=50 if not touch else 208;l_msub.offset_bottom=76 if not touch else 230;hud.add_child(l_msub)
	# action hint ("E  talk") above the objective (desktop only; phones get the white action button)
	hint_box=PanelContainer.new();hint_box.add_theme_stylebox_override("panel",UI.box(Color(0,0,0,.55),4,14,4));hint_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);hint_box.grow_horizontal=Control.GROW_DIRECTION_BOTH;hint_box.grow_vertical=Control.GROW_DIRECTION_BEGIN;_off(hint_box,0,-120,0,-120);hint_box.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(hint_box)
	var hh:=HBoxContainer.new();hh.add_theme_constant_override("separation",8);hint_box.add_child(hh)
	l_hint=UI.label("",15,Color.WHITE,1);hh.add_child(l_hint)
	var kp:=PanelContainer.new();kp.add_theme_stylebox_override("panel",UI.box(Color("#e8e8e8"),3,7,0));hh.add_child(kp)
	l_hint_k=UI.label("E",15,Color("#111"),2);kp.add_child(l_hint_k)
	hint_box.visible=false;l_prompt=l_hint
	# keys bar (desktop, bottom-left)
	keysbar=HFlowContainer.new();keysbar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT);keysbar.grow_vertical=Control.GROW_DIRECTION_BEGIN;_off(keysbar,16,-16,416,-16);keysbar.add_theme_constant_override("h_separation",6);keysbar.add_theme_constant_override("v_separation",6);keysbar.mouse_filter=Control.MOUSE_FILTER_IGNORE;keysbar.visible=not touch;hud.add_child(keysbar)
	# speedometer
	dash=Control.new();dash.mouse_filter=Control.MOUSE_FILTER_IGNORE;dash.draw.connect(_draw_dash);dash.visible=false;hud.add_child(dash)
	if touch: dash.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);dash.grow_horizontal=Control.GROW_DIRECTION_BOTH;_off(dash,-56,-150,56,-8)
	else: dash.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT);_off(dash,-20-170,-18-190,-20,-18)
	l_speed=UI.label("",1,Color.WHITE,0);l_speed.visible=false;hud.add_child(l_speed)
	if touch:
		touch_ui=TouchUI.new();hud.add_child(touch_ui);touch_ui.setup(self)
		get_viewport().size_changed.connect(_touch_layout);touch_ui.relaid.connect(_touch_layout);_touch_layout()
	_build_bigmap()
	# cinematic letterbox + subtitles (dialogs)
	cine_top=ColorRect.new();cine_top.color=Color.BLACK;cine_top.set_anchors_preset(Control.PRESET_TOP_WIDE);cine_top.mouse_filter=Control.MOUSE_FILTER_IGNORE;root_ui.add_child(cine_top)
	cine_bot=ColorRect.new();cine_bot.color=Color.BLACK;cine_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE);cine_bot.grow_vertical=Control.GROW_DIRECTION_BEGIN;cine_bot.mouse_filter=Control.MOUSE_FILTER_IGNORE;root_ui.add_child(cine_bot)
	sub_l=RichTextLabel.new();sub_l.bbcode_enabled=true;sub_l.fit_content=true;sub_l.scroll_active=false;sub_l.mouse_filter=Control.MOUSE_FILTER_IGNORE;sub_l.text_direction=Control.TEXT_DIRECTION_RTL
	sub_l.add_theme_font_override("normal_font",UI.font_b);sub_l.add_theme_font_override("bold_font",UI.font_k);sub_l.add_theme_font_size_override("normal_font_size",21);sub_l.add_theme_font_size_override("bold_font_size",21)
	sub_l.add_theme_color_override("font_shadow_color",Color(0,0,0,.9));sub_l.add_theme_constant_override("shadow_offset_y",2);sub_l.add_theme_constant_override("shadow_offset_x",0);sub_l.add_theme_constant_override("outline_size",5);sub_l.add_theme_color_override("font_outline_color",Color(0,0,0,.75))
	sub_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);sub_l.grow_vertical=Control.GROW_DIRECTION_BEGIN;sub_l.anchor_top=.89;sub_l.anchor_bottom=.89;sub_l.offset_left=-430;sub_l.offset_right=430;sub_l.offset_top=-80;sub_l.offset_bottom=-10;sub_l.visible=false;root_ui.add_child(sub_l)
	skip_b=UI.button("تخطّي ‹‹",func(): if in_dialog: dlg_i=dlg_lines.size()-1;_dlg_next(),15)
	for s in ["normal","hover","pressed"]: skip_b.add_theme_stylebox_override(s,StyleBoxEmpty.new())
	skip_b.modulate.a=.85;skip_b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT);_off(skip_b,18,-44,138,-10);skip_b.visible=false;root_ui.add_child(skip_b)
	# loading screen
	loading=ColorRect.new();(loading as ColorRect).color=Color("#0b0c0e");loading.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.add_child(loading)
	var lv:=VBoxContainer.new();lv.set_anchors_preset(Control.PRESET_CENTER);_off(lv,-260,-130,260,130);lv.add_theme_constant_override("separation",2);loading.add_child(lv)
	var t:=UI.label("طوكيو نيون",84,Color.WHITE,2);t.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;t.add_theme_color_override("font_shadow_color",Color(0,0,0,.6));t.add_theme_constant_override("shadow_offset_y",4);lv.add_child(t)
	var t2:=UI.label("TOKYO · NEON CITY",13,UI.GOLD,2);t2.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;t2.text_direction=Control.TEXT_DIRECTION_LTR;lv.add_child(t2)
	var sp:=Control.new();sp.custom_minimum_size=Vector2(0,20);lv.add_child(sp)
	var bar:=ColorRect.new();bar.color=Color(1,1,1,.12);bar.custom_minimum_size=Vector2(520,4);lv.add_child(bar)
	var fill:=ColorRect.new();fill.color=UI.GOLD;fill.size=Vector2(0,4);fill.name="Fill";bar.add_child(fill)
	l_load=UI.label("",14,Color("#c8c9cc"),1);l_load.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;lv.add_child(l_load)
	loading.set_meta("fill",fill)

var load_k:=0
func _show_loading(t:String):
	loading.visible=true;l_load.text=t;load_k+=1
	var f:ColorRect=loading.get_meta("fill");f.size.x=520.0*minf(1.0,load_k/6.0)
func _hide_loading(): loading.visible=false

# round icon button with a drawn symbol (web ".ib")
func _ib(kind:String,cb:Callable)->Button:
	var b:=Button.new();b.custom_minimum_size=Vector2(40,40);b.focus_mode=Control.FOCUS_NONE;b.pressed.connect(cb)
	var n:=UI.box(Color(0,0,0,.42),20,0,0,Color(1,1,1,.32),1);var h:=UI.box(Color(1,1,1,.16),20,0,0,Color.WHITE,1)
	b.add_theme_stylebox_override("normal",n);b.add_theme_stylebox_override("hover",h);b.add_theme_stylebox_override("pressed",h)
	var c:=Control.new();c.set_anchors_preset(Control.PRESET_FULL_RECT);c.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(c)
	c.draw.connect(func(): _ib_draw(c,kind))
	return b

func _ib_draw(c:Control,kind:String):
		var o:=Vector2(20,20);var w:=Color.WHITE;var lw:=1.8
		match kind:
			"map": c.draw_polyline(PackedVector2Array([o+Vector2(-9,-6),o+Vector2(-3,-8),o+Vector2(3,-6),o+Vector2(9,-8),o+Vector2(9,6),o+Vector2(3,8),o+Vector2(-3,6),o+Vector2(-9,8),o+Vector2(-9,-6)]),w,lw);c.draw_line(o+Vector2(-3,-8),o+Vector2(-3,6),w,lw);c.draw_line(o+Vector2(3,-6),o+Vector2(3,8),w,lw)
			"phone": c.draw_rect(Rect2(o+Vector2(-5.5,-9.5),Vector2(11,19)),w,false,lw);c.draw_circle(o+Vector2(0,6),1.2,w)
			"car": c.draw_polyline(PackedVector2Array([o+Vector2(-8,3),o+Vector2(-8,0),o+Vector2(-6,-5),o+Vector2(6,-5),o+Vector2(8,0),o+Vector2(8,3),o+Vector2(-8,3)]),w,lw);c.draw_line(o+Vector2(-8,3),o+Vector2(-8,6),w,lw+1);c.draw_line(o+Vector2(8,3),o+Vector2(8,6),w,lw+1);c.draw_circle(o+Vector2(-4,.5),1,w);c.draw_circle(o+Vector2(4,.5),1,w)
			"char": c.draw_arc(o+Vector2(0,-4),3.6,0,TAU,20,w,lw);c.draw_arc(o+Vector2(0,10),7,PI*1.15,PI*1.85,16,w,lw)
			"pause": c.draw_rect(Rect2(o+Vector2(-5,-6),Vector2(3,12)),w);c.draw_rect(Rect2(o+Vector2(2,-6),Vector2(3,12)),w)

func _draw_stars():
	var n:=missions.stars if missions else 0
	for i in 5:
		var c:=Vector2(stars_c.size.x-10-i*23,11)
		var on:=i<n
		stars_c.draw_colored_polygon(UI.star_pts(c+Vector2(0,1),10),Color(0,0,0,.5))
		stars_c.draw_colored_polygon(UI.star_pts(c,9),Color.WHITE if on else Color(0,0,0,.35))
		if not on: stars_c.draw_polyline(UI.star_pts(c,9)+PackedVector2Array([UI.star_pts(c,9)[0]]),Color(1,1,1,.45),1.0)

func _draw_dash():
	if not player or not player.car: return
	var c:=player.car;var R:=dash.size.x*.5-8;var ctr:=Vector2(dash.size.x/2,dash.size.x/2)
	var v:=absf(c.speed)*3.6;var vmax:=float(c.m.get("max",60.0))*3.6*1.1 if c.m.has("max") else 260.0
	var a0:=PI*.75;var span:=PI*1.5
	dash.draw_arc(ctr,R,a0,a0+span,48,Color(1,1,1,.15),9,true)
	dash.draw_arc(ctr,R,a0,a0+span*clampf(v/maxf(60,vmax),0,1),48,Color("#f2f2f2"),9,true)
	var rpm:float=c.rpm if c.m.type!="plane" else .3+absf(c.speed)/100.0
	dash.draw_arc(ctr,R-11,a0,a0+span,40,Color(1,1,1,.08),4,true)
	dash.draw_arc(ctr,R-11,a0,a0+span*clampf(rpm,0,1),40,Color(.9,.27,.24,.9) if rpm<.88 else Color(1,.12,.1),4,true)
	if c.m.type=="car" or c.m.type=="bike":
		var gt:="R" if c.speed<-.8 else ("N" if absf(c.speed)<.6 else str(c.gear))
		var gf:=UI.font_k;var gs:=int(dash.size.x*.15);var gw:=gf.get_string_size(gt,HORIZONTAL_ALIGNMENT_LEFT,-1,gs).x
		var gy:=-dash.size.x*.27*.4-6.0
		dash.draw_string_outline(gf,ctr+Vector2(-gw/2,gy),gt,HORIZONTAL_ALIGNMENT_LEFT,-1,gs,3,Color(0,0,0,.8))
		dash.draw_string(gf,ctr+Vector2(-gw/2,gy),gt,HORIZONTAL_ALIGNMENT_LEFT,-1,gs,Color("#ffd23f") if c.shift_t<=0 else Color("#ff6a3a"))
	var f:=UI.font_k;var s:=str(int(v));var fs:=int(dash.size.x*.27)
	var w:=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	dash.draw_string_outline(f,ctr+Vector2(-w/2,fs*.32),s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,4,Color(0,0,0,.8))
	dash.draw_string(f,ctr+Vector2(-w/2,fs*.32),s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color.WHITE)
	var u:="km/h";var w2:=UI.font_b.get_string_size(u,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	dash.draw_string(UI.font_b,ctr+Vector2(-w2/2,fs*.32+16),u,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#dddddd"))
	if bool(c.tune.get("nitro",false)):
		var bw:=dash.size.x*.56;var bx:=(dash.size.x-bw)/2;var by:=dash.size.x*.80
		dash.draw_rect(Rect2(bx,by,bw,6),Color(1,1,1,.15));dash.draw_rect(Rect2(bx,by,bw*c.nitro,6),Color("#29b6ff") if not c.boosting else Color("#bff0ff"))
	var nm:=str(c.m.get("name",""))
	if c.m.type=="plane": nm="ارتفاع %d م"%int(c.alt)
	var fs2:=14;var w3:=UI.font_b.get_string_size(nm,HORIZONTAL_ALIGNMENT_LEFT,-1,fs2).x
	dash.draw_string_outline(UI.font_b,Vector2(dash.size.x/2-w3/2,dash.size.x+10),nm,HORIZONTAL_ALIGNMENT_LEFT,-1,fs2,3,Color(0,0,0,.8))
	dash.draw_string(UI.font_b,Vector2(dash.size.x/2-w3/2,dash.size.x+10),nm,HORIZONTAL_ALIGNMENT_LEFT,-1,fs2,Color("#cfc8e8") if c.m.type!="plane" else UI.GREEN)

var keys_t:=9.0
func _keys(list:Array):
	var sig:=str(list)
	if sig==keys_sig: return
	keys_sig=sig;keys_t=9.0
	for ch in keysbar.get_children(): ch.queue_free()
	for it in list:
		var p:=PanelContainer.new();p.add_theme_stylebox_override("panel",UI.box(Color(0,0,0,.45),8,9,3));p.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",5);p.add_child(hb)
		var t:=UI.label(str(it[1]),13,Color.WHITE,2);hb.add_child(t)
		var kp:=PanelContainer.new();kp.add_theme_stylebox_override("panel",UI.box(Color.WHITE,5,6,0));hb.add_child(kp)
		var k:=UI.label(str(it[0]),13,Color("#111"),2);k.text_direction=Control.TEXT_DIRECTION_LTR;kp.add_child(k)
		keysbar.add_child(p)

func msg(a:String,b:String="",t:=2.5):
	l_msg.text=a;l_msub.text=b;msg_t=t

func _hud(dt:float):
	l_money.text="¥"+UI.money(G.money)
	# drift score: live while sliding, then the banked result for a moment
	var dcar:=player.car
	if dcar and dcar.m.type=="car" and dcar.drift_pts>25.0:
		l_drift.visible=true;l_drift.modulate.a=1.0
		l_drift.text="درفت ×%.1f   %d"%[dcar.drift_mult,int(dcar.drift_pts)]
		l_drift.add_theme_color_override("font_color",Color("#ff8a2e").lerp(Color("#ff2e5a"),clampf((dcar.drift_mult-1.0)/5.0,0,1)))
	elif drift_bank_t>0:
		drift_bank_t-=dt;l_drift.visible=true;l_drift.text=drift_bank_txt;l_drift.modulate.a=clampf(drift_bank_t,0,1)
		l_drift.add_theme_color_override("font_color",UI.GREEN)
	else: l_drift.visible=false
	l_clock.text=G.clock_text()+" · "+str(SkyCycle.WX[sky.weather].name)
	stars_c.queue_redraw()
	var d:=City.dist_of(player.position.x,player.position.z);l_dist.text=City.DN.get(d,"");l_dist.add_theme_color_override("font_color",Color.WHITE)
	if interiors.inside!=null: l_dist.text=str(interiors.inside.name)
	var ob:=missions.objective();var mt:=""
	if missions.active(): mt=str(missions.cur.get("t","مهمة"))
	if ob=="" and not missions.active():
		var L:=missions.story_list()
		var C:=missions.ch2_list()
		if G.story<L.size(): mt="القصة · "+str(L[G.story].t);ob="روح عند "+fr_name()+" (النجمة الدهبي على الخريطة)"
		elif G.ch2<C.size(): mt=("الفصل التالت · " if G.ch2>=5 else "الفصل التاني · ")+str(C[G.ch2].t);ob=fr_name()+" مستنياك جنب البيت"
		elif G.ch4<missions.ch4_list().size(): mt="الفصل الرابع · "+str(missions.ch4_list()[G.ch4].t);ob=fr_name()+" مستنياك جنب البيت"
		elif G.ch5<missions.ch5_list().size(): mt="الفصل الخامس · "+str(missions.ch5_list()[G.ch5].t);ob=fr_name()+" مستنياك جنب البيت"
		else: mt="طوكيو بتاعتك";ob="الموبايل: تاكسي، ديليفري، عقارات · دوّر على قطط الحظ الدهبي"
	if extras.busy() and not missions.active():
		var go:=extras.gig_objective();mt=str(go[0]);ob=str(go[1])
	if races.active() and not missions.active():
		var ro:=races.objective();mt=str(ro[0]);ob=str(ro[1])
	var oo:Array=online.objective() if online.active else []
	if online.active: mt=str(oo[0]);ob=str(oo[1])
	l_mt.text=mt;l_md.text=ob
	if touch:   # phone: stack objective -> drift score -> centre message so they never overlap
		var y0:=104.0+maxf(mis.get_combined_minimum_size().y,40.0)+4.0
		l_drift.offset_top=y0;l_drift.offset_bottom=y0+34
		var y1:=y0+(36.0 if l_drift.visible else 0.0)
		l_msg.offset_top=y1;l_msg.offset_bottom=y1+38;l_msub.offset_top=y1+36;l_msub.offset_bottom=y1+58
	l_timer.text=("%d:%02d"%[int(missions.timer)/60,int(missions.timer)%60]) if missions.active() and missions.timer>0 else ""
	if extras.busy() and int(extras.gig.stage)==1 and not missions.active(): l_timer.text="%d:%02d"%[int(extras.gig.t)/60,int(extras.gig.t)%60]
	if races.active() and not missions.active():
		var rt2:=int(races.objective()[2]);l_timer.text="%d:%02d"%[rt2/60,rt2%60]
	if online.active:
		var ot:int=int(oo[2]) if oo.size()>2 else -1
		l_timer.text=("%d:%02d"%[ot/60,ot%60]) if ot>=0 else ""
	l_timer.add_theme_color_override("font_color",Color("#ff4a4a") if (missions.active() and missions.timer<10) else UI.GOLD)
	if msg_t>0:
		msg_t-=dt;l_msg.modulate.a=clampf(msg_t*2,0,1);l_msub.modulate.a=l_msg.modulate.a
	else: l_msg.modulate.a=0;l_msub.modulate.a=0
	# action hint
	var txt:=_act_text()
	hint_box.visible=txt!="" and not touch
	if txt!="": l_hint.text=txt;l_hint_k.text="F" if near_action=="car" else "E"
	if txt!="" and player.car and near_action!="garage": hint_box.visible=false
	dash.visible=player.car!=null
	if dash.visible: dash.queue_redraw()
	minimap.visible=interiors.inside==null
	minimap.queue_redraw()
	if bigmap: bm_c.queue_redraw()
	if not touch:
		if player.car and player.car.m.type=="plane": _keys([["W/S","سرعة"],["A/D","لف"],["Shift/Space","طلّع/نزّل"],["F","انزل"],["M","الخريطة"],["Esc","إيقاف"]])
		elif player.car:
			var KC:=[["W/S","بنزين/فرامل"],["A/D","دركسيون"],["Space","درفت"],["H","كلاكس"],["V","كاميرا"],["L","أنوار"],["R","راديو"],["F","انزل"],["M","الخريطة"],["P","موبايل"],["Esc","إيقاف"]]
			if bool(player.car.tune.get("nitro",false)): KC.insert(3,["Shift","نيترو"])
			_keys(KC)
		else:
			var L2:=[["WASD","مشي"],["Shift","جري"],["Space","نط"],["E","تفاعل"],["F","اركب"],["M","الخريطة"],["P","موبايل"],["K","كاميرا"],["Esc","إيقاف"]]
			if weapons.cur_w()!="" or not G.wp.own.is_empty(): L2.insert(3,["كليك","ضرب"]);L2.insert(4,["Q","سلاح"])
			_keys(L2)
	keys_t-=dt;keysbar.modulate.a=clampf(keys_t,.28,1.0)
	if touch_ui: touch_ui.tick(dt)

func _act_text()->String:
	if near_action=="" or in_dialog: return ""
	var pr:={"garage":"ورشة نيون (تيونينج)","ch5":"الفصل الخامس: اتكلم مع "+fr_name(),"ch4":"الفصل الرابع: اتكلم مع "+fr_name(),"talk":"اتكلم مع "+fr_name(),"ch2":("الفصل التالت (الفرح): " if G.ch2>=5 else "الفصل التاني: ")+"اتكلم مع "+fr_name(),"dealer":"معرض العربيات","car":"اركب العربية"}
	if near_action=="door": var dd=interiors.door_near(player.position);return str(dd.txt) if dd!=null else ""
	if near_action=="spot": var sp=interiors.spot_near(player.position);return str(sp.txt) if sp!=null else ""
	if near_action.begins_with("food:"): return "كُل (¥800)"
	if near_action.begins_with("prop:"): return "عقار: "+str(extras._pdef(near_action.substr(5)).get("n",""))
	return str(pr.get(near_action,""))

# ---------------------------------------------------------------- touch controls (TouchUI: shaped buttons, wheel / arrows / stick)
func _touch_act():
	if near_action=="car": _act_car()
	else: _action()

func _touch(e:InputEvent):
	if e is InputEventScreenTouch and e.pressed and in_dialog: _dlg_next();return
	if touch_ui: touch_ui.handle(e)

# ---------------------------------------------------------------- dialog: cinematic cut-scene like the web version
func dialog(lines:Array,cb):
	dlg_lines=lines;dlg_i=0;dlg_cb=cb;in_dialog=true;dlg_t=0.0;cut_key=""
	cut_on=false
	if player.car==null and friend and is_instance_valid(friend) and friend.position.distance_to(player.position)<14:
		var A:=friend.position;var dir:=Vector3(player.position.x-A.x,0,player.position.z-A.z)
		if dir.length()<.3: dir=Vector3(sin(friend.rotation.y),0,cos(friend.rotation.y))
		dir=dir.normalized();var B:=A+dir*1.5
		var solid:bool=interiors.solid(B.x,B.z,.3) if interiors.inside!=null else city.solid(B.x,B.z,.3)
		if not solid:
			player.position=Vector3(B.x,player.position.y,B.z)
			player.yaw=atan2(A.x-B.x,A.z-B.z);player.model.rotation.y=player.yaw
			friend.rotation.y=atan2(B.x-A.x,B.z-A.z)
			cut_on=true;player.cam_lock=true
			for tg in friend.find_children("*","Label3D",true,false): (tg as Label3D).visible=false
	hud.visible=false
	sub_l.visible=true;skip_b.visible=true
	var vh:=get_viewport().get_visible_rect().size.y
	var tw:=create_tween().set_parallel(true);tw.tween_property(cine_top,"size:y",vh*.12,.5);tw.tween_property(cine_bot,"size:y",vh*.12,.5)
	cine_bot.position.y=vh-cine_bot.size.y
	if not touch: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if cut_on: fade(func(): pass)
	_dlg_show()

func _dlg_show():
	var l:String=dlg_lines[dlg_i];var me:=l.begins_with("p:")
	var nm:String=str(Chars.PCH[G.char_id].name) if me else fr_name()
	var fid:String=G.char_id if me else ("lojeh" if G.char_id!="lojeh" else "zigoon")
	var col:String=str(Chars.PCH.get(fid,{"col":"#f0c419"}).col)
	sub_l.text="[center][b][color=%s]%s:[/color][/b] %s[/center]"%[col,nm,fmt(l.substr(2) if me else l)]
	dlg_t=0.0
	talker=player.model if me else friend
	_vo_say(fid,fmt(l.substr(2) if me else l))

func _dlg_next():
	if not in_dialog: return
	dlg_i+=1
	if dlg_i>=dlg_lines.size():
		in_dialog=false;sub_l.visible=false;skip_b.visible=false;sub_l.text=""
		vo.stop();vo_key="";_jaw_all(0.0,null)
		var tw:=create_tween().set_parallel(true);tw.tween_property(cine_top,"size:y",0.0,.4);tw.tween_property(cine_bot,"size:y",0.0,.4)
		if cut_on:
			fade(func(): pass)
			player.cam_lock=false;player.cam_yaw=player.yaw+PI;player.cam_pitch=-.18;cut_on=false
			for tg in friend.find_children("*","Label3D",true,false): (tg as Label3D).visible=true
		hud.visible=started
		if dlg_cb is Callable: (dlg_cb as Callable).call()
		if not touch and not paused and panel_box==null: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		return
	_dlg_show()

func _dialog_update(dt:float):
	if not in_dialog: return
	cine_bot.position.y=get_viewport().get_visible_rect().size.y-cine_bot.size.y
	dlg_t+=dt
	var L:String=dlg_lines[dlg_i]
	_jaw_all(_vo_level(),talker)
	var dur:=(vo_len+.75) if vo_key!="" else maxf(3.4,L.length()*.07)+.5
	if dlg_t>dur: _dlg_next();return
	if not cut_on or not friend: return
	var A:=friend.position;var B:=player.position
	var spkA:=not L.begins_with("p:")
	var S1:=A if spkA else B;var L1:=B if spkA else A
	var m:=(A+B)*.5;var u:=Vector3(S1.x-L1.x,0,S1.z-L1.z);u=u.normalized() if u.length()>.01 else Vector3.FORWARD
	var pv:=Vector3(-u.z,0,u.x);var hy:=1.56+A.y
	var key:="est" if dlg_i==0 else ("two" if dlg_i%4==3 else ("otsA" if spkA else "otsB"))
	var snap:=false
	if key!=cut_key: cut_key=key;cut_kt=0.0;snap=true
	cut_kt+=dt;var k:=minf(1.0,cut_kt/8.0);var ez:=k*k*(3-2*k)
	var pos:Vector3;var look:Vector3;var fov:=40.0
	if key=="est":
		var a0:=atan2(pv.x,pv.z)+(-.5+ez*.6)
		pos=Vector3(m.x+sin(a0)*(4.1-ez*.9),hy+.4-ez*.25,m.z+cos(a0)*(4.1-ez*.9));look=Vector3(m.x,hy-.15,m.z);fov=40
	elif key=="two":
		pos=Vector3(m.x+pv.x*(3.4-ez*.4),hy+.1,m.z+pv.z*(3.4-ez*.4));look=Vector3(m.x,hy-.1,m.z);fov=38
	else:
		pos=Vector3(L1.x-u.x*(1.25-ez*.15)+pv.x*.55,hy+.08,L1.z-u.z*(1.25-ez*.15)+pv.z*.55);look=Vector3(S1.x-pv.x*.08,hy-.02,S1.z-pv.z*.08);fov=34-ez*2
	if interiors.inside!=null: pos.y=minf(pos.y,2.7)
	cam.global_position=pos if snap else cam.global_position.lerp(pos,minf(1,dt*6))
	cam.look_at(look,Vector3.UP);cam.fov=fov

# ---------------------------------------------------------------- menus (web "v8": side menu on the right, dark cards)
func _show_menu():
	started=false;hud.visible=false
	if menu: menu.queue_free()
	menu=Control.new();menu.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.add_child(menu)
	var g:=Gradient.new();g.offsets=PackedFloat32Array([0,.3,.64,1]);g.colors=PackedColorArray([Color(.03,.03,.04,0),Color(.03,.03,.04,0),Color(.03,.03,.04,.7),Color(.03,.03,.04,.94)])
	var gt:=GradientTexture2D.new();gt.gradient=g;gt.width=256;gt.height=4
	var bg:=TextureRect.new();bg.texture=gt;bg.set_anchors_preset(Control.PRESET_FULL_RECT);bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;bg.stretch_mode=TextureRect.STRETCH_SCALE;menu.add_child(bg)
	var vs:=get_viewport().get_visible_rect().size
	var side:=VBoxContainer.new();side.set_anchors_preset(Control.PRESET_RIGHT_WIDE);side.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	var w:=minf(420.0,vs.x-32);side.offset_left=-w-maxf(24,vs.x*.05);side.offset_right=-maxf(24,vs.x*.05);side.offset_top=24;side.offset_bottom=-24
	side.alignment=BoxContainer.ALIGNMENT_CENTER;side.add_theme_constant_override("separation",2);menu.add_child(side)
	var small:=vs.y<520
	var t:=UI.label("طوكيو نيون",38 if small else 80,Color.WHITE,2);t.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;t.add_theme_color_override("font_shadow_color",Color(0,0,0,.6));t.add_theme_constant_override("shadow_offset_y",4);side.add_child(t)
	var t2:=UI.label("TOKYO · NEON CITY",13,UI.GOLD,2);t2.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;t2.text_direction=Control.TEXT_DIRECTION_LTR;side.add_child(t2)
	var sp:=Control.new();sp.custom_minimum_size=Vector2(0,10 if small else 18);side.add_child(sp)
	var fresh:=G.story==0 and G.ch2==0 and G.money==5000
	side.add_child(UI.mb("لعبة جديدة" if fresh else "كمّل","ابدأ القصة" if fresh else ("القصة %d من %d"%[mini(G.story+1,missions.story_list().size()),missions.story_list().size()] if G.story<missions.story_list().size() else ("الفصل %s"%("التاني" if G.ch2<5 else "التالت") if G.ch2<missions.ch2_list().size() else "الفصل الرابع")),_play,true))
	if not fresh: side.add_child(UI.mb("لعبة جديدة","امسح التقدّم",_new_game))
	var n:=0
	for id in Chars.PCH: if G.story>=int(Chars.PCH[id].unlock): n+=1
	side.add_child(UI.mb("الشخصيات","%d من %d"%[n,Chars.PCH.size()],_open_chars))
	side.add_child(UI.mb("أونلاين","اعمل سيرفر أو ادخل سيرفر",func(): online.ui.open_menu()))
	side.add_child(UI.mb("الإعدادات","الجودة، الصوت، الطقس",_open_settings))
	side.add_child(UI.mb("طريقة اللعب","الأزرار",_open_help))
	if not OS.has_feature("web") and not OS.has_feature("mobile"): side.add_child(UI.mb("خروج","بيحفظ",func(): G.save_game();get_tree().quit()))

func _new_game():
	var box:=_panel("لعبة جديدة؟","كل التقدّم والفلوس والعربيات هتتمسح.")
	box.add_child(UI.row("أيوه، ابدأ من الأول","","","امسح",func():
		var keep:Dictionary=G.settings.duplicate()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(G.SAVE))
		G.money=5000;G.story=0;G.ch2=0;G.wm=0;G.owned=["kiri"];G.jobs_done=0;G.wp={"own":{},"sl":["",""],"cur":0};G.arm=0;G.med=0;G.kills=0;G.hp=100;G.minute=19*60;G.day=0;G.char_id="zigoon";G.settings=keep;G.reset_v3();extras._prop_labels()
		for ct in extras.cats: (ct.n as Node3D).visible=true
		player.set_model(Chars.PCH[G.char_id].model);_make_friend();_spawn_my_car();G.save_game()
		_close_panel();_show_menu(),true))

func _play():
	if menu: menu.queue_free();menu=null
	started=true;hud.visible=true
	if not touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var h:Vector2=city.places.home
	player.position=Vector3(h.x,city.ground_y(h.x,h.y),h.y);player.cam_yaw=0;player.yaw=PI
	cam.global_position=player.position+Vector3(0,3,5)
	if G.story==0: msg("أهلاً في طوكيو!","روح للنجمة الدهبي واتكلم مع "+fr_name(),4)
	extras.daily()
	if G.ver<6:
		G.ver=6;G.save_game()
		if G.story>0 or G.ch2>0: get_tree().create_timer(1.2).timeout.connect(func(): if started and panel_box==null and not in_dialog: extras.open_news())

# phones: notch insets, objective text between the minimap and the button cluster, speedometer left of the drift / nitro column
func _calc_safe():
	safe_l=0.0;safe_r=0.0
	if not touch: return
	var env:=OS.get_environment("TN_SAFE")
	if env!="":
		var pp:=env.split(",");safe_l=float(pp[0]);safe_r=float(pp[1] if pp.size()>1 else pp[0]);return
	var sa:Rect2i=DisplayServer.get_display_safe_area();var ws:=DisplayServer.window_get_size()
	if ws.x<=0 or sa.size.x<=0: return
	var k:=get_viewport().get_visible_rect().size.x/float(ws.x)
	safe_l=clampf(float(sa.position.x)*k,0.0,80.0);safe_r=clampf(float(ws.x-(sa.position.x+sa.size.x))*k,0.0,80.0)

func _touch_layout():
	if not touch or mis==null: return
	_calc_safe()
	var vs:=get_viewport().get_visible_rect().size;var sz:float=touch_ui.sz if touch_ui else 1.0
	var cx:=vs.x*.5;var ms:=clampf(vs.x*.16,118.0,172.0)
	var lim:=vs.x-safe_r-290.0*sz
	var l:=maxf(cx-230.0,16.0+safe_l+ms+10.0);var r:=minf(cx+230.0,lim)
	if r-l<200.0: r=l+200.0
	_off(mis,l-cx,104,r-cx,168)
	var dcx:=clampf(cx,262.0*sz,maxf(262.0*sz,lim-52.0))
	_off(dash,dcx-cx-56,-150,dcx-cx+56,-8)
	_off(l_money,-336-safe_r,4,-16-safe_r,48);_off(stars_c,-136-safe_r,46,-16-safe_r,68);_off(l_clock,-336-safe_r,68,-16-safe_r,88)
	if weapons: weapons.place_hud(vs)

func _toggle_pause():
	if not started: return
	if extras.photo: extras.photo_mode(false);return
	if bigmap: _toggle_map();return
	if panel_box: _close_panel();return
	if in_dialog: return
	if online.active and not paused: online.ui.open_hub();return
	paused=not paused
	if paused:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		pause_menu=Control.new();pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.add_child(pause_menu)
		var dim:=ColorRect.new();dim.color=Color(0,0,0,.6);dim.set_anchors_preset(Control.PRESET_FULL_RECT);pause_menu.add_child(dim)
		var pvs:=get_viewport().get_visible_rect().size;var pshort:=pvs.y<520.0
		var card:=PanelContainer.new();card.set_anchors_preset(Control.PRESET_CENTER);card.grow_horizontal=Control.GROW_DIRECTION_BOTH;card.grow_vertical=Control.GROW_DIRECTION_BOTH;card.custom_minimum_size=Vector2(minf(700.0,pvs.x-40) if pshort else 380.0,0);pause_menu.add_child(card)
		var vb:=VBoxContainer.new();vb.add_theme_constant_override("separation",4);card.add_child(vb)
		var h:=UI.label("إيقاف مؤقت",26 if not pshort else 22,Color.WHITE,2);h.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;vb.add_child(h)
		var bx:Container=vb
		if pshort:
			var gc:=GridContainer.new();gc.columns=2;gc.add_theme_constant_override("h_separation",8);gc.add_theme_constant_override("v_separation",4);gc.size_flags_horizontal=Control.SIZE_EXPAND_FILL;vb.add_child(gc);bx=gc
		var nk:=func(t:String)->String: return "" if touch else t
		var pb:=func(b:Button): b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bx.add_child(b)
		pb.call(UI.mb("كمّل",nk.call("Esc"),_toggle_pause,true))
		pb.call(UI.mb("الخريطة",nk.call("M"),func(): _toggle_pause();_toggle_map()))
		pb.call(UI.mb("الموبايل",nk.call("P"),func(): _toggle_pause();extras.open_phone()))
		pb.call(UI.mb("وضع التصوير",nk.call("K"),func(): _toggle_pause();extras.photo_mode(true)))
		pb.call(UI.mb("الشخصيات","",_open_chars))
		pb.call(UI.mb("الإعدادات","",_open_settings))
		pb.call(UI.mb("طريقة اللعب","",_open_help))
		pb.call(UI.mb("القائمة الرئيسية","بيحفظ",func(): G.save_game();_toggle_pause();_show_menu()))
	else:
		if pause_menu: pause_menu.queue_free();pause_menu=null
		if not touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

# modal card (web ".modal .card"): title, grey subtitle, scrolling body, "تمام" button
func _panel(title:String,sub:="")->VBoxContainer:
	if panel_box: panel_box.queue_free()
	var vs:=get_viewport().get_visible_rect().size
	panel_box=Control.new();panel_box.set_anchors_preset(Control.PRESET_FULL_RECT);root_ui.add_child(panel_box)
	var dim:=ColorRect.new();dim.color=Color(0,0,0,.6);dim.set_anchors_preset(Control.PRESET_FULL_RECT);panel_box.add_child(dim)
	var card:=PanelContainer.new();var w:=minf(760.0,vs.x-32);var hh:=vs.y-32
	card.position=Vector2((vs.x-w)/2,16);card.size=Vector2(w,hh);panel_box.add_child(card)
	var vb:=VBoxContainer.new();vb.add_theme_constant_override("separation",6);card.add_child(vb)
	var short:=vs.y<520.0
	var x:=UI.button("تمام",_close_panel,16);x.custom_minimum_size=Vector2(140,42);x.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var xs:=UI.box(Color("#2a2b30"),4,30,8);x.add_theme_stylebox_override("normal",xs);x.add_theme_stylebox_override("hover",UI.box(Color("#3a3b40"),4,30,8));x.add_theme_stylebox_override("pressed",xs)
	if short:
		# phones in landscape: title row with the close button on it, so the list gets the height
		var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",12);vb.add_child(hb)
		x.custom_minimum_size=Vector2(96,34);hb.add_child(x)
		var sp:=Control.new();sp.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hb.add_child(sp)
		if sub!="":
			var s0:=UI.label(sub,12,UI.SUB,1);s0.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;hb.add_child(s0)
		var t0:=UI.label(title,20,Color.WHITE,2);t0.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;hb.add_child(t0)
	else:
		var t:=UI.label(title,26,Color.WHITE,2);t.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;vb.add_child(t)
		if sub!="":
			var s:=UI.label(sub,14,UI.SUB,1);s.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;s.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;vb.add_child(s)
	var sc:=ScrollContainer.new();sc.size_flags_vertical=Control.SIZE_EXPAND_FILL;sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;vb.add_child(sc)
	var inner:=VBoxContainer.new();inner.size_flags_horizontal=Control.SIZE_EXPAND_FILL;inner.add_theme_constant_override("separation",8);sc.add_child(inner)
	if not short: vb.add_child(x)
	return inner

func _close_panel():
	if panel_box: panel_box.queue_free();panel_box=null

func _h3(box:Control,t:String):
	var l:=UI.label(t,13,UI.GOLD,2);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;box.add_child(l)

# portrait of a character model, rendered once (web character cards have pictures)
func _portrait(id:String)->Texture2D:
	if portraits.has(id): return portraits[id]
	var vp:=SubViewport.new();vp.size=Vector2i(200,250);vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ONCE;vp.msaa_3d=Viewport.MSAA_4X;add_child(vp)
	var m:=Chars.make(str(Chars.PCH[id].model));vp.add_child(m)
	var ap:=Chars.animate(m)
	if ap and ap.has_animation("idle"): ap.play("idle");ap.seek(.4,true)
	var h:=float(Chars.HEIGHT.get(str(Chars.PCH[id].model),1.75))
	var c:=Camera3D.new();c.fov=30;c.position=Vector3(0,h*.78,2.1);vp.add_child(c);c.look_at(Vector3(0,h*.72,0));c.current=true
	var l:=DirectionalLight3D.new();l.rotation_degrees=Vector3(-25,30,0);l.light_energy=1.6;vp.add_child(l)
	var l2:=OmniLight3D.new();l2.position=Vector3(-1.2,h,1);l2.light_color=Color(str(Chars.PCH[id].col));l2.light_energy=1.5;vp.add_child(l2)
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#1b1c22");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.7,.72,.8);env.ambient_light_energy=.8
	var we:=WorldEnvironment.new();we.environment=env;vp.add_child(we)
	portraits[id]=vp.get_texture();return portraits[id]

func _open_chars():
	var box:=_panel("الشخصيات","اختار مين تلعب بيه. الشخصيات المقفولة بتتفتح لما تخلّص مهمات القصة.")
	var grid:=GridContainer.new();var vs:=get_viewport().get_visible_rect().size
	grid.columns=clampi(int((minf(760.0,vs.x-32)-44)/170.0),2,4);grid.add_theme_constant_override("h_separation",12);grid.add_theme_constant_override("v_separation",12);box.add_child(grid)
	for id in Chars.PCH:
		var c:Dictionary=Chars.PCH[id];var ok:bool=G.story>=int(c.unlock);var sel:bool=id==G.char_id
		var b:=Button.new();b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size=Vector2(160,300);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var s:=UI.box(Color("#1b1c20"),6,0,0,UI.GOLD if sel else Color(1,1,1,.08),2)
		b.add_theme_stylebox_override("normal",s);b.add_theme_stylebox_override("hover",UI.box(Color("#22232a"),6,0,0,UI.GOLD if ok else Color(1,1,1,.08),2));b.add_theme_stylebox_override("pressed",s);b.add_theme_stylebox_override("disabled",s)
		b.disabled=not ok;b.pressed.connect(func(): _pick_char(id));grid.add_child(b)
		var v:=VBoxContainer.new();v.set_anchors_preset(Control.PRESET_FULL_RECT);v.offset_left=2;v.offset_right=-2;v.offset_top=2;v.add_theme_constant_override("separation",2);v.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(v)
		var img:=TextureRect.new();img.texture=_portrait(id);img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;img.custom_minimum_size=Vector2(0,170);img.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if not ok: img.modulate=Color(.3,.3,.33)
		v.add_child(img)
		var nm:=UI.label(str(c.name),19,Color.WHITE,2);v.add_child(nm)
		var pk:=UI.label(str(c.perk),12,Color("#cfc8e8"),1);pk.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;pk.custom_minimum_size=Vector2(140,0);v.add_child(pk)
		if not ok:
			var lk:=UI.label("🔒 بتتفتح بعد مهمة %d"%int(c.unlock),12,Color.WHITE,2);lk.text="بتتفتح بعد مهمة %d"%int(c.unlock);var lp:=PanelContainer.new();lp.add_theme_stylebox_override("panel",UI.box(Color(.04,.02,.09,.85),8,8,4));lp.mouse_filter=Control.MOUSE_FILTER_IGNORE;lp.add_child(lk);lp.position=Vector2(10,10);b.add_child(lp)

func _pick_char(id:String):
	G.char_id=id;G.save_game();player.set_model(Chars.PCH[id].model);_make_friend()
	_close_panel()
	if menu: _show_menu()
	msg("دلوقتي بتلعب بـ"+str(Chars.PCH[id].name),"",2)

func _srow(box:Control,title:String,ctl:Control):
	var p:=HBoxContainer.new();p.add_theme_constant_override("separation",14);box.add_child(p)
	ctl.size_flags_horizontal=Control.SIZE_EXPAND_FILL;p.add_child(ctl)
	var l:=UI.label(title,15,Color.WHITE,2);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;l.custom_minimum_size=Vector2(110,0);p.add_child(l)
	var line:=ColorRect.new();line.color=Color(1,1,1,.08);line.custom_minimum_size=Vector2(0,1);box.add_child(line)

func _open_settings():
	var box:=_panel("الإعدادات","التغييرات بتتحفظ على جهازك.")
	_srow(box,"الجودة",UI.seg([["high","عالية"],["mid","متوسطة"],["low","خفيفة"]],str(G.settings.get("quality",quality)),func(q): G.settings.quality=q;G.settings.set=1;G.save_game();_open_settings();msg("الجودة هتتغير لما تفتح اللعبة تاني","",2.5)))
	_srow(box,"الطقس",UI.seg([["clear",SkyCycle.WX.clear.name],["cloudy",SkyCycle.WX.cloudy.name],["rain",SkyCycle.WX.rain.name],["storm",SkyCycle.WX.storm.name]],str(sky.weather),func(w): sky.set_weather(w);_open_settings()))
	var vol:=HSlider.new();vol.min_value=0;vol.max_value=100;vol.value=float(G.settings.get("vol",100));vol.custom_minimum_size=Vector2(180,24)
	vol.value_changed.connect(func(v): G.settings.vol=v;_apply_vol();G.save_game())
	_srow(box,"الصوت",vol)
	var rv:=HSlider.new();rv.min_value=0;rv.max_value=100;rv.value=float(G.settings.get("radio",70));rv.custom_minimum_size=Vector2(180,24)
	rv.value_changed.connect(func(v): G.settings.radio=v;G.save_game();extras._radio_apply())
	_srow(box,"الراديو",rv)
	var vv:=HSlider.new();vv.min_value=0;vv.max_value=100;vv.value=float(G.settings.get("vo",100));vv.custom_minimum_size=Vector2(180,24)
	vv.value_changed.connect(func(v): G.settings.vo=v;G.save_game();if vo: vo.volume_db=linear_to_db(maxf(.0001,v/100.0)))
	_srow(box,"صوت الكلام",vv)
	var sens:=HSlider.new();sens.min_value=40;sens.max_value=200;sens.value=float(G.settings.get("sens",100));sens.custom_minimum_size=Vector2(180,24)
	sens.value_changed.connect(func(v): G.settings.sens=v;G.save_game())
	_srow(box,"حساسية الكاميرا",sens)
	if touch:
		_h3(box,"أزرار اللمس")
		_srow(box,"التحكم في العربية",UI.seg([["wheel","عجلة"],["arrows","أسهم"],["stick","عصا"]],str(G.settings.get("tsteer","wheel")),func(v): G.settings.tsteer=v;G.settings.set=1;G.save_game();if touch_ui: touch_ui.reload_settings();_open_settings()))
		var ts:=HSlider.new();ts.min_value=70;ts.max_value=140;ts.step=5;ts.value=float(G.settings.get("tsize",100));ts.custom_minimum_size=Vector2(180,24)
		ts.drag_ended.connect(func(_c): G.settings.tsize=ts.value;G.save_game();if touch_ui: touch_ui.reload_settings())
		_srow(box,"حجم الأزرار",ts)
		var to:=HSlider.new();to.min_value=30;to.max_value=100;to.step=5;to.value=float(G.settings.get("topa",75));to.custom_minimum_size=Vector2(180,24)
		to.value_changed.connect(func(v): G.settings.topa=v;if touch_ui: touch_ui.modulate.a=v/100.0)
		to.drag_ended.connect(func(_c): G.save_game())
		_srow(box,"شفافية الأزرار",to)
		_srow(box,"اهتزاز",UI.seg([["1","شغال"],["0","مقفول"]],"1" if bool(G.settings.get("haptic",true)) else "0",func(v): G.settings.haptic=(v=="1");G.save_game();_open_settings()))

func _apply_vol():
	var v:=float(G.settings.get("vol",100))/100.0
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,v)))

func _open_help():
	var box:=_panel("طريقة اللعب","")
	if touch:
		_h3(box,"على الموبايل")
		for it in [["مشي","اسحب بصباعك على الشمال (عصا بتظهر تحت صباعك) · اسحب لحد الآخر عشان تجري"],["الكاميرا","اسحب على اليمين في أي مكان فاضي"],["نط ◆ / جري","الأزرار اليمين تحت"],["ضرب ⬢ / تنشين / تعبئة","بيظهروا لما يبقى معاك سلاح · زرار التبديل بيظهر لو عندك أكتر من سلاح"],["تفاعل (الأبيض)","بيظهر لما تقرب من حد أو باب أو عربية"],["السواقة","عجلة القيادة بالشمال · البنزين والفرامل بالأرجل اليمين · درفت ⬢ · نيترو ◆"],["كلاكس / أنوار / كاميرا / خلفي / راديو / انزل","الأزرار الصغيرة فوق الدواسات"],["شكل التحكم","من الإعدادات: عجلة · أسهم · عصا"],["الموبايل","الأزرار اللي فوق في النص: خريطة، موبايل، عربيتي، شخصيات، إيقاف"]]:
			box.add_child(UI.row(str(it[0]),str(it[1]),"","",Callable()))
	_h3(box,"الكيبورد")
	var g:=GridContainer.new();g.columns=2;g.add_theme_constant_override("h_separation",18);g.add_theme_constant_override("v_separation",8);box.add_child(g)
	for it in [["WASD","مشي / سواقة"],["Shift","جري"],["Space","نط · درفت"],["E","تفاعل / اتكلم / ادخل"],["F","اركب / انزل"],["H","كلاكس"],["كليك شمال","ضرب"],["كليك يمين","نشان"],["Q","غيّر السلاح"],["R","عمّر"],["1","عربيتك"],["J","شغلانة"],["M","الخريطة"],["P","الموبايل"],["K","وضع التصوير"],["Shift / N","نيترو (في العربية)"],["R","راديو (في العربية)"],["V","كاميرا العربية (قريبة · بعيدة · كبوت)"],["B","بص ورا (اضغط)"],["L","أنوار العربية"],["Esc","إيقاف"]]:
		var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",8);hb.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hb.alignment=BoxContainer.ALIGNMENT_END
		var l:=UI.label(str(it[1]),14,Color.WHITE,1);hb.add_child(l)
		var kp:=PanelContainer.new();kp.add_theme_stylebox_override("panel",UI.box(Color("#e8e8e8"),3,7,0));hb.add_child(kp)
		var k:=UI.label(str(it[0]),14,Color("#111"),2);k.text_direction=Control.TEXT_DIRECTION_LTR;kp.add_child(k)
		g.add_child(hb)

func _open_dealer():
	paused=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var box:=_panel("معرض عربيات تاناكا","رصيدك: ¥"+UI.money(G.money))
	panel_box.tree_exited.connect(func(): paused=false;if started and not touch and not in_dialog: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED)
	var disc:=.85 if G.char_id=="tanaka" else 1.0
	for k in Vehicle.CFG:
		var c:Dictionary=Vehicle.CFG[k]
		if int(c.price)<=0 or k=="plane": continue
		var price:=int(int(c.price)*disc);var own:=G.owned.has(k);var cur:bool=str(G.settings.get("car",""))==k
		box.add_child(UI.row(str(c.name),str(c.d),"" if own else "¥"+UI.money(price),("مختارة" if cur else "اختار") if own else "اشتري",func():
			if own: G.settings.car=k;G.save_game();msg("اخترت "+str(c.name),"زرار العربية فوق عشان تجيلك",2);_open_dealer();return
			if G.money<price: msg("الفلوس مش مكفية","",1.5);return
			G.add_money(-price);G.owned.append(k);G.settings.car=k;G.save_game();msg("مبروك! "+str(c.name),"زرار العربية فوق عشان تجيلك",2.5);_open_dealer(),(not cur) if own else G.money>=price,null,not own))

# ---------------------------------------------------------------- shop panels
func _open_panel(title:String)->VBoxContainer:
	paused=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var box:=_panel(title,"رصيدك: ¥"+UI.money(G.money))
	panel_box.tree_exited.connect(func(): paused=false;if started and not touch and not in_dialog: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED)
	return box

func open_shop(title:String,items:Array):
	var box:=_open_panel(title)
	var disc:=.8 if G.char_id=="hassan" else 1.0
	for it in items:
		var price:=int(int(it[1])*disc)
		var note:=""
		match str(it[2]):
			"hp": note="+%d صحة"%int(it[3])
			"stam": note="طاقة كاملة"
			"med": note="بتتستخدم لوحدها لما صحتك تقل"
			"gift": note="هدية لـ"+fr_name()
		box.add_child(UI.row(str(it[0]),note,"¥"+UI.money(price),"اشتري",func():
			if G.money<price: msg("الفلوس مش مكفية","",1.5);return
			G.add_money(-price)
			match str(it[2]):
				"hp": G.hp=minf(100,G.hp+float(it[3]));msg("بالهنا والشفا!","+%d صحة"%int(it[3]),1.8)
				"stam": player.stamina=1.0;msg("طاقة كاملة!","",1.6)
				"med": G.med=int(G.med)+1;msg("اشتريت شنطة إسعافات","بتستخدم لوحدها لما صحتك تقل · معاك %d"%int(G.med),2)
				"gift": msg("اشتريت "+str(it[3]),fr_name()+" هتفرح أوي بيها ♥",2.2)
			G.save_game();open_shop(title,items),G.money>=price))

func open_gunshop():
	var box:=_open_panel("محل السلاح")
	var w:Dictionary=G.wp
	_h3(box,"السلاح")
	for k in Weapons.WDEF:
		var W:Dictionary=Weapons.WDEF[k];var own:bool=w.own.has(k)
		var note:=("ضرب قريب" if W.get("melee",false) else ("إيدين الاتنين" if bool(W.two) else "إيد واحدة · ينفع من العربية"))
		if own and not W.get("melee",false): note+=" · معاك %d/%d"%[int(w.own[k].mg),int(w.own[k].am)]
		box.add_child(UI.row(str(W.n),note,"" if own else "¥"+UI.money(int(W.pr)),"عندك" if own else "اشتري",func():
			if own: return
			if G.money<int(W.pr): msg("الفلوس مش مكفية","",1.5);return
			G.add_money(-int(W.pr));weapons.give(k);w.cur=(2 if bool(W.two) else 1);G.save_game();msg("اشتريت "+str(W.n),"Q أو زرار «سلاح» تغيّر السلاح",2);open_gunshop(),(not own) and G.money>=int(W.pr),weapons._icon(k)))
		if own and int(W.box)>0:
			box.add_child(UI.row("ذخيرة "+str(W.n),"+%d طلقة"%int(W.box),"¥"+UI.money(int(W.boxPr)),"اشتري",func():
				if G.money<int(W.boxPr): msg("الفلوس مش مكفية","",1.5);return
				G.add_money(-int(W.boxPr));w.own[k].am=int(w.own[k].am)+int(W.box);G.save_game();open_gunshop(),G.money>=int(W.boxPr)))
	_h3(box,"حماية")
	box.add_child(UI.row("واقي رصاص","درع 100%","¥2,000","اشتري",func():
		if G.money<2000: msg("الفلوس مش مكفية","",1.5);return
		G.add_money(-2000);G.arm=100.0;G.save_game();open_gunshop(),G.money>=2000))
	box.add_child(UI.row("شنطة إسعافات","معاك %d · بتتستخدم لوحدها"%int(G.med),"¥800","اشتري",func():
		if G.money<800: msg("الفلوس مش مكفية","",1.5);return
		G.add_money(-800);G.med=int(G.med)+1;G.save_game();open_gunshop(),G.money>=800))

func open_wm():
	var box:=_open_panel("مهمات صاحب المحل")
	var L:=missions.wm_list()
	for i in L.size():
		var d:Dictionary=L[i];var ok:=i<=G.wm
		box.add_child(UI.row(("✔ " if i<G.wm else "")+str(d.t),str(d.d),"","ابدأ" if ok else "مقفولة",func():
			if missions.active(): msg("خلّص مهمتك الأول","",1.6);return
			_close_panel()
			d["wm"]=i;missions.start(d,false),ok))

func open_wk():
	var box:=_open_panel("مهمات الشارع")
	_h3(box,"مهمات جديدة · بتتفتح واحدة ورا التانية")
	var L:=missions.wk_list()
	for i in L.size():
		var d:Dictionary=L[i];var ok:=i<=G.wk
		box.add_child(UI.row(("✔ " if i<G.wk else "")+str(d.t),str(d.d),"","ابدأ" if ok else "مقفولة",func():
			if missions.active(): msg("خلّص مهمتك الأول","",1.6);return
			_close_panel()
			d["wk"]=i;missions.start(d,false),ok))
	_h3(box,"فوانيس مخفية · %d من %d"%[G.lan.size(),extras.lans.size()])
	box.add_child(UI.row("دوّر على النور البرتقالي","24 فانوس مخفي في أزقة طوكيو، وبتظهر نقطة برتقالي على الخريطة لما تقرّب. كل 6 مكافأة، وآخر فانوس: طيارة هدية","","",Callable()))
	_h3(box,"نشاط مفتوح")
	var ld:Dictionary=missions.lantern_def()
	box.add_child(UI.row(str(ld.t),str(ld.d),"¥4,500","ابدأ",func():
		if missions.active(): msg("خلّص مهمتك الأول","",1.6);return
		_close_panel()
		missions.start(ld,false),true))

func open_armory():
	var box:=_open_panel("مخزن السلاح")
	var w:Dictionary=G.wp
	if w.own.is_empty(): box.add_child(UI.row("لسه معندكش سلاح","محل السلاح في أكيهابارا (العلامة الحمرا على الخريطة)","","",Callable()))
	for k in w.own:
		var W:Dictionary=Weapons.WDEF[k];var slot:=1 if bool(W.two) else 0;var on:bool=str(w.sl[slot])==k
		var note:=("خانة "+("2" if slot else "1"))+("" if W.get("melee",false) else "  ·  %d/%d"%[int(w.own[k].mg),int(w.own[k].am)])
		box.add_child(UI.row(str(W.n),note,"","شايله" if on else "شيل ده",func():
			w.sl[slot]=k;w.cur=slot+1;G.save_game();open_armory(),not on,weapons._icon(k)))

func open_outfits(): _open_chars()

# ---------------------------------------------------------------- radar + full map (web style)
var map_z:=1.0
var wpt=null            # Vector2 waypoint set on the big map
var pois:=[]
var bm_ov:Control
var bm_c:Control
var bm_leg:PanelContainer
var bm:={"z":1.0,"cx":0.0,"cz":40.0}
var bm_press:=Vector2(-1,-1)
var bm_last:=Vector2.ZERO
var bm_moved:=false
const BV:=2.0*(City.HALF+200.0)

func _pois()->Array:
	if not pois.is_empty(): return pois
	for f in city.food: pois.append([float(f.x),float(f.z),str(f.kind)])
	for k in ["garage","guns","dealer","airport","museum","shrine","stadium","gas","parking","court","ferris","tower","skytree","park","hospital"]:
		if city.places.has(k): var p:Vector2=city.places[k];pois.append([p.x,p.y,k])
	return pois

func _map_pos()->Vector3: return player.position if interiors.inside==null else interiors.back

func _draw_map():
	var c:=minimap
	var vs:=get_viewport().get_visible_rect().size
	var ms:=clampf(vs.x*.16,118.0,172.0);c.position=Vector2(16+safe_l,12);c.size=Vector2(ms,ms)
	var pp:=_map_pos();var pc:=player.car
	var view:=280.0*2.4 if pc and pc.m.type=="plane" else 280.0*(1.0+minf(.9,absf(pc.speed if pc else 0.0)/50.0))
	view/=map_z
	var W:=ms
	var T:=func(x:float,z:float)->Vector2: return Vector2((x-pp.x)/view*W+W/2,(z-pp.z)/view*W+W/2)
	MapDraw.base(c,T,W/view,W,W,city)
	_markers(c,T,W,W,7.0,true)
	var a:float=player.car.h if player.car else player.yaw
	MapDraw.arrow(c,Vector2(W/2,W/2),Vector2(sin(a),cos(a)),.62)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color(0,0,0,.6),false,2.0)

func _markers(c:Control,T:Callable,W:float,H:float,r:float,edge:bool):
	var clampE:=func(p:Vector2)->Vector2:
		if not edge: return p
		var d:=p-Vector2(W/2,H/2);var m:=maxf(absf(d.x),absf(d.y));var rad:=W/2-r*1.6
		return Vector2(W/2,H/2)+d/m*rad if m>rad else p
	var mark:=func(x:float,z:float,t:String,col,rr:float):
		var p:Vector2=clampE.call(T.call(x,z))
		if t!="": MapDraw.icon(c,p,t,rr,col)
		else: c.draw_circle(p,rr,col);c.draw_arc(p,rr,0,TAU,16,Color.WHITE,2.0,true)
	for q in _pois():
		var p:Vector2=T.call(q[0],q[1])
		if p.x<-r or p.y<-r or p.x>W+r or p.y>H+r: continue
		MapDraw.icon(c,p,str(q[2]),r)
	var hm:Vector2=city.places.home;mark.call(hm.x,hm.y,"home",null,r*1.25)
	if friend and friend.get_node("Star").visible and not missions.active() and not online.active: mark.call(friend.position.x,friend.position.z,"story",null,r*1.4)
	for v in missions.police: mark.call(v.position.x,v.position.z,"",Color("#ff2040") if int(Time.get_ticks_msec()/160)%2 else Color("#3070ff"),r*.7)
	for e in weapons.enemies:
		if not e.dead: mark.call(float(e.x),float(e.z),"",Color("#e8262a"),r*.55)
	for pk in extras.prop_pos:
		var q2:Vector2=extras.prop_pos[pk];var pp2:Vector2=T.call(q2.x,q2.y)
		if pp2.x>-r and pp2.y>-r and pp2.x<W+r and pp2.y<H+r: MapDraw.icon(c,pp2,"prop_own" if G.props.has(pk) else "prop",r)
	if edge:
		for cp in extras.near_cats(_map_pos(),45.0):
			var q3:Vector2=T.call(cp.x,cp.y);c.draw_circle(q3,r*.38,Color("#ffd23f"));c.draw_arc(q3,r*.38,0,TAU,12,Color(0,0,0,.7),1.5,true)
		for lp in extras.near_lans(_map_pos(),60.0):
			var q4:Vector2=T.call(lp.x,lp.y);c.draw_circle(q4,r*.4,Color("#ff6a2a"));c.draw_arc(q4,r*.4,0,TAU,12,Color(0,0,0,.7),1.5,true)
	if extras.busy(): var gp:Vector2=extras.gig.p;mark.call(gp.x,gp.y,"taxi" if extras.gig.kind=="taxi" else "deliv",null,r*1.3)
	var tg=missions.target()
	if tg!=null: mark.call(tg.x,tg.y,"job",Color("#e0a800"),r*1.35)
	var rtg=races.target()
	if rtg!=null: mark.call(rtg.x,rtg.y,"job",Color("#29e7ff"),r*1.35)
	if online.active:
		var otg=online.target()
		if otg!=null: mark.call(otg.x,otg.y,"job",Color("#29e7ff"),r*1.35)
		for mp in online.map_points(): mark.call(float(mp[0].x),float(mp[0].y),"",mp[1],r*.75)
	if wpt!=null: mark.call(wpt.x,wpt.y,"pin",null,r*1.15)

func _toggle_map():
	bigmap=not bigmap
	bm_ov.visible=bigmap
	if bigmap:
		_bm_layout();var pp:=_map_pos();bm.z=2.2;bm.cx=pp.x;bm.cz=pp.z;_bm_clamp()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;bm_c.queue_redraw()
	elif started and not touch and not paused and not in_dialog: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _build_bigmap():
	bm_ov=Control.new();bm_ov.set_anchors_preset(Control.PRESET_FULL_RECT);bm_ov.visible=false;root_ui.add_child(bm_ov)
	var dim:=ColorRect.new();dim.color=Color(0,0,0,.82);dim.set_anchors_preset(Control.PRESET_FULL_RECT);dim.gui_input.connect(func(e): if (e is InputEventMouseButton and e.pressed): _toggle_map());bm_ov.add_child(dim)
	bm_c=Control.new();bm_c.clip_contents=true;bm_c.draw.connect(_draw_bigmap);bm_c.gui_input.connect(_bm_input);bm_ov.add_child(bm_c)
	bm_ov.resized.connect(_bm_layout)
	var zb:=VBoxContainer.new();zb.name="ZB";zb.add_theme_constant_override("separation",6);bm_ov.add_child(zb)
	for it in [["+",func(): _bm_zoom(1.5)],["−",func(): _bm_zoom(1/1.5)],["◎",func(): var pp:=_map_pos();bm.cx=pp.x;bm.cz=pp.z;_bm_clamp();bm_c.queue_redraw()],["؟",func(): bm_leg.visible=not bm_leg.visible]]:
		var b:=UI.button(str(it[0]),it[1],22);b.custom_minimum_size=Vector2(44,44)
		var s:=UI.box(Color(.06,.07,.08,.9),4,0,0);b.add_theme_stylebox_override("normal",s);b.add_theme_stylebox_override("hover",UI.box(Color(.15,.16,.18,.95),4,0,0));b.add_theme_stylebox_override("pressed",s)
		if str(it[0])=="◎": b.text="";var dot:=Control.new();dot.set_anchors_preset(Control.PRESET_FULL_RECT);dot.mouse_filter=Control.MOUSE_FILTER_IGNORE;dot.draw.connect(func(): dot.draw_arc(Vector2(22,22),8,0,TAU,20,Color.WHITE,2.0,true);dot.draw_circle(Vector2(22,22),3,Color.WHITE));b.add_child(dot)
		zb.add_child(b)
	var bt:=HBoxContainer.new();bt.name="BT";bt.add_theme_constant_override("separation",8);bm_c.add_child(bt)
	var clr:=UI.button("امسح العلامة",func(): wpt=null;bm_c.queue_redraw(),14);clr.name="Clr";clr.add_theme_stylebox_override("normal",UI.box(Color("#2a2b30"),4,16,8));bt.add_child(clr)
	var x:=UI.button("اقفل الخريطة",_toggle_map,14);x.add_theme_stylebox_override("normal",UI.box(UI.GOLD,4,16,8));x.add_theme_stylebox_override("hover",UI.box(UI.GOLD.lightened(.15),4,16,8))
	for k in ["font_color","font_hover_color","font_pressed_color"]: x.add_theme_color_override(k,Color("#111"))
	bt.add_child(x)
	var tip:=PanelContainer.new();tip.name="Tip";tip.add_theme_stylebox_override("panel",UI.box(Color(.06,.07,.08,.9),4,10,6));tip.mouse_filter=Control.MOUSE_FILTER_IGNORE;bm_c.add_child(tip)
	tip.add_child(UI.label("المس مكان = علامة · اسحب للتحريك",13,Color.WHITE,2))
	bm_leg=PanelContainer.new();bm_leg.add_theme_stylebox_override("panel",UI.box(Color(.06,.07,.08,.9),4,12,10));bm_leg.mouse_filter=Control.MOUSE_FILTER_IGNORE;bm_ov.add_child(bm_leg)
	var lv:=VBoxContainer.new();lv.add_theme_constant_override("separation",4);bm_leg.add_child(lv)
	for it in MapDraw.LEGEND:
		var hb:=HBoxContainer.new();hb.alignment=BoxContainer.ALIGNMENT_END;hb.add_theme_constant_override("separation",7);lv.add_child(hb)
		hb.add_child(UI.label(str(it[1]),13,Color.WHITE,2))
		var ic:=Control.new();ic.custom_minimum_size=Vector2(22,22);var t:String=it[0];ic.draw.connect(func(): MapDraw.icon(ic,Vector2(11,11),t,10));hb.add_child(ic)
	_bm_layout()

func _bm_layout():
	if not bm_c: return
	var vs:=get_viewport().get_visible_rect().size
	var s:=minf(minf(vs.y*.94,vs.x*.94),900.0)
	var o:=(vs-Vector2(s,s))/2
	bm_c.position=o;bm_c.size=Vector2(s,s)
	bm_leg.reset_size();var lw:=bm_leg.size.x;var lh:=bm_leg.size.y
	var zb:Control=bm_ov.get_node("ZB");zb.size=Vector2(44,4*50-6)
	var side:=o.x>=lw+16
	if side:
		# room beside the map: legend right, zoom left (outside the map)
		var sc:=minf(1.0,(vs.y-20)/lh);bm_leg.scale=Vector2(sc,sc)
		bm_leg.position=Vector2(o.x+s+10,o.y+(s-lh*sc)/2)
		zb.position=Vector2(o.x-54,o.y+s-zb.size.y)
	else:
		bm_leg.scale=Vector2.ONE;bm_leg.position=Vector2(o.x+s-lw-10,o.y+10)
		zb.position=Vector2(o.x+s-54,o.y+s-60-zb.size.y)
		bm_leg.visible=false
	var bt:Control=bm_c.get_node("BT");bt.reset_size();bt.position=Vector2((s-bt.size.x)/2,s-bt.size.y-10)
	var tip:Control=bm_c.get_node("Tip");tip.position=Vector2(10,10)

func _bm_T()->Dictionary:
	var S:float=BV/float(bm.z);var x0:float=float(bm.cx)-S/2;var z0:float=float(bm.cz)-S/2;var W:=bm_c.size.x
	return {"S":S,"x0":x0,"z0":z0,"k":W/S}

func _bm_clamp():
	bm.z=clampf(float(bm.z),1.0,9.0);var h:float=BV/float(bm.z)/2
	var X0:=-City.HALF-200.0;var Z0:=-City.HALF-130.0
	bm.cx=clampf(float(bm.cx),X0+h,X0+BV-h);bm.cz=clampf(float(bm.cz),Z0+h,Z0+BV-h)

func _bm_zoom(f:float):
	bm.z=float(bm.z)*f;_bm_clamp();bm_c.queue_redraw()

func _draw_bigmap():
	var V:=_bm_T();var W:=bm_c.size.x;var k:float=V.k;var x0:float=V.x0;var z0:float=V.z0
	var T:=func(x:float,z:float)->Vector2: return Vector2((x-x0)*k,(z-z0)*k)
	MapDraw.base(bm_c,T,k,W,W,city)
	# district names when zoomed out a bit
	var seen:={}
	for b in city.blocks:
		var d:String=b.d
		if seen.has(d) or not City.DN.has(d) or d in ["build","parking","court","gas"]: continue
		seen[d]=true
	_markers(bm_c,T,W,W,minf(16.0,7.0+float(bm.z)*1.3),false)
	var pp:=_map_pos();var a:float=player.car.h if player.car else player.yaw
	MapDraw.arrow(bm_c,T.call(pp.x,pp.z),Vector2(sin(a),cos(a)),1.0)
	bm_c.draw_rect(Rect2(Vector2.ZERO,bm_c.size),Color(1,1,1,.15),false,1.0)
	(bm_c.get_node("BT/Clr") as Control).visible=wpt!=null

func _bm_input(e:InputEvent):
	var press:=false;var rel:=false;var pos:=Vector2.ZERO;var drag:=false
	if e is InputEventMouseButton:
		var mb:=e as InputEventMouseButton
		if mb.button_index==MOUSE_BUTTON_WHEEL_UP and mb.pressed: _bm_zoom(1.25);return
		if mb.button_index==MOUSE_BUTTON_WHEEL_DOWN and mb.pressed: _bm_zoom(1/1.25);return
		if mb.button_index!=MOUSE_BUTTON_LEFT: return
		press=mb.pressed;rel=not mb.pressed;pos=mb.position
	elif e is InputEventMouseMotion and bm_press.x>=0: drag=true;pos=(e as InputEventMouseMotion).position
	elif e is InputEventMagnifyGesture: _bm_zoom((e as InputEventMagnifyGesture).factor);return
	else: return
	if press: bm_press=pos;bm_last=pos;bm_moved=false
	elif drag:
		var d:=pos-bm_last;bm_last=pos
		if (pos-bm_press).length()>8: bm_moved=true
		var V:=_bm_T();bm.cx=float(bm.cx)-d.x/float(V.k);bm.cz=float(bm.cz)-d.y/float(V.k);_bm_clamp();bm_c.queue_redraw()
	elif rel:
		if not bm_moved and bm_press.x>=0:
			var V:=_bm_T();wpt=Vector2(float(V.x0)+pos.x/float(V.k),float(V.z0)+pos.y/float(V.k));msg("حطيت علامة على الخريطة","",1.4);bm_c.queue_redraw()
		bm_press=Vector2(-1,-1)
