extends Node
# dev: perf + look benchmark. Prints draw calls / objects / primitives at fixed viewpoints and saves screenshots.
# env Q=high|mid|low, TAG=name, MIN=minute of day
var M
var tag:="a"
func frames(k:int):
	for i in k: await get_tree().process_frame
func info(nm:String):
	await frames(4)
	var dc:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var ob:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var pr:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vm:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	print("PERF %-10s draws %5d  objs %5d  tris %8d  vram %dMB"%[nm,dc,ob,pr,vm/1048576])
	get_viewport().get_texture().get_image().save_png("/tmp/pf_%s_%s.png"%[tag,nm])

func _ready():
	var q:=OS.get_environment("Q") if OS.get_environment("Q")!="" else "high"
	tag=OS.get_environment("TAG") if OS.get_environment("TAG")!="" else q
	G.settings.quality=q;G.settings.set=1
	G.minute=int(OS.get_environment("MIN")) if OS.get_environment("MIN")!="" else 21*60
	G.story=11;G.ch2=10;G.ver=3;G.daily=Time.get_date_string_from_system()
	var t0:=Time.get_ticks_msec()
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	print("PERF build ms ",Time.get_ticks_msec()-t0)
	M._play();await frames(30)
	M._close_panel()
	var n:=0
	for nd in M.find_children("*","Light3D",true,false): n+=1
	print("PERF lights ",n,"  nodes ",M.get_tree().get_node_count())
	var P=M.player
	# 1 home street (on foot)
	P.cam_pitch=-.12;await frames(20);await info("home")
	# 2 shibuya-ish crossing
	var cr:=Vector3(City.rc(4)+2,0,City.rc(4)+2);P.position=cr;P.cam_yaw=.8;await frames(25);await info("cross")
	# 3 in a car on a main road
	M._spawn_my_car();M.my_car.position=Vector3(-4.5,0,300);M.my_car.h=PI;M.my_car.rotation.y=PI;P.position=M.my_car.position;M._act_car()
	P.cam_yaw=0;await frames(30);await info("car")
	# 4 high view over the city
	M.player.car=null if false else M.player.car
	var cam:Camera3D=get_viewport().get_camera_3d()
	P.set_process(false);P.set_physics_process(false)
	cam.global_position=Vector3(-160,110,420);cam.look_at(Vector3(0,0,0));await frames(10);await info("aerial")
	cam.global_position=Vector3(M.city.places.tower.x+40,3,M.city.places.tower.y+50);cam.look_at(Vector3(M.city.places.tower.x,40,M.city.places.tower.y));await frames(10);await info("tower")
	get_tree().quit()
