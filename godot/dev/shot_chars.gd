extends Node
# dev: renders every character mid-animation -> /tmp/chars_<anim>.png
func _ready():
	await get_tree().process_frame
	var w:=Node3D.new();add_child(w)
	var cam:=Camera3D.new();w.add_child(cam);cam.position=Vector3(0,1.3,9);cam.fov=70;cam.current=true
	var l:=DirectionalLight3D.new();w.add_child(l);l.rotation_degrees=Vector3(-40,30,0)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.3,.35,.45);env.environment.ambient_light_color=Color(.6,.6,.7);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;w.add_child(env)
	var ids:=["businessman","sophia","jpman","kana","mrman","father","oldman","andrew","paul","jessica","dude","gordon","peter"]
	var aps:=[]
	for i in ids.size():
		var c:=Chars.make(ids[i]);w.add_child(c);c.position=Vector3(-7.2+i*1.2,0,0)
		c.rotation.y=-0.6
		aps.append(Chars.animate(c))
	for an in ["idle","walk","run","sit"]:
		for ap in aps: ap.play(an);ap.seek(0.35,true)
		for k in 4: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/chars_%s.png"%an)
	get_tree().quit()
