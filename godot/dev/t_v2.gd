extends Node
# full test of the v2 features: weapons + HUD strip, enemies, gun shop + range, interiors, chapter 2, fireworks, train, explosion
var M
var n:=0
func shot(nm:String):
	for i in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/v2_%02d_%s.png"%[n,nm]);n+=1;print("shot ",nm)
func frames(k:int):
	for i in k: await get_tree().process_frame
func _ready():
	G.minute=20*60;G.story=11;G.ch2=0;G.money=200000;G.wp={"own":{},"sl":["",""],"cur":0};G.hp=100
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(4)
	print("places guns ",M.city.places.get("guns")," hospital ",M.city.places.get("hospital"))
	# weapons
	M.weapons.give("pistol");M.weapons.give("rifle");G.wp.cur=2;await frames(6)
	M.player.cam_yaw=PI*.8;await frames(4)
	await shot("rifle_hold")
	M.IN.aim=true;M.aim_toggle=true;await frames(8)
	await shot("rifle_aim")
	# enemies nearby, shoot them
	var p:Vector3=M.player.position
	for i in 3: M.weapons.spawn_thug(p.x+6+i*2,p.z-10,"pistol",{"alert":true})
	await frames(10)
	var cam:Camera3D=M.cam
	for k in 30:
		var e=null
		for q in M.weapons.enemies:
			if not q.dead: e=q;break
		if e==null: break
		M.player.cam_yaw=atan2(M.player.position.x-float(e.x),M.player.position.z-float(e.z));M.player.cam_pitch=-.05
		await frames(3)
		M.weapons.cd=0;M.weapons.shoot()
		await frames(2)
	print("enemies alive ",M.weapons.alive()," hp ",G.hp," stars ",M.missions.stars)
	await shot("fight")
	M.aim_toggle=false
	# range mission
	M.interiors.enter("guns");await frames(3)
	var L:Array=M.missions.wm_list();var d:Dictionary=L[0];d["wm"]=0;M.missions.start(d,false)
	M.player.position=Vector3(M.interiors.inside.ox+0.0,0,M.interiors.inside.oz+1.3);M.player.cam_yaw=0;M.player.cam_pitch=-.02;M.aim_toggle=true
	for k in 120:
		await frames(1)
		for r in M.weapons.targets:
			if r.on and r.k>.9:
				M.player.cam_yaw=atan2(M.player.position.x-float(r.x),M.player.position.z-float(r.z));await frames(2);M.weapons.cd=0;M.weapons.shoot();break
		if not M.missions.active(): break
	print("range done? active=",M.missions.active()," wm=",G.wm)
	await shot("range")
	M.aim_toggle=false;M.interiors.leave(true);await frames(3)
	if M.in_dialog: M.in_dialog=false;M.dlg_panel.visible=false
	# fireworks + train
	var fp:Vector2=M.city.places.ferris;M.player.position=Vector3(fp.x-60,0,fp.y+10);M.player.cam_yaw=PI/2;M.player.cam_pitch=-.45;M.player.cam_free_t=99
	M.fireworks_show(Vector3(fp.x,0,fp.y),20);await frames(40);await shot("fireworks")
	var tz:float=M.trains.trains[0].g.position.z;M.player.position=Vector3(City.RAILX+22,0,tz-20);M.player.cam_yaw=-PI/2+.4;M.player.cam_pitch=-.3;M.player.cam_free_t=99;await frames(8);await shot("train")
	# drift smoke + explosion
	M._spawn_my_car();M.player.position=M.my_car.position;M._act_car();M.player.car.speed=20;M.player.car.vx=sin(M.player.car.h)*20;M.player.car.vz=cos(M.player.car.h)*20
	M.tbtn["hb"]=true
	for k in 25: M.IN.steer=1.0;await frames(1)
	await shot("drift");M.tbtn["hb"]=false
	var v:Vehicle=null
	for c in M.cars:
		if c!=M.player.car and c.visible and c.position.distance_to(M.player.position)<60: v=c;break
	if v==null: v=M.cars[0]
	M.player.cam_free_t=0
	M._explode(v);M.player.cam_free_t=0;await frames(6);await shot("explosion")
	print("hp after ",G.hp)
	get_tree().quit()
