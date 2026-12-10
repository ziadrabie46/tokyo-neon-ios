extends Node
# dev: paint + neon on a few cars
var M
func _ready():
	G.minute=21*60;G.story=11
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();for i in 4: await get_tree().process_frame
	var hm:Vector2=M.city.places.home;var base:=Vector3(hm.x+8,0,hm.y-14)
	var L:=[["hazer",{"paint":"#1f5fd6"}],["kiri",{"paint":"#f0c419","neon":"#29e7ff"}],["phoenix",{"paint":"#c8102e"}],["milano",{"paint":"#7a2fd0","neon":"#ff2e88"}]]
	for i in L.size():
		var v:=Vehicle.new();M.world.add_child(v);v.setup(L[i][0],M.city);v.position=base+Vector3(i*5.5-8,0,0);v.h=PI/2;v.rotation.y=v.h;v.parked=true;M.cars.append(v);v.apply_tune(L[i][1])
	M.player.position=base+Vector3(0,0,9);M.player.cam_yaw=0;M.player.cam_pitch=-.2;M.player.cam_dist=9
	var cat:Node3D=M.extras._cat_mesh();M.world.add_child(cat);cat.position=base+Vector3(1.6,0,4.2);cat.scale=Vector3.ONE*1.0;cat.rotation.y=.3
	for i in 30: await get_tree().process_frame
	M.player.cam_yaw=0.0;M.player.cam_pitch=-.25;M.player.position=base+Vector3(0,0,6)
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/paint.png");get_tree().quit()
