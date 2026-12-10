extends Node
# test of the big update: phone, garage (tuning/nitro/neon/paint), taxi + delivery, cats, properties, achievements,
# radio, photo mode, daily reward, chapter 4.
var M
var n:=0
var T:="d"
func shot(nm:String):
	for i in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/v3%s_%02d_%s.png"%[T,n,nm]);n+=1;print("shot ",nm)
func frames(k:int):
	for i in k: await get_tree().process_frame
func ok(c:bool,what:String): print(("PASS " if c else "FAIL ")+what)

func _ready():
	if OS.get_environment("TN_TOUCH")=="1": T="t"
	G.minute=21*60;G.story=11;G.ch2=10;G.ch4=0;G.money=900000;G.wp={"own":{},"sl":["",""],"cur":0};G.hp=100;G.ver=0;G.daily="";G.reset_v3()
	G.owned=["kiri","hazer"];G.settings.car="hazer"
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(6)
	ok(G.daily!="","daily reward given (streak %d, money %d)"%[G.streak,G.money])
	await frames(50)
	await shot("news")
	M._close_panel();await frames(3)
	# phone
	M.extras.open_phone();await frames(3);await shot("phone")
	M._close_panel();await frames(2)
	# garage: drive my car there
	M._spawn_my_car();var gp:Vector2=M.extras.garage_p
	M.my_car.position=Vector3(gp.x,0,gp.y);M.player.position=M.my_car.position;M._act_car();await frames(4)
	ok(M.near_action=="garage","near garage in car: "+M.near_action)
	M._action();await frames(3);await shot("garage")
	var T2:Dictionary=M.extras.tune_of("hazer");T2.eng=3;T2.nitro=true;T2.neon="#ff2e88";T2.paint="#1f5fd6"
	M.extras._tuned(M.my_car,T2,true);await frames(4)
	M._close_panel();await frames(2)
	ok(M.player.car==M.my_car and bool(M.my_car.tune.get("nitro",false)),"car rebuilt with tune, player inside")
	# show the tuned car
	M.player.cam_yaw=2.4;M.player.cam_pitch=-.25;await frames(20);await shot("tuned_car")
	# nitro run on an open road
	var car:Vehicle=M.my_car;car.position=Vector3(-4.5,0,330);car.h=PI;car.rotation.y=PI;M.player.cam_yaw=0
	M.joy_id=99;M.joy_vec=Vector2(0,-1)
	for i in 40: await frames(1)
	var v0:float=car.speed
	M.tbtn["nitro"]=true
	for i in 40: await frames(1)
	await shot("nitro")
	M.tbtn["nitro"]=false
	ok(car.speed>v0 and G.stat.nitro>0,"nitro boost %.1f -> %.1f m/s, nitro left %.2f"%[v0,car.speed,car.nitro])
	M.joy_id=-1;M.joy_vec=Vector2.ZERO
	# radio
	M.extras.radio_next();await frames(10)
	ok(M.extras.radio.playing,"radio playing station "+str(G.radio))
	M.extras.radio_next();await frames(3);M.extras.radio_next();await frames(3)
	ok(M.extras.radio.playing and str(M.extras.radio.stream.resource_path).ends_with("cairo.ogg"),"radio station 3 = cairo")
	await shot("radio")
	# taxi shift
	car.speed=0;car.vx=0;car.vz=0
	M.extras.start_gig("taxi");await frames(3)
	ok(M.extras.busy() and M.extras.gig.has("ped"),"taxi gig started, passenger waiting")
	var a:Vector2=M.extras.gig.p
	car.position=Vector3(a.x+3,0,a.y);M.player.cam_yaw=PI*.5;await frames(10);await shot("taxi_pickup")
	await frames(10)
	ok(int(M.extras.gig.stage)==1,"passenger picked up")
	var b:Vector2=M.extras.gig.p;car.position=Vector3(b.x+2,0,b.y);var m0:int=G.money;await frames(10)
	ok(G.money>m0 and int(G.stat.taxi)==1,"taxi fare paid +%d"%(G.money-m0))
	await shot("taxi_paid")
	M.extras.stop_gig();await frames(2)
	# delivery on foot -> scooter given
	M.player.exit_car();await frames(2)
	M.extras.start_gig("deliv");await frames(3)
	ok(M.player.car!=null and M.player.car.key=="scooter","scooter given for delivery")
	var dp:Vector2=M.extras.gig.p;M.player.car.position=Vector3(dp.x,0,dp.y);M.player.car.speed=0;await frames(6)
	var dq:Vector2=M.extras.gig.p;M.player.car.position=Vector3(dq.x,0,dq.y);m0=G.money;await frames(6)
	ok(G.money>m0 and int(G.stat.deliv)==1,"delivery paid +%d"%(G.money-m0))
	M.extras.stop_gig();M.player.exit_car();await frames(2)
	# cats
	var c0:Dictionary=M.extras.cats[0];var cp:Vector2=c0.p
	M.player.position=Vector3(cp.x+2.2,0,cp.y);M.player.cam_yaw=PI/2;M.player.cam_pitch=-.3;M.player.cam_dist=3.2;await frames(8);await shot("cat")
	M.player.position=Vector3(cp.x,0,cp.y);await frames(4)
	ok(G.cats.size()==1,"lucky cat collected")
	await frames(40);await shot("ach_toast")
	ok(G.ach.has("cat1") and G.ach.has("taxi1") and G.ach.has("deliv1") and G.ach.has("tune1") and G.ach.has("radio") and G.ach.has("nitro"),"achievements: "+str(G.ach))
	# property
	var pp:Vector2=M.extras.prop_pos["apt"];M.player.position=Vector3(pp.x+1.5,0,pp.y+1.5);await frames(6)
	ok(M.near_action=="prop:apt","near property: "+M.near_action)
	M.player.cam_yaw=PI*.25;await frames(10);await shot("prop_sign")
	M._action();await frames(3);await shot("prop_panel")
	M.extras.open_prop("apt");await frames(2)
	G.add_money(-0);var mm:int=G.money
	# press the buy button directly
	for bt in M.panel_box.find_children("*","Button",true,false):
		if (bt as Button).text=="اشتري": (bt as Button).pressed.emit();break
	await frames(3)
	ok(G.props.has("apt") and G.money==mm-60000,"property bought")
	G.day+=1;await frames(70)
	ok(G.money>mm-60000,"daily property income paid")
	# lists
	M.extras.open_ach();await frames(3);await shot("ach_list")
	M.extras.open_stats();await frames(3);await shot("stats")
	M._close_panel();await frames(2)
	# map with new icons
	M.wpt=null;M._toggle_map();M._bm_zoom(.5);await frames(3);await shot("bigmap");M._toggle_map()
	# photo mode
	M.extras.photo_mode(true);await frames(4)
	M.extras.ph_f=3;(M.extras.ph_filter.material as ShaderMaterial).set_shader_parameter("mode",3);M.extras.ph_filter.visible=true
	M.extras.ph_cam.yaw=1.2;M.extras.ph_cam.dist=4.0;await frames(4);await shot("photo_neon")
	M.extras._snap();await frames(8)
	ok(int(G.stat.photos)==1,"photo saved")
	M.extras.photo_mode(false);await frames(3)
	ok(not M.paused,"photo mode closed")
	# chapter 4
	M._place_friend();await frames(2)
	M.player.position=M.friend.position+Vector3(1.5,0,0);await frames(4)
	ok(M.near_action=="ch4","near friend for chapter 4: "+M.near_action)
	M._action();await frames(30);await shot("ch4_dialog")
	M.dlg_i=99;M._dlg_next();await frames(4)
	ok(M.missions.active() and M.missions.cur.get("ch4",-1)==0,"chapter 4 mission 1 started: "+str(M.missions.cur.get("title","")))
	await shot("ch4_hud")
	M.missions.done_now();await frames(4)
	ok(G.ch4==1,"chapter 4 progress saved")
	if M.in_dialog: M.dlg_i=99;M._dlg_next()
	# play every ch4 mission's make() once
	for d in M.missions.ch4_list(): var mk:Dictionary=(d.make as Callable).call();print("ch4 ",d.t," -> ",mk.kind)
	# touch / car HUD with nitro + radio buttons
	M.player.position=M.my_car.position+Vector3(2,0,0);M._act_car();await frames(10);await shot("car_hud")
	print("money ",G.money," ach ",G.ach.size())
	get_tree().quit()
