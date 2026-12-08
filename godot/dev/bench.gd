extends Node
func _ready():
	var city:=City.new();add_child(city);city.build_all("high")
	var cam:=Camera3D.new();add_child(cam);cam.current=true;cam.position=Vector3(City.rc(2)+14,2,City.rc(8)+30);cam.look_at(Vector3(City.rc(2)-10,6,City.rc(8)-20))
	var l:=DirectionalLight3D.new();add_child(l);l.rotation_degrees=Vector3(-40,30,0)
	var we:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(.2,.2,.3);env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.3,.3,.35);we.environment=env;add_child(we)
	for k in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/b1.png")
	for m in city.window_mats: m.emission_enabled=false
	for k in 3: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/b2.png")
	get_tree().quit()
