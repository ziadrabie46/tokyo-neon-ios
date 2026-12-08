extends Node
var M
func shot(n:String):
	for i in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/x_%s.png"%n)
func _ready():
	G.minute=21*60
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();M.player.position=M.my_car.position+Vector3(2,0,0);M._act_car()
	for i in 10: await get_tree().process_frame
	await shot("a")
	M.sky.env.ssr_enabled=false;await shot("nossr")
	M.sky.env.ssao_enabled=false;await shot("nossao")
	M.sky.sun.shadow_enabled=false;await shot("noshadow")
	get_tree().quit()
