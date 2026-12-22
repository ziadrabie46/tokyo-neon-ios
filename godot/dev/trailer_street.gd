extends Node
# Promo video for the street-stories update: scripted shots recorded with Godot Movie Maker (dev/video/g26/record.sh).
# Everything on screen is the real game (phone, panel, missions, HUD, rewards); only the driving is an autopilot.
#   env: TR_DURS=<json array: seconds per shot>   TR_SEG=1,2.. (only those shots)   TR_SNAP=<every N frames> (png in /tmp/ts_*.png)
const FPS:=30.0
var M
var durs:Array=[]
var fr:=0
var s0:=0
var seg_i:=0
var cam_fn=null
var shot_t:=0.0
var layer:CanvasLayer
var fadeb:ColorRect
var only:=OS.get_environment("TR_SEG")
var snapit:=OS.get_environment("TR_SNAP")!=""
var snap_every:=maxi(1,int(OS.get_environment("TR_SNAP"))) if OS.get_environment("TR_SNAP")!="" else 15
var ap_tg=null            # Vector2 the autopilot steers to (null = off)
var ap_slow:=false
var ap_age:=0.0
var drift_on:=false
var drift_t:=0.0
var drift_zc:=0.0
var dbg:=OS.get_environment("TR_DBG")!=""

func _ready():
	process_priority=1000
	durs=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("TR_DURS")))
	G.reset_v3()
	G.minute=21*60;G.story=99;G.ch2=99;G.ch4=99;G.ch5=99;G.wm=99;G.wk=0;G.lan=[];G.money=420000;G.hp=100;G.ver=99;G.daily="x"
	G.owned=["kiri","hazer"];G.settings.car="hazer";G.char_id="zigoon"
	M=load("res://main.tscn").instantiate();add_child(M)
	layer=CanvasLayer.new();layer.layer=120;add_child(layer)
	fadeb=ColorRect.new();fadeb.color=Color.BLACK;fadeb.set_anchors_preset(Control.PRESET_FULL_RECT);fadeb.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(fadeb)
	while M.menu==null: await get_tree().process_frame
	M._play();M.sky.set_weather("clear");await sec(.5)
	for a in M.extras.ACH:   # no "achievement unlocked" pop-ups, except the one this update is about
		if a[0]!="wk" and not G.ach.has(a[0]): G.ach.append(a[0])
	for tag in M.friend.find_children("*","Label3D",true,false): tag.visible=false
	if only!="": fadeb.color.a=0
	for i in range(1,9):
		if only!="" and not (str(i) in only.split(",")): continue
		seg_i=i;s0=fr;seed(2600+i)
		print("SEG ",i," start frame ",fr," dur ",durs[i-1])
		await call("seg%d"%i)
		await rel(float(durs[i-1]))
	print("ALL DONE frame ",fr)
	get_tree().quit()

func sec(t:float):
	for i in int(round(t*FPS)): await get_tree().process_frame

func rel(t:float):
	while fr<s0+int(round(t*FPS)): await get_tree().process_frame

func _process(dt:float):
	shot_t+=dt;fr+=1
	if snapit and fr%snap_every==0: get_viewport().get_texture().get_image().save_png("/tmp/ts_%02d_%04d.png"%[seg_i,fr])
	G.minute=21*60+10;G.hp=100.0
	if dbg and fr==31 and M.player.car:
		var c0:Vehicle=M.player.car
		var out:=""
		for ang in [0.0,PI/2,PI,-PI/2]:
			for dd in [2.0,4.0,6.0,9.0]:
				var q:=c0.position+Vector3(sin(ang)*dd,0,cos(ang)*dd)
				out+=" a%d d%d=%s"%[int(rad_to_deg(ang)),int(dd),str(M.city.solid(q.x,q.z,1.0))]
		print("probe",out," L=",c0.L," W=",c0.W," cars=",M.cars.size())
		for v in M.cars:
			if is_instance_valid(v) and v!=c0 and Vector2(v.position.x-c0.position.x,v.position.z-c0.position.z).length()<14: print("near car ",v.key," d=",v.position.distance_to(c0.position))
	if dbg and fr%15==0 and M.player.car:
		var c:Vehicle=M.player.car
		print("dbg2 hb=%s brk=%.1f st=%.2f imp=%.2f surf=%d vx=%.1f vz=%.1f gear=%d solid=%s dead=%s frozen=%s"%[str(M.IN.hb),M.IN.brake,M.IN.steer,c.last_imp,c.surf,c.vx,c.vz,c.gear,str(M.city.solid(c.position.x,c.position.z,1.2)),str(M.weapons.dead),str(M.online.frozen)])
		print("dbg f=%d seg=%d pos=(%.0f,%.0f) spd=%.1f h=%.2f ap=%s i=%s joy=%s gas=%.1f in_dlg=%s pnl=%s"%[fr,seg_i,c.position.x,c.position.z,c.speed,c.h,str(ap_tg),str(M.missions.cur.get("i","-")),str(M.joy_vec),M.IN.gas,str(M.in_dialog),str(M.panel_box!=null)])
	if cam_fn is Callable and M and M.cam: (cam_fn as Callable).call(shot_t)
	if drift_on: _drift_drive(dt)
	elif ap_tg!=null: ap_age+=dt;_autopilot()

