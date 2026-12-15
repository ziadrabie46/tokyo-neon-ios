extends Node
# Promo video for the online update: scripted shots recorded with Godot Movie Maker (dev/video/g25/record.sh).
# The game is real (menus, host referee, markers, HUD, results); the other players are scripted stand-ins that
# feed the same snapshot path a remote player would, because a promo can't wait for four people to be online.
#   env: TR_DURS=<json array: seconds per shot>   TR_SEG=1,2.. (only those shots)   TR_SNAP=1 (png every 15 frames)
const FPS:=30.0
var M
var O:Online
var U:OnlineUI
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
var fk:={}               # fake players: id -> {kind, ph, off, w, car, path, ...}
var fk_clock:=0.0
var fk_acc:=0.0
var go_t:=-1.0           # seconds since "go" (race / dm), -1 = not running
var auto_drive:=false
var aim_fire:=false
var group:=Vector3.ZERO
var rt_pts:Array=[]

func _ready():
	process_priority=1000
	durs=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("TR_DURS")))
	G.minute=21*60;G.story=99;G.ch2=99;G.ch4=99;G.ch5=99;G.money=420000;G.hp=100;G.ver=99;G.daily="x";G.reset_v3()
	G.owned=["kiri","hazer"];G.settings.car="hazer";G.char_id="zigoon";G.settings["relay"]=OS.get_environment("TN_RELAY")
	M=load("res://main.tscn").instantiate();add_child(M)
	layer=CanvasLayer.new();layer.layer=120;add_child(layer)
	fadeb=ColorRect.new();fadeb.color=Color.BLACK;fadeb.set_anchors_preset(Control.PRESET_FULL_RECT);fadeb.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(fadeb)
	while M.menu==null: await get_tree().process_frame
	M._play();M.sky.set_weather("clear");await sec(.5)
	O=M.online;U=O.ui
	for a in M.extras.ACH:   # no "achievement unlocked" pop-ups in the footage
		if not G.ach.has(a[0]): G.ach.append(a[0])
	for tag in M.friend.find_children("*","Label3D",true,false): tag.visible=false
	if only!="": fadeb.color.a=0
	if only!="" and not ("4" in only.split(",")) and (("5" in only.split(",")) or ("6" in only.split(","))):
		await host_and_fakes()
	for i in range(1,9):
		if only!="" and not (str(i) in only.split(",")): continue
		seg_i=i;s0=fr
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
	if snapit and fr%snap_every==0: get_viewport().get_texture().get_image().save_png("/tmp/tr_%02d_%04d.png"%[seg_i,fr])
	if only=="" or true: G.minute=21*60+10
	if cam_fn is Callable and M and M.cam: (cam_fn as Callable).call(shot_t)
	if go_t>=0.0: go_t+=dt
	fk_clock+=dt;fk_acc+=dt
	if fk_acc>=1.0/12.0 and O!=null and O.active:
		fk_acc=0.0;_fake_tick()
	if auto_drive: _autopilot()
	if aim_fire: _aim_fire()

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

# ---------------------------------------------------------------- typing helper (forms)
func type_into(le:LineEdit,txt:String,per:=2):
	le.text=""
	for i in txt.length():
		if not is_instance_valid(le): return
		le.text=txt.substr(0,i+1)
		for k in per: await get_tree().process_frame

func hide_relay():
	# the local relay address is an implementation detail of the recording rig, not something to show
	if U.f_relay!=null and is_instance_valid(U.f_relay):
		U.f_relay.text=OS.get_environment("TN_RELAY");(U.f_relay.get_parent() as Control).visible=false

# ---------------------------------------------------------------- fake players
func inject(id:int,x:float,z:float,h:float,vx:float,vz:float,car:String,anim:int,w:String,hp:=100.0,dead:=false):
	var d:={"k":"s","p":[x,0.0,z],"h":h,"v":[vx,vz],"hp":hp,"sp":sqrt(vx*vx+vz*vz),"st":0.0,"f":16 if dead else 0}
	if car!="": d["c"]=car
	else: d["a"]=anim;d["w"]=w
	O._snap_in(id,d)
	if O.is_host and O.H!=null: O.H.snap(id,d)

