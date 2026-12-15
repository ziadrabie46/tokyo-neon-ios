extends Node
# dev: driving model test. Accelerate through the gears, brake, reverse, power-slide / handbrake drift, camera modes, off-road, headlights.
var M
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;Input.parse_input_event(e)
func fr(n:int):
	for i in n: await get_tree().process_frame
func shot(n:String):
	await fr(2);get_viewport().get_texture().get_image().save_png("/tmp/dr_%s.png"%n);print("shot ",n)
func tel(tag:String):
	var c:Vehicle=M.player.car
	print("%s v=%.1f gear=%d rpm=%.2f slip=%.2f ang=%.1f loose=%.2f drift=%s pts=%d x%.1f surf=%d"%[tag,c.speed,c.gear,c.rpm,c.slip,rad_to_deg(c.slip_ang),c.loose,c.drifting,int(c.drift_pts),c.drift_mult,c.surf])
func _ready():
	G.minute=17.5*60;G.story=3;G.money=99999
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();M.touch=false
	Engine.time_scale=1.0
	# a rwd muscle car on an open road
	M.give_vehicle_at("phoenix",Vector3(City.rc(5)+3.6,0,City.rc(2)+10));var v:Vehicle=M.cars.back()
	M.player.position=v.position+Vector3(2,0,0);M._act_car();await fr(3)
	v.h=0.0;v.vx=0;v.vz=0;v.position=Vector3(City.rc(5)+3.6,0,City.rc(1)+10)
	print("car ",v.key," drv ",v.drv," stab ",v.stab)
	# 1) full throttle through the gears
	key(KEY_W,true);var lastg:=0
	for i in 160:
		await fr(1)
		if v.gear!=lastg: lastg=v.gear;tel("t=%d gear change"%i)
		if i==100: await shot("accel")
	tel("accel end")
	# 2) brake to a stop then reverse
	key(KEY_W,false);key(KEY_S,true);await fr(70);tel("braked");await fr(50);tel("reverse");key(KEY_S,false)
	# 3) drift: fast, then steer + handbrake
	v.h=0.0;v.vx=0;v.vz=0;v.position=Vector3(City.rc(5)+3.6,0,City.rc(0)+14)
	key(KEY_W,true);await fr(120);tel("fast")
	key(KEY_D,true);key(KEY_SPACE,true)
	for i in 6: await fr(8);tel("drift%d"%i)
	await shot("drift");key(KEY_SPACE,false);await fr(30);tel("after hb");key(KEY_D,false);await fr(30);tel("straight")
	key(KEY_W,false);await fr(60)
	# 4) power slide without handbrake (rwd, throttle + steer at speed)
	v.h=0.0;v.vx=0;v.vz=0;v.position=Vector3(City.rc(5)+3.6,0,City.rc(0)+14)
	key(KEY_W,true);await fr(100);key(KEY_A,true)
	for i in 5: await fr(10);tel("pwr%d"%i)
	key(KEY_A,false);key(KEY_W,false);await fr(40)
	# 5) cameras
	for m in 3:
		M._cycle_cam();await fr(20);await shot("cam%d"%M.player.cam_mode)
	M.player.cam_mode=0
	# 6) off road: the park
	v.position=Vector3(City.bc(4),0,City.bc(4)+30);v.h=PI;v.vx=0;v.vz=0;key(KEY_W,true);await fr(90);tel("park grass");key(KEY_W,false)
	# 7) lights
	M._lights();await fr(5);print("headlights ",v.hl_on)
	print("done skid_i ",M.fx.skid_i)
	get_tree().quit()
