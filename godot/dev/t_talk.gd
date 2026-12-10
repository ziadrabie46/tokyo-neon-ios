extends Node
# dev: voice-over + lip sync check. Talks to the friend, prints voice state + jaw opening, saves close-ups.
var M
func frames(k:int):
	for i in k: await get_tree().process_frame
func _ready():
	G.minute=13*60;G.story=0;G.ver=3;G.daily=Time.get_date_string_from_system()
	if OS.get_environment("CH")!="": G.char_id=OS.get_environment("CH")
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(5);M._close_panel();M._place_friend();await frames(2)
	M.player.position=M.friend.position+Vector3(1.6,0,0);await frames(4)
	M._action();await frames(3)
	print("voice key ",M.vo_key," len ",M.vo_len," playing ",M.vo.playing," env ",M.vo_env.size())
	var cam:Camera3D=get_viewport().get_camera_3d()
	var mx:=0.0
	for i in 40:
		await frames(1)
		var jm=M._jaw_of(M.talker)
		if jm: mx=maxf(mx,jm.cur)
		if i%10==5:
			# close-up of the talker's face
			var hpos:Vector3=M.talker.global_position+Vector3(0,1.62,0)
			var fwd:=Vector3(sin(M.talker.rotation.y),0,cos(M.talker.rotation.y))
			M.player.cam_lock=true;cam.global_position=hpos+fwd*.7+Vector3(0,.02,0);cam.look_at(hpos);cam.fov=30
			await frames(1)
			get_viewport().get_texture().get_image().save_png("/tmp/tk_%02d.png"%i)
			print("t ",M.dlg_t," line ",M.dlg_i," jaw ",jm.cur if jm else -1," open ",jm.open if jm else -1," pos ",M.vo.get_playback_position()," jawbone ",jm.jaw if jm else -2)
	print("max jaw ",mx)
	M.skip_b.pressed.emit();await frames(3)
	print("after skip playing ",M.vo.playing," dialog ",M.in_dialog)
	get_tree().quit()