func add_fakes(list:Array):
	for e in list:
		var id:int=e.id;var nick:String=e.nick
		O.net.players[id]={"nick":nick};O.nicks[id]=nick;O.H.add_player(id,nick)
		O.info[id]={"m":e.m,"c":e.c,"tn":{}}
		fk[id]=e
		O._toast(nick+" دخل السيرفر")

func _fake_tick():
	var P:Vector3=M.player.position
	for id in fk:
		var e:Dictionary=fk[id]
		match str(e.kind):
			"walk":    # strolling in a circle around the group centre
				var w:float=float(e.w);var r:float=float(e.r);var a:float=float(e.ph)+fk_clock*w
				var c:Vector3=group
				var pos:=c+Vector3(cos(a)*r,0,sin(a)*r)
				var vel:=Vector3(-sin(a)*r*w,0,cos(a)*r*w)
				inject(id,pos.x,pos.z,atan2(vel.x,vel.z),vel.x,vel.z,"",int(e.get("anim",1)),str(e.get("wp","")))
			"loop":    # car doing laps around the group
				var w:float=float(e.w);var r:float=float(e.r);var a:float=float(e.ph)+fk_clock*w
				var pos:=group+Vector3(cos(a)*r,0,sin(a)*r)
				var vel:=Vector3(-sin(a)*r*w,0,cos(a)*r*w)
				inject(id,pos.x,pos.z,atan2(vel.x,vel.z),vel.x,vel.z,str(e.car),0,"")
			"grid":    # waiting on the start line, then racing along the route
				_race_fake(id,e)
			"fight":   # circling the player at pistol range
				var w:float=float(e.w);var r:float=float(e.r);var a:float=float(e.ph)+fk_clock*w
				var c:Vector3=P+Vector3(sin(float(e.base))*7.0,0,cos(float(e.base))*7.0)
				var pos:=c+Vector3(cos(a)*r,0,sin(a)*r)
				var vel:=Vector3(-sin(a)*r*w,0,cos(a)*r*w)
				var dead:bool=float(e.get("die",1e9))<=go_t and go_t>=0.0 and go_t<float(e.get("die",1e9))+2.4
				if dead:
					inject(id,e.lx,e.lz,e.lh,0,0,"",0,str(e.wp),0.0,true)
				else:
					if go_t<0.0: vel=Vector3.ZERO
					# the "victim" side normally applies damage; the stand-ins just drain their HP on a script
					var hp:=100.0
					if go_t>=0.0:
						var dd:float=float(e.get("die",1e9))
						hp=clampf((dd-go_t)/1.8,0.0,1.0)*100.0 if dd<900.0 else clampf(100.0-go_t*9.0,45.0,100.0)
					inject(id,pos.x,pos.z,atan2(vel.x,vel.z) if vel.length()>.1 else float(e.lh),vel.x,vel.z,"",2 if vel.length()>.5 else 0,str(e.wp),hp)
					e.lx=pos.x;e.lz=pos.z;e.lh=atan2(vel.x,vel.z) if vel.length()>.1 else float(e.lh)