func shot(f):
	cam_fn=f;shot_t=0.0

func fade(a:float,b:float,t:float):
	fadeb.color.a=a;var tw:=create_tween();tw.tween_property(fadeb,"color:a",b,t)

func look(p:Vector3,at:Vector3,fov:=60.0):
	M.cam.global_position=p;M.cam.look_at(at,Vector3.UP);M.cam.fov=fov

func title(big:String,small:="",hold:=2.2,pos:="center",col:=Color("#ff2e88"),size:=96):
	UI.fonts()
	var box:=VBoxContainer.new();box.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.alignment=BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT);box.add_theme_constant_override("separation",0)
	if pos=="low": box.offset_top=360
	if pos=="lower": box.offset_top=470
	layer.add_child(box);layer.move_child(box,0)
	var a:=Label.new();a.text=big;a.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	a.add_theme_font_override("font",UI.font_k);a.add_theme_font_size_override("font_size",size if pos=="center" else (46 if pos=="lower" else 58))
	a.add_theme_color_override("font_color",col);a.add_theme_constant_override("outline_size",18);a.add_theme_color_override("font_outline_color",Color(0,0,0,.85))
	a.add_theme_color_override("font_shadow_color",Color(col.r,col.g,col.b,.5));a.add_theme_constant_override("shadow_outline_size",40);a.add_theme_constant_override("shadow_offset_x",0);a.add_theme_constant_override("shadow_offset_y",0)
	box.add_child(a)
	if small!="":
		var b:=Label.new();b.text=small;b.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_override("font",UI.font_b);b.add_theme_font_size_override("font_size",36)
		b.add_theme_color_override("font_color",Color.WHITE);b.add_theme_constant_override("outline_size",10);b.add_theme_color_override("font_outline_color",Color(0,0,0,.85))
		box.add_child(b)
	box.modulate.a=0.0;box.scale=Vector2(1.06,1.06);box.pivot_offset=Vector2(640,360)
	var tw:=create_tween();tw.set_parallel(true);tw.tween_property(box,"modulate:a",1.0,.35);tw.tween_property(box,"scale",Vector2.ONE,hold+.7)
	tw.tween_property(box,"modulate:a",0.0,.35).set_delay(.35+hold)
	tw.chain().tween_callback(box.queue_free)

# ---------------------------------------------------------------- driving helpers
func in_car():
	if M.player.car: return
	if M.my_car==null or not is_instance_valid(M.my_car): M._spawn_my_car()
	M.my_car.position=M.player.position+Vector3(2.5,0,0);M.player.position=M.my_car.position;M._act_car()
	for i in 3: await get_tree().process_frame

