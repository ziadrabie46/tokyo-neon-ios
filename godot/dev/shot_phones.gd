extends Node
# phone-size layout check: run with TN_TOUCH=1 TN_CSSH=<h> at <w>x<h>, env TAG=<name>. Saves /tmp/ph_<TAG>_NN_name.png
var M
var n:=0
var tag:=""
func frames(k:int):
	for i in k: await get_tree().process_frame
func shot(nm:String):
	await frames(4)
	get_viewport().get_texture().get_image().save_png("/tmp/ph_%s_%02d_%s.png"%[tag,n,nm]);n+=1
func park(c:Vehicle,p:Vector2,h:=0.0):
	c.position=Vector3(p.x,0,p.y);c.h=h;c.rotation.y=h;c.speed=0;c.vx=0;c.vz=0
func _ready():
	tag=OS.get_environment("TAG")
	G.minute=17*60+40;G.story=11;G.ch2=10;G.ch4=9;G.ch5=0;G.money=420000;G.hp=100;G.ver=99;G.daily="x";G.reset_v3()
	G.owned=["kiri","hazer"];G.settings.car="hazer";G.tune["hazer"]={"eng":1,"nitro":true,"neon":"","paint":"","tyre":0,"brk":0,"susp":0}
	G.wp={"own":{},"sl":["",""],"cur":0}
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(20)
	G.story=M.missions.story_list().size();G.ch2=M.missions.ch2_list().size();G.ch4=M.missions.ch4_list().size();G.ch5=0
	M.weapons.give("pistol");M.weapons.give("smg");G.wp.cur=1
	for v in M.cars: v.position=Vector3(2000,0,2000);v.ai={};v.parked=true
	print("viewport ",get_viewport().get_visible_rect().size)
	# 1 foot, car next to me -> white action button
	M._spawn_my_car();await frames(12);await shot("foot_gun_car")
	# 2 car (wheel)
	M.player.enter(M.my_car);M.my_car.apply_tune(G.tune["hazer"]);var c:Vehicle=M.my_car
	park(c,Vector2(-4.5,-300));await frames(15);await shot("car_wheel")
	# 3 car + mission HUD (race) + drift label
	M.races.start_race(Races.RACES[0]);c.drift_pts=900.0;c.drift_mult=2.5;c.drifting=true;c.drift_hold=1.0;await frames(6);await shot("car_race_hud")
	c.drift_pts=0.0;c.drifting=false;M.races.stop("",true)
	# 4 car at garage -> second action pill
	park(c,M.extras.garage_p+Vector2(0,4));await frames(10);await shot("car_garage_act")
	# 5 arrows + stick styles
	G.settings.tsteer="arrows";M.touch_ui.reload_settings();park(c,Vector2(-4.5,-300));await frames(8);await shot("car_arrows")
	G.settings.tsteer="stick";M.touch_ui.reload_settings();await frames(6);await shot("car_stick")
	G.settings.tsteer="wheel";M.touch_ui.reload_settings()
	# 6 plane
	M.player.exit_car();await frames(4)
	var pl:Vehicle=Vehicle.new();M.world.add_child(pl);pl.setup("plane",M.city);M.cars.append(pl);pl.position=Vector3(-4.5,0,-250);M.player.enter(pl);await frames(12);await shot("plane")
	M.player.exit_car();await frames(4)
	# 7 dialog with the friend
	M._place_friend();await frames(2);M.player.position=M.friend.position+Vector3(1.6,0,0);await frames(4)
	G.story=3;M._place_friend();await frames(2);M.player.position=M.friend.position+Vector3(1.6,0,0);await frames(4)
	M._action();await frames(25);await shot("dialog")
	while M.in_dialog: M._dlg_next();await frames(2)
	if M.missions.active(): M.missions.stop() if M.missions.has_method("stop") else null
	G.story=M.missions.story_list().size()
	# 8 panels
	M.extras.open_phone();await frames(4);await shot("phone");M._close_panel();await frames(2)
	M._open_settings();await frames(4);await shot("settings");M._close_panel();await frames(2)
	M.races.open_menu();await frames(4);await shot("races");M._close_panel();await frames(2)
	M.extras.open_news();await frames(4);await shot("news");M._close_panel();await frames(2)
	M._toggle_pause();await frames(4);await shot("pause");M._toggle_pause();await frames(2)
	M._toggle_map();await frames(4);await shot("map");M._toggle_map();await frames(2)
	M._open_dealer();await frames(4);await shot("dealer");M._close_panel();await frames(2)
	M._open_help();await frames(4);await shot("help");M._close_panel();await frames(2)
	print("PHONE SHOTS DONE ",tag);get_tree().quit()
