extends Node
# dev: walks into every shop, triggers every spot (menus, buying, sitting, sleeping), leaves. Prints errors via the engine log.
var M
func wait(f:int):
	for i in f: await get_tree().process_frame
func _ready():
	G.story=0;G.money=500000;G.minute=14*60;G.hp=40
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();M.touch=false;await wait(20)
	var bad:=0
	for k in M.interiors.rooms.keys():
		M.interiors.enter(k);await wait(10)
		var R:Dictionary=M.interiors.rooms[k]
		for sp in R.spots:
			if str(sp.txt)=="اخرج": continue
			M.player.position=Vector3(float(sp.x),0,float(sp.z));await wait(4)
			print("spot ",k," ",sp.txt)
			sp.fn.call();await wait(8)
			if M.panel_box!=null:
				# press the first buy button if any
				for b in M.panel_box.find_children("*","Button",true,false):
					if not (b as Button).disabled: (b as Button).pressed.emit();await wait(3);break
				M._close_panel();await wait(3)
			if M.player.seat!=null: M.player.stand() if M.player.has_method("stand") else null;await wait(3)
		# walk around: no NaN / stuck in walls
		for i in 40:
			M.player.position+=Vector3(randf_range(-1,1),0,randf_range(-1,1));M.interiors.solid(M.player.position.x,M.player.position.z,.4);await wait(1)
		M.interiors.leave();await wait(5)
		print("room ok ",k," hp ",G.hp," money ",G.money)
	get_tree().quit()
