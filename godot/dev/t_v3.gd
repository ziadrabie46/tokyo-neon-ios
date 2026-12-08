extends Node
# close-up checks: gun in hands (low + aiming), fireworks, train, drift smoke, explosion, enemy with gun
var M
func shot(nm:String):
	for i in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/v3_%s.png"%nm);print("shot ",nm)
func frames(k:int):
	for i in k: await get_tree().process_frame
func look(p:Vector3,t:Vector3):
	M.cam.global_position=p;M.cam.look_at(t)
func _ready():
	G.minute=21*60;G.story=11;G.money=50000;G.wp={"own":{},"sl":["",""],"cur":0}
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(4)
	var P=M.player
	M.weapons.give("rifle");M.weapons.give("pistol");G.wp.cur=2;await frames(4)
	P.cam_lock=true
	var pp:Vector3=P.position;var f:=Vector3(sin(P.yaw),0,cos(P.yaw));var r:=Vector3(f.z,0,-f.x)
	look(pp+r*2.2+f*1.2+Vector3(0,1.5,0),pp+Vector3(0,1.2,0));await frames(4);await shot("hold_rifle")
	M.aim_toggle=true;M.weapons.dbg_dir=Vector3(sin(P.yaw),.05,cos(P.yaw));await frames(6)
	pp=P.position;f=Vector3(sin(P.yaw),0,cos(P.yaw));r=Vector3(f.z,0,-f.x)
	look(pp+r*2.2+f*1.0+Vector3(0,1.6,0),pp+Vector3(0,1.4,0)+f*.4);await frames(4);await shot("aim_rifle")
	G.wp.cur=1;await frames(6);look(pp+r*1.8+f*1.2+Vector3(0,1.6,0),pp+Vector3(0,1.4,0)+f*.4);await frames(3);await shot("aim_pistol")
	M.weapons.dbg_dir=Vector3.ZERO
	M.aim_toggle=false
	var e:Dictionary=M.weapons.spawn_thug(pp.x+f.x*8,pp.z+f.z*8,"smg",{"alert":true});await frames(8)
	look(Vector3(e.x,1.5,e.z)+r*2.5+Vector3(0,.2,0),Vector3(e.x,1.3,e.z));await frames(3);await shot("enemy")
	M.weapons.clear_enemies()
	# train
	var t:Node3D=M.trains.trains[0].g
	for k in 3:
		look(Vector3(City.RAILX+16,26,t.position.z+40),t.position+Vector3(0,0,-20));await frames(1)
	await shot("train")
	# fireworks
	var fp:Vector2=M.city.places.ferris
	M.fireworks_show(Vector3(fp.x,0,fp.y),30)
	for k in 30:
		look(Vector3(fp.x-120,20,fp.y+40),Vector3(fp.x,70,fp.y));await frames(1)
	await shot("fireworks")
	# drift smoke
	P.cam_lock=false;M._spawn_my_car();P.position=M.my_car.position;M._act_car();await frames(2)
	var c:Vehicle=P.car;c.vx=sin(c.h)*18;c.vz=cos(c.h)*18;M.tbtn["hb"]=true
	for k in 20:
		Input.action_press("ui_right");M.IN.steer=1.0;c.slip=9.0;M._effects(.05);await frames(1)
	M.tbtn["hb"]=false;P.cam_lock=true
	var cf:=Vector3(sin(c.h),0,cos(c.h));look(c.position-cf*9+Vector3(4,3,0),c.position);await frames(2);await shot("drift")
	# explosion of a nearby traffic car
	var v:Vehicle=null
	for q in M.cars:
		if q!=c and q.position.distance_to(c.position)<200: v=q;break
	M._explode(v);for k in 4: look(v.position+Vector3(10,5,10),v.position);await frames(1)
	await shot("explosion")
	for k in 40: await frames(1)
	look(v.position+Vector3(8,4,8),v.position);await frames(2);await shot("burnt")
	get_tree().quit()