func _race_fake(id:int,e:Dictionary):
	var slot:=int((O.last_act.get("sl",{}) as Dictionary).get(str(id),id))
	var sp:Array=O.spawns[slot%O.spawns.size()] if O.spawns.size()>0 else [group.x,group.z,0.0]
	var car:String=str(e.car)
	if go_t<0.0:
		inject(id,float(sp[0]),float(sp[1]),float(sp[2]),0,0,car,0,"")
		return
	# distance along [spawn, rt[1], rt[2], …] with a launch ramp
	var t:float=go_t*float(e.get("gain",1.0))
	var dist:float=4.2*t*t if t<3.0 else 4.2*9.0+25.0*(t-3.0)
	var pts:Array=[Vector2(float(sp[0]),float(sp[1]))]+rt_pts
	var rem:=dist;var pos:=pts[0] as Vector2;var dirv:=Vector2(sin(float(sp[2])),cos(float(sp[2])))
	for i in range(1,pts.size()):
		var seg:Vector2=(pts[i] as Vector2)-(pts[i-1] as Vector2);var L:=seg.length()
		if L<.01: continue
		dirv=seg/L
		if rem<=L: pos=(pts[i-1] as Vector2)+dirv*rem;rem=-1.0;break
		rem-=L;pos=pts[i] as Vector2
	var spd:float=minf(4.2*2.0*t,25.0)
	var side:=Vector2(dirv.y,-dirv.x)*float(e.get("lane",0.0))
	inject(id,pos.x+side.x,pos.y+side.y,atan2(dirv.x,dirv.y),dirv.x*spd,dirv.y*spd,car,0,"")

func _autopilot():
	var P:Player=M.player
	var c:Vehicle=P.car
	if c==null: return
	var tg=O.target()
	if tg==null or go_t<0.0: M.joy_id=-1;M.joy_vec=Vector2.ZERO;return
	var dx:float=float(tg.x)-c.position.x;var dz:float=float(tg.y)-c.position.z
	var err:=wrapf(atan2(dx,dz)-c.h,-PI,PI)
	var ty:=-1.0 if (absf(err)<.45 or c.speed<9.0) else -.15
	M.joy_id=99;M.joy_vec=Vector2(-clampf(err*1.7,-1,1),ty)   # the game negates joystick x for steering

func _clear_dir(p:Vector3)->float:
	var best:=0.0;var bs:=-1.0
	for k in 24:
		var a:=float(k)/24.0*TAU;var m:=99.0
		for off in [-.35,0.0,.35]:
			var d:=0.0
			while d<16.0 and not M.city.solid(p.x+sin(a+off)*d,p.z+cos(a+off)*d,1.0): d+=1.0
			m=minf(m,d)
		if m>bs: bs=m;best=a
	print("clear dir ",best," room ",bs)
	return best

func _aim_fire():
	var P:Player=M.player
	if go_t<0.0: return
	var best:=1e9;var tp:=Vector3.ZERO
	for id in fk:
		var e:Dictionary=fk[id]
		if not e.has("lx"): continue
		var dd:=Vector2(float(e.lx)-P.position.x,float(e.lz)-P.position.z).length()
		var dead:bool=float(e.get("die",1e9))<=go_t
		if dead: continue
		if dd<best: best=dd;tp=Vector3(float(e.lx),0,float(e.lz))
	if best<1e8:
		var want:=atan2(P.position.x-tp.x,P.position.z-tp.z)
		P.cam_yaw=lerp_angle(P.cam_yaw,want,.25)
		if fr%5==0: M.weapons.cd=0;M.weapons.shoot()
	G.hp=maxf(G.hp,70.0)

# ================================================================ shots
func seg1():
	# aerial push over the neon city, then the title
	M.hud.visible=false;M.root_ui.visible=false
	var sk:Vector2=M.city.places.skytree
	shot(func(t:float): var a:=.9+t*.05;look(Vector3(sk.x+sin(a)*330,120-t*5,sk.y+cos(a)*330),Vector3(sk.x*.5,25,sk.y*.5),56))
	fade(1,0,1.0);await sec(.7)
	title("طوكيو نيون","أونلاين · العب مع صحابك",3.0,"center",Color("#ff2e88"),110)

