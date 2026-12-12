extends Node
# dev: screenshots every interior from the door and from inside -> /tmp/i_<kind>_<n>.png
var M
func wait(f:int):
	for i in f: await get_tree().process_frame
func shot(n:String):
	await wait(3)
	get_viewport().get_texture().get_image().save_png("/tmp/i_%s.png"%n);print("shot ",n)
func _ready():
	G.story=0;G.money=50000;G.minute=14*60
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();M.touch=false;await wait(20)
	for k in ["konbini","ramen","flower","cafe","museum","home","guns"]:
		if not M.interiors.rooms.has(k): continue
		M.interiors.enter(k);await wait(6)
		var R:Dictionary=M.interiors.rooms[k]
		await shot(k+"_a")
		M.player.position=Vector3(float(R.ox),0,float(R.oz));M.player.cam_yaw=PI*.5;await wait(8);await shot(k+"_b")
		M.player.position=Vector3(float(R.ox)-float(R.w)/2+1.5,0,float(R.oz)-float(R.d)/2+1.8);M.player.cam_yaw=0;await wait(8);await shot(k+"_c")
		M.interiors.leave();await wait(3)
	get_tree().quit()