# road line next to a target: a start point `dist` metres before it along the road, and the heading to drive
# a start that is clear for 16 m ahead (props and poles sit on some road centres): tries other distances / the other side
func road_start(tg:Vector2,dist:float,flip:=false)->Array:
	var best:Array=_road_start1(tg,dist,flip)
	for k in [[0.0,false],[0.0,true],[7.0,false],[7.0,true],[-6.0,false],[14.0,false],[14.0,true],[21.0,false]]:
		var rs:Array=_road_start1(tg,dist+float(k[0]),bool(k[1]) != flip)
		var ok:=true;var dirv:=Vector2(sin(float(rs[1])),cos(float(rs[1])))
		for d in range(-6,20,2):
			var q:Vector2=Vector2(rs[0])+dirv*float(d)
			if M.city.solid(q.x,q.y,1.6) or M.city.solid(q.x+dirv.y*1.8,q.y-dirv.x*1.8,.8) or M.city.solid(q.x-dirv.y*1.8,q.y+dirv.x*1.8,.8): ok=false;break
		if ok: return rs
	return best

func _road_start1(tg:Vector2,dist:float,flip:=false)->Array:
	var bj:=0;var bi:=0;var dj:=1e9;var di:=1e9
	for j in range(0,City.N+1):
		if absf(tg.y-City.rc(j))<dj: dj=absf(tg.y-City.rc(j));bj=j
		if absf(tg.x-City.rc(j))<di: di=absf(tg.x-City.rc(j));bi=j
	var lim:=City.HALF-30.0
	if dj<=di:
		# (street lamps stand on the road centre line, so start in the lane on the target's side)
		var z:=City.rc(bj)+(4.2 if tg.y>=City.rc(bj) else -4.2);var sx:=tg.x-dist if (tg.x-dist>-lim and not flip) or tg.x+dist>lim else tg.x+dist
		return [Vector2(sx,z),PI*.5 if sx<tg.x else -PI*.5]
	var x:=City.rc(bi)+(4.2 if tg.x>=City.rc(bi) else -4.2);var sz:=tg.y-dist if (tg.y-dist>-lim and not flip) or tg.y+dist>lim else tg.y+dist
	return [Vector2(x,sz),0.0 if sz<tg.y else PI]

func clear_traffic(p:Vector2,r:float):
	for v in M.cars.duplicate():
		if v==M.player.car or not is_instance_valid(v): continue
		if Vector2(v.position.x-p.x,v.position.z-p.y).length()<r:
			M.cars.erase(v);v.queue_free()

func put_car(p:Vector2,h:float,spd:=10.0):
	await in_car()
	var c:Vehicle=M.player.car
	clear_traffic(p,22.0)
	c.position=Vector3(p.x,0,p.y);c.h=h;c.rotation.y=h;c.speed=spd;c.vx=sin(h)*spd;c.vz=cos(h)*spd
	M.player.position=c.position;M.player.cam_yaw=h+PI;M.player.cam_pitch=-.16
	M.cam.global_position=c.position+Vector3(-sin(h)*7,3.4,-cos(h)*7)
	for i in 2: await get_tree().process_frame

func approach(tg:Vector2,dist:=50.0,spd:=12.0):
	var rs:=road_start(tg,dist)
	await put_car(rs[0],rs[1],spd)
	ap_tg=tg;ap_age=0.0

func stop_ap():
	ap_tg=null;drift_on=false;M.joy_id=-1;M.joy_vec=Vector2.ZERO;M.tbtn["hb"]=false

var stuck_t:=0.0
var stuck_n:=0
func _autopilot():
	var c:Vehicle=M.player.car
	if c==null: return
	var tg:Vector2=ap_tg
	# stuck on something (a parked car, a kerb)? put the car back on the road a bit before the target
	if absf(c.speed)<1.5 and ap_age>.5: stuck_t+=1.0/FPS
	else: stuck_t=0.0
	if stuck_t>.4:
		stuck_t=0.0
		stuck_n+=1
		var rs:=road_start(tg,26.0+float(stuck_n%3)*9.0,stuck_n%2==1)
		clear_traffic(rs[0],22.0)
		c.position=Vector3(rs[0].x,0,rs[0].y);c.h=rs[1];c.rotation.y=rs[1];c.speed=10.0;c.vx=sin(rs[1])*10.0;c.vz=cos(rs[1])*10.0
		M.player.position=c.position;M.player.cam_yaw=rs[1]+PI
	var dx:float=tg.x-c.position.x;var dz:float=tg.y-c.position.z
	var err:=wrapf(atan2(dx,dz)-c.h,-PI,PI)
	var near:=Vector2(dx,dz).length()
	var ty:=-1.0 if (absf(err)<.45 or c.speed<9.0) else -.15
	if near<16.0 and c.speed>11.0: ty=.0
	if c.speed>(20.0 if ap_slow else 27.0): ty=0.0
	M.joy_id=99;M.joy_vec=Vector2(-clampf(err*1.7,-1,1),ty)   # the game negates joystick x for steering

