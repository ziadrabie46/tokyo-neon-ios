extends Node
# dev: talk to the friend for story mission N and press the skip button, for each story mission
var M
func frames(k:int):
	for i in k: await get_tree().process_frame
func _ready():
	G.minute=20*60;G.story=int(OS.get_environment("S")) if OS.get_environment("S")!="" else 2;G.ver=3;G.daily=Time.get_date_string_from_system()
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(5);M._close_panel()
	var last:=int(OS.get_environment("E")) if OS.get_environment("E")!="" else G.story
	for s in range(G.story,last+1):
		G.story=s;M.missions.stop() if M.missions.active() and M.missions.has_method("stop") else null
		M._place_friend();await frames(2)
		if M.player.car: M._act_car();await frames(2)
		M.player.position=M.friend.position+Vector3(1.6,0,0);await frames(4)
		print("story ",s," near ",M.near_action)
		M._action();await frames(10)
		print("  in dialog ",M.in_dialog," cut ",M.cut_on)
		get_viewport().get_texture().get_image().save_png("/tmp/sk_%d_a.png"%s)
		var c:Vector2=M.skip_b.get_global_rect().get_center()
		if OS.get_environment("TN_TOUCH")=="1":
			var e:=InputEventScreenTouch.new();e.index=0;e.position=c;e.pressed=true;Input.parse_input_event(e);await frames(3)
			var e2:=InputEventScreenTouch.new();e2.index=0;e2.position=c;e2.pressed=false;Input.parse_input_event(e2)
		else:
			var m:=InputEventMouseButton.new();m.button_index=MOUSE_BUTTON_LEFT;m.position=c;m.global_position=c;m.pressed=true;Input.parse_input_event(m);await frames(3)
			var m2:=InputEventMouseButton.new();m2.button_index=MOUSE_BUTTON_LEFT;m2.position=c;m2.global_position=c;m2.pressed=false;Input.parse_input_event(m2)
		await frames(30)
		print("  after skip: dialog ",M.in_dialog," mission ",M.missions.active()," kind ",M.missions.cur.get("kind","")," obj ",M.missions.objective())
		get_viewport().get_texture().get_image().save_png("/tmp/sk_%d_b.png"%s)
		await frames(60)
		print("  still alive, fps ",Engine.get_frames_per_second())
	get_tree().quit()
