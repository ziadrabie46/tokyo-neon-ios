extends Node
# dev: plays the game automatically and saves screenshots /tmp/g_*.png
var M
func shot(n:String):
	await get_tree().process_frame;await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/g_%s.png"%n);print("shot ",n)
func wait(f:int):
	for i in f: await get_tree().process_frame
func _ready():
	G.story=0;G.money=5000;G.minute=20.5*60
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	await wait(5);await shot("menu")
	M._play();M.touch=false
	await wait(20);await shot("home")
	# walk to friend
	var f:Vector3=M.friend.position
	M.player.position=f+Vector3(1.5,0,1.5);await wait(10)
	print("near ",M.near_action);M._action();await wait(3);await shot("dialog")
	for i in 6: M._dlg_next()
	await wait(5);print("mission ",M.missions.cur.get("kind",""),"  obj ",M.missions.objective())
	# get in my car and drive
	M.player.position=M.my_car.position+Vector3(2,0,0);M._act_car();await wait(3);print("in car ",M.player.car!=null)
	var t0:=Time.get_ticks_msec()
	for i in 120:
		M.IN.my=1.0;M.IN.mx=0.0;await get_tree().process_frame
	print("speed ",M.player.car.speed if M.player.car else -1," fps-ish ",120000.0/(Time.get_ticks_msec()-t0))
	await shot("drive")
	G.minute=13*60;await wait(4);await shot("day")
	M.sky.set_weather("rain");M.sky.rain_amt=1.0;await wait(30);await shot("rain")
	M.bigmap=true;await wait(2);await shot("map");M.bigmap=false
	M._open_chars();await wait(3);await shot("chars");M.panel_box.queue_free();M.panel_box=null
	M._act_car();await wait(3);print("out ",M.player.car==null)
	get_tree().quit()