# serpentine drifting down a straight road: gas, flick left/right, handbrake taps
func _drift_drive(dt:float):
	var c:Vehicle=M.player.car
	if c==null: return
	drift_t+=dt
	var ph:=fmod(drift_t,1.7)
	var side:=1.0 if int(drift_t/1.7)%2==0 else -1.0
	var along:=Vector2(sin(c.h),cos(c.h))
	var keep:=wrapf(0.0 - c.position.z*0.0,-1,1)   # (the road is long enough; no lane keeping needed)
	var ez:float=c.position.z-drift_zc
	var st:float=clampf(side*(.8 if ph<1.1 else -.25)+ez*.05,-1.0,1.0)
	if absf(c.speed)<2.5 and drift_t>1.6:     # beached on the kerb: back on the road centre line
		c.position=Vector3(c.position.x+8.0,0,drift_zc);c.h=PI*.5;c.rotation.y=c.h;c.speed=12.0;c.vx=12.0;c.vz=0.0;M.player.position=c.position;M.player.cam_yaw=c.h+PI;drift_t=maxf(drift_t,1.7)
	M.joy_id=99;M.joy_vec=Vector2(-st,-1.0 if c.speed<22.0 else -.55)
	M.tbtn["hb"]=ph>.12 and ph<.55
	if absf(c.position.x)>City.HALF-40.0 or absf(c.position.z)>City.HALF-40.0: M.joy_vec.y=.2

func next_item():
	for it in M.missions.items:
		if is_instance_valid(it) and (it as Node3D).visible: return it
	return null

func mission_pt(i:int)->Vector2:
	var pts:Array=M.missions.cur.pts
	return pts[mini(i,pts.size()-1)].p

func silent_cancel():
	var MS=M.missions
	MS.marker.visible=false;MS.ring.visible=false
	for it in MS.items: it.queue_free()
	MS.items.clear()
	MS.cur={};MS.job={}

func skip_talk(max_t:=1.2):
	var t:=0.0
	while M.in_dialog and t<max_t:
		await get_tree().process_frame;t+=1.0/FPS
	var k:=0
	while M.in_dialog and k<8: M.skip_b.pressed.emit();k+=1;await get_tree().process_frame

# ================================================================ shots
func seg1():
	# aerial push over the neon city in a lightning storm, then the title
	M.hud.visible=false;M.root_ui.visible=false
	M.sky.set_weather("storm");M.sky.rain_amt=1.0
	var sk:Vector2=M.city.places.skytree
	shot(func(t:float): var a:=.9+t*.05;look(Vector3(sk.x+sin(a)*330,120-t*5,sk.y+cos(a)*330),Vector3(sk.x*.5,25,sk.y*.5),56))
	fade(1,0,1.0);await sec(.6);M.sky.strike()
	title("مهمات الشارع","تحديث جديد في طوكيو نيون",3.0,"center",Color("#ffd23f"),110)
	await rel(3.6);M.sky.strike()
	await rel(6.4);M.sky.strike()
	await rel(7.4)
	title("عاصفة برق · فوانيس مخفية","٦ مهمات جديدة",1.4,"lower",Color("#ff9f43"))

func seg2():
	# the phone: the new tile, then the list of missions
	M.hud.visible=true;M.root_ui.visible=true
	M.sky.set_weather("clear");M.sky.rain_amt=0.0
	var P:Player=M.player
	var cr:Vector2=M.city.places.cross
	P.position=Vector3(cr.x+15.0,0,cr.y+11.0);P.yaw=PI
	shot(func(t:float): var a:=t*.12+.6;look(P.position+Vector3(sin(a)*11,4.2,cos(a)*11),P.position+Vector3(0,1.5,0),58))
	await sec(.5)
	M.extras.open_phone()
	await rel(3.0)
	M._close_panel();M.open_wk()