func seg2():
	# create-a-server form: name + optional password
	M.hud.visible=true;M.root_ui.visible=true
	var P:Player=M.player
	var cr:Vector2=M.city.places.cross
	O._place_foot(cr.x+15.0,cr.y+11.0,PI)
	shot(func(t:float): var a:=t*.12+.6;look(P.position+Vector3(sin(a)*11,4.2,cos(a)*11),P.position+Vector3(0,1.5,0),58))
	U.open_menu();await sec(1.0)
	U.open_host();hide_relay()
	await sec(.3);await type_into(U.f_nick,"زيجون",2)
	await sec(.2);await type_into(U.f_name,"سباق الشلة",2)
	await sec(.2);await type_into(U.f_pass,"1234",3)

func seg3():
	# join form: type the name, or pick from the open servers
	U.v_name="";U.v_pass="";U._keep();M._close_panel();await sec(.1)
	U.open_join();hide_relay()
	U._rooms([{"name":"سباق الشلة","locked":true,"players":3,"max":8,"host":"زيجون","info":{"a":"دورة شيبويا"}},{"name":"Drift Kings","locked":false,"players":5,"max":12,"host":"Ken","info":{}},{"name":"شلة الكورنيش","locked":true,"players":2,"max":6,"host":"كريم","info":{}}])
	await sec(.5);await type_into(U.f_nick,"لوجيه",2)
	await sec(.2);await type_into(U.f_name,"سباق الشلة",2)
	await sec(.2);await type_into(U.f_pass,"1234",3)

func host_and_fakes(cut:=false):
	U.v_name="";U.v_pass="";U._keep();M._close_panel()
	O.host_server("سباق الشلة","1234",8,"زيجون")
	var t0:=fr
	while not O.active and fr-t0<150: await get_tree().process_frame
	await sec(.3)
	var P:Player=M.player
	var fw:=Vector3(sin(P.yaw),0,cos(P.yaw))
	group=P.position+fw*7.0
	if cut: shot(func(t:float): var a:=t*.15+.3;var c:=(P.position+group)*.5;look(c+Vector3(sin(a)*12,3.4,cos(a)*12),c+Vector3(0,1.3,0),58))
	add_fakes([
		{"id":2,"nick":"لوجيه","m":"sophia","c":"hazer","kind":"walk","r":3.6,"w":.5,"ph":0.0,"anim":1,"wp":"pistol"},
		{"id":3,"nick":"كين","m":"jpman","c":"kiri","kind":"loop","car":"hazer","r":13.0,"w":.5,"ph":1.2},
		{"id":4,"nick":"كريم","m":"father","c":"hazer","kind":"walk","r":6.5,"w":-.35,"ph":3.0,"anim":1,"wp":""}])
	for i in 6: await get_tree().process_frame

func seg4():
	# a real server on the local relay + friends around the city crossing
	await host_and_fakes(true)

func seg5():
	# a race: countdown, launch, the host's ring markers, then the activity catalog
	M._close_panel();shot(null)
	var race:Dictionary=OCat.get_act("race_shibuya")
	if race.is_empty(): race=OCat.by_cat("race")[0]
	O.start_activity(str(race.id),["x2"])
	for i in 4: await get_tree().process_frame
	rt_pts.clear()
	var rt:Array=O.A.p.rt
	for i in range(1,rt.size()): rt_pts.append(Vector2(City.rc((rt[i] as Vector2i).x),City.rc((rt[i] as Vector2i).y)))
	var ck:String=O._car_for_team();if ck=="" or ck=="!foot": ck="hazer"
	for id in fk: fk[id]={"kind":"grid","car":ck if id!=3 else "kiri","lane":(id-3)*3.0,"gain":1.0-(id-2)*.04}
	O.H.t_ph=2.8;O.count_t=2.2
	await rel(2.0);go_t=0.0;auto_drive=true
	await rel(6.0)
	auto_drive=false;M.joy_id=-1;M.joy_vec=Vector2.ZERO
	O.ui.tab="acts";O.ui.cat="race";O.ui.open_hub()
	await rel(7.3);O.ui.cat="chase";O.ui.open_hub()
	await rel(8.2);O.ui.cat="team";O.ui.open_hub()

