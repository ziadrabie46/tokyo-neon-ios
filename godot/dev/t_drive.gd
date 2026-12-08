extends Node
var M
func shot(n:String):
	for i in 2: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/d_%s.png"%n);print("shot ",n)
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;Input.parse_input_event(e)
func _ready():
	G.minute=17.5*60;G.story=3
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play()
	# walk forward a bit (fixed 1/24 s steps so the test runs the same on slow machines)
	Engine.max_fps=0
	key(KEY_W,true);key(KEY_SHIFT,true)
	for i in 40: await get_tree().process_frame
	await shot("run");key(KEY_SHIFT,false)
	for i in 10: await get_tree().process_frame
	await shot("walk");key(KEY_W,false)
	var p0:Vector3=M.player.position
	M._spawn_my_car();var c0:Vector3=M.my_car.position;M.player.position=c0+Vector3(2,0,0);M._act_car()
	key(KEY_W,true)
	for i in 90: await get_tree().process_frame
	print("car speed ",M.player.car.speed," moved ",M.player.car.position.distance_to(c0))
	await shot("drive1")
	key(KEY_D,true)
	for i in 20: await get_tree().process_frame
	await shot("turn");key(KEY_D,false)
	for i in 40: await get_tree().process_frame
	await shot("drive2");key(KEY_W,false)
	print("traffic visible ",M.cars.filter(func(c): return c.visible).size()," peds ",M.peds.list.size())
	get_tree().quit()