func seg3():
	# 1) ramen at dawn: pick up in Shinjuku, deliver to the stadium
	M._close_panel();shot(null);stop_ap()
	M.sky.set_weather("rain")
	var d:Dictionary=M.missions.wk_list()[0];d["wk"]=0
	M.missions.start(d,false)
	await get_tree().process_frame
	title("رامن الفجر","١ · توصيل بالوقت",1.8,"low",Color("#ffd23f"))
	await approach(mission_pt(0),42.0,13.0)
	var t0:=fr
	while int(M.missions.cur.get("i",0))==0 and fr-t0<120: await get_tree().process_frame
	await sec(.35)
	fade(0,1,.12);await sec(.16)
	await approach(mission_pt(1),56.0,13.0)
	fade(1,0,.2)
	t0=fr
	while M.missions.active() and fr-t0<160: await get_tree().process_frame
	stop_ap()
	await skip_talk(.8)

func seg4():
	# 2) drifting on the wet streets
	M.sky.set_weather("rain");stop_ap();M._close_panel()
	var d:Dictionary=M.missions.wk_list()[1];d["wk"]=1
	M.missions.start(d,false)
	await get_tree().process_frame
	title("درفت الشتا","٢ · 4000 نقطة درفت",1.8,"low",Color("#29e7ff"))
	var z:=City.rc(6);drift_zc=z
	await put_car(Vector2(-City.HALF+70.0,z),PI*.5,14.0)
	drift_on=true;drift_t=0.0
	for k in 4:
		await rel(1.3+k*1.35)
		M.missions.on_bank(1050)      # banked drift chains (the same call the car makes when a chain ends)
	await rel(6.9)
	stop_ap()
	await skip_talk(.6)

func seg5():
	# 3) lantern night: collect the lanterns, bring them to the shrine, fireworks + the 4x4 key
	stop_ap();M._close_panel()
	M.sky.set_weather("clear")
	var d:Dictionary=M.missions.wk_list()[2];d["wk"]=2
	M.missions.start(d,false)
	await get_tree().process_frame
	title("ليلة الفوانيس","٣ · لمّ ٨ فوانيس دهبي",1.8,"low",Color("#ff9f43"))
	ap_slow=true
	var n:=0
	while n<3:
		var it=next_item()
		if it==null: break
		var tg:=Vector2((it as Node3D).position.x,(it as Node3D).position.z)
		if n>0:
			fade(0,1,.05);await sec(.07)
		await approach(tg,18.0,13.0)
		if n>0: fade(1,0,.08)
		var t0:=fr
		while is_instance_valid(it) and (it as Node3D).visible and fr-t0<40: await get_tree().process_frame
		n+=1
	for it in M.missions.items: (it as Node3D).visible=false   # (the rest are collected off-camera)
	fade(0,1,.1);await sec(.12)
	ap_slow=true
	await approach(M.city.places.shrine,40.0,14.0)
	fade(1,0,.15)
	var t1:=fr
	while M.missions.active() and fr-t1<110: await get_tree().process_frame
	stop_ap();ap_slow=false
	await sec(.4)
	await skip_talk(1.6)

func seg6():
	# 4-6) chase, a race under lightning, the boss fight: the race on camera, then the panel with all six done
	stop_ap();M._close_panel()
	fadeb.color.a=1.0
	M.sky.set_weather("storm");M.sky.rain_amt=1.0
	var d:Dictionary=M.missions.wk_list()[4];d["wk"]=4
	M.missions.start(d,false)
	await get_tree().process_frame
	title("سباق العاصفة","٥ · برق ومطر · ١٣ نقطة",1.6,"low",Color("#ff2e88"))
	ap_slow=false
	var pts:Array=M.missions.cur.pts
	var p0:Vector2=pts[0].p
	var rs:=road_start(p0,City.PITCH*1.0)
	await put_car(rs[0],rs[1],16.0)
	fade(1,0,.25)
	M.missions.cur["i"]=0
	var k:=0
	while M.missions.active() and fr<s0+int(4.4*FPS):
		var i:int=int(M.missions.cur.get("i",0))
		if i<pts.size(): ap_tg=pts[i].p
		if k==0 and fr>s0+int(.7*FPS): M.sky.strike();k=1
		if k==1 and fr>s0+int(2.5*FPS): M.sky.strike();k=2
		await get_tree().process_frame
	stop_ap();silent_cancel()
	G.wk=6
	fade(0,1,.15);await sec(.2)
	M.player.cam_lock=false
	M.open_wk()
	fade(1,0,.2)

