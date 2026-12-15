extends Node
# screenshots: camera modes, race HUD + checkpoint ring, speed camera, drift HUD, skid marks
var M
var n:=0
func frames(k:int):
	for i in k: await get_tree().process_frame
func shot(nm:String):
	await frames(3)
	get_viewport().get_texture().get_image().save_png("/tmp/dv_%02d_%s.png"%[n,nm]);n+=1;print("shot ",nm)
func _ready():
	G.minute=19*60+30;G.story=11;G.ch2=10;G.ch4=9;G.money=900000;G.hp=100;G.ver=99;G.daily="x";G.reset_v3()
	G.owned=["kiri","hazer","phoenix"];G.settings.car="phoenix"
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(10)
	G.story=M.missions.story_list().size();G.ch2=M.missions.ch2_list().size();G.ch4=M.missions.ch4_list().size()
	M._spawn_my_car();M.player.enter(M.my_car);M.hud.visible=true
	for v in M.cars:
		if v!=M.my_car: v.position=Vector3(2000,0,2000);v.ai={};v.parked=true
	var c:Vehicle=M.my_car;var P:Player=M.player
	c.position=Vector3(-4.5,0,-300);c.h=0.0;c.rotation.y=0;c.speed=0.0;c.vx=0;c.vz=0;P.cam_yaw=0
	await frames(10)
	P.cam_mode=0;await shot("chase")
	P.cam_mode=1;await frames(8);await shot("far")
	P.cam_mode=2;await frames(8);await shot("hood")
	P.cam_mode=0;P.look_back=true;await frames(8);await shot("lookback");P.look_back=false
	# drift HUD + skid marks (values forced: the renderer is too slow for real physics frames)
	c.speed=20;c.vx=0;c.vz=20;await frames(5)
	for i in 12: M.fx.skid(c.position+Vector3(-1.0+i*.0,0.02,-6.0+i*.9),c.h+.5,.85)
	c.drift_pts=1850.0;c.drift_mult=3.4;c.drifting=true;c.drift_hold=1.0
	await frames(2);await shot("drift_hud")
	c.drift_pts=0.0;c.drift_mult=1.0;c.drifting=false;c.last_drift=2400.0;await frames(3);await shot("drift_bank")
	# race HUD
	c.position=Vector3(-4.5,0,-300);c.h=0;c.rotation.y=0;c.speed=0;c.vx=0;c.vz=0
	M.races.start_race(Races.RACES[0]);await frames(10);await shot("race_hud")
	M.races.stop("",true)
	# speed camera flash
	var cm:Dictionary=M.races.cams[2];c.position=Vector3(cm.pos.x-14,0,cm.pos.z-3.6);c.h=PI*.5;c.rotation.y=PI*.5;c.speed=0;P.cam_yaw=0
	await frames(8)
	c.speed=42;c.vx=42;c.vz=0
	for i in 30:
		await frames(1)
		if M.races.flash_t>.2: break
	await shot("camera_flash")
	print("DRIVE SHOTS DONE");get_tree().quit()
