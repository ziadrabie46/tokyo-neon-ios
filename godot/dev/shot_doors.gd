extends Node
# dev: stands the player at each shop door in the city -> /tmp/d_<kind>_<n>.png
var M
func wait(f:int):
	for i in f: await get_tree().process_frame
func _ready():
	G.story=0;G.money=5000;G.minute=14*60
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();M.touch=false;await wait(20)
	var seen:={}
	for d in M.interiors.doors:
		var k:String=d.kind;seen[k]=seen.get(k,0)+1
		if seen[k]>2: continue
		M.player.position=Vector3(float(d.x),0,float(d.z)+2.2);M.player.yaw=PI;M.player.cam_yaw=0;await wait(25)
		get_viewport().get_texture().get_image().save_png("/tmp/d_%s_%d.png"%[k,seen[k]]);print("door ",k," ",d.x," ",d.z)
	get_tree().quit()