func seg7():
	# 24 hidden lanterns: the radar dot, the beam, a pickup, and the last one (plane gift + fireworks)
	M._close_panel();stop_ap();M.sky.set_weather("clear");M.sky.rain_amt=0.0
	var E=M.extras
	G.lan=[]
	for i in 23: if i!=0: G.lan.append(i)
	for c in E.lans: (c.n as Node3D).visible=not G.lan.has(int(c.i))
	var P:Player=M.player
	fadeb.color.a=1.0
	if P.car:
		P.car.speed=0.0;P.car.vx=0.0;P.car.vz=0.0;M._act_car()
		for i in 3: await get_tree().process_frame
		if P.car: P.exit_car()
	M.hud.visible=true;M.root_ui.visible=true;P.cam_lock=false
	var c0:Dictionary=E.lans[0]
	var from:=Vector3(float(c0.p.x)-26.0,0,float(c0.p.y)-6.0)
	P.position=from;P.yaw=PI*.5;P.model.rotation.y=P.yaw;P.cam_yaw=P.yaw+PI;P.cam_pitch=-.1
	await sec(.25);fade(1,0,.3)
	title("فانوس مخفي","النقطة البرتقالي على الخريطة",1.8,"low",Color("#ff9f43"))
	# walk to it (run)
	var t0:=fr
	while E.lans[0].n.visible and fr-t0<120:
		var dx:float=float(c0.p.x)-P.position.x;var dz:float=float(c0.p.y)-P.position.z
		var want:=atan2(dx,dz)
		M.joy_id=99;M.joy_vec=Vector2(0,-1)    # forward; the camera yaw decides the direction
		P.cam_yaw=lerp_angle(P.cam_yaw,want+PI,.2)
		await get_tree().process_frame
	M.joy_id=-1;M.joy_vec=Vector2.ZERO
	await rel(4.4)
	# the last lantern of 24
	var cl:Dictionary=E.lans[23]
	P.position=Vector3(float(cl.p.x)-9.0,0,float(cl.p.y)-2.0);P.yaw=PI*.5;P.model.rotation.y=P.yaw;P.cam_yaw=P.yaw+PI
	for c in E.lans: if int(c.i)==23: (c.n as Node3D).visible=true
	await sec(.3)
	title("آخر فانوس","طيارة هدية · ¥61,500",2.2,"lower",Color("#7cff6b"))
	t0=fr
	while not G.lan.has(23) and fr-t0<110:
		M.joy_id=99;M.joy_vec=Vector2(0,-1)
		P.cam_yaw=lerp_angle(P.cam_yaw,atan2(float(cl.p.x)-P.position.x,float(cl.p.y)-P.position.z)+PI,.25)
		await get_tree().process_frame
	M.joy_id=-1;M.joy_vec=Vector2.ZERO

func seg8():
	# end card
	stop_ap();M._close_panel();fade(0,1,.35);await sec(.4)
	M.hud.visible=false;M.root_ui.visible=false
	M.sky.set_weather("storm");M.sky.rain_amt=1.0
	var sk:Vector2=M.city.places.skytree
	shot(func(t:float): var a:=2.2+t*.1;look(Vector3(sk.x+sin(a)*170,38+t*5,sk.y+cos(a)*170),Vector3(sk.x,92+t*6,sk.y),58))
	var dim:=ColorRect.new();dim.color=Color(0,0,0,0);dim.set_anchors_preset(Control.PRESET_FULL_RECT);layer.add_child(dim);layer.move_child(dim,0)
	create_tween().tween_property(dim,"color:a",.45,.8)
	fade(1,0,.5)
	await sec(.4);title("طوكيو نيون","أقوى تحديث · ببلاش على itch.io",4.2,"center",Color("#ff2e88"),104);M.sky.strike()
	await sec(1.6);title("ziadgg.itch.io/tokyoneon","ويندوز · لينكس · أندرويد · آيفون · المتصفح",3.4,"lower",Color("#29e7ff"))
	await rel(float(durs[7])-1.0);fade(0,1,.9)