func seg6():
	# gunfight with friends' avatars; kill feed + results
	auto_drive=false;go_t=-1.0;M.joy_id=-1;M.joy_vec=Vector2.ZERO
	M._close_panel();O.stop_activity();M._close_panel();O.ui.close_results()
	var dm:Dictionary=OCat.get_act("dm_crossing")
	if dm.is_empty(): dm=OCat.by_cat("dm")[0]
	O.start_activity(str(dm.id),[])
	for i in 4: await get_tree().process_frame
	var ba:=_clear_dir(M.player.position)
	M.player.cam_yaw=ba+PI
	fk={
		2:{"kind":"fight","r":2.6,"w":.8,"ph":0.0,"base":ba-.22,"wp":"pistol","die":3.3,"lx":0.0,"lz":0.0,"lh":0.0},
		3:{"kind":"fight","r":2.2,"w":-.9,"ph":2.0,"base":ba+.05,"wp":"smg","die":999.0,"lx":0.0,"lz":0.0,"lh":0.0},
		4:{"kind":"fight","r":2.8,"w":.7,"ph":4.0,"base":ba+.25,"wp":"pistol","die":4.6,"lx":0.0,"lz":0.0,"lh":0.0}}
	O.H.t_ph=3.4;O.count_t=1.6
	M.aim_toggle=true;M.player.cam_pitch=-.06
	await rel(1.8);go_t=0.0;aim_fire=true
	while go_t<3.4 and fr<s0+int(5.4*FPS): await get_tree().process_frame
	O.H.die(2,O.my_id,"pistol")
	while go_t<4.7 and fr<s0+int(5.6*FPS): await get_tree().process_frame
	O.H.die(4,O.my_id,"pistol")
	await rel(5.6);aim_fire=false;M.aim_toggle=false
	O.H._finish("time")      # a real round result from the referee (kills credited above)

func seg7():
	# host picks mods on top of an activity
	go_t=-1.0;aim_fire=false
	await sec(.3);M._close_panel()
	O.ui.sel_mods=[];O.ui.tab="acts";O.ui.cat="dm";O.ui.open_hub()
	await rel(1.8);O.ui.sel_mods=["moon"];O.ui.open_hub()
	await rel(3.6);O.ui.sel_mods=["moon","nitro"];O.ui.open_hub()
	await rel(5.4);O.ui.sel_mods=["moon","nitro","ohk"];O.ui.open_hub()
	await rel(7.6);O.ui.sel_mods=["moon","nitro","ohk","invert"];O.ui.open_hub()
	await rel(9.4);O.ui.sel_mods=["moon","nitro","ohk","invert","x2"];O.ui.open_hub()

func seg8():
	# end card
	M._close_panel();fade(0,1,.35);await sec(.4)
	O.leave("end",true);M._close_panel();M.hud.visible=false;M.root_ui.visible=false
	var sk:Vector2=M.city.places.skytree
	shot(func(t:float): var a:=2.2+t*.1;look(Vector3(sk.x+sin(a)*170,38+t*5,sk.y+cos(a)*170),Vector3(sk.x,92+t*6,sk.y),58))
	var dim:=ColorRect.new();dim.color=Color(0,0,0,0);dim.set_anchors_preset(Control.PRESET_FULL_RECT);layer.add_child(dim);layer.move_child(dim,0)
	create_tween().tween_property(dim,"color:a",.5,.8)
	fade(1,0,.5)
	await sec(.4);title("طوكيو نيون","أونلاين · ببلاش على itch.io",5.2,"center",Color("#ff2e88"),104)
	await sec(1.6);title("ziadgg.itch.io/tokyoneon","ويندوز · لينكس · أندرويد · آيفون · المتصفح",4.2,"lower",Color("#29e7ff"))
	await rel(float(durs[7])-1.0);fade(0,1,.9)
