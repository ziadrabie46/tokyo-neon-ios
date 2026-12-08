extends Node
# dev: renders the city from a few views -> /tmp/city_<n>.png   (env MIN = time of day in minutes)
func _ready():
	await get_tree().process_frame
	var t0:=Time.get_ticks_msec()
	var city:=City.new();add_child(city);city.build_all("high");city.spawn_props()
	print("city built ms ",Time.get_ticks_msec()-t0," labels ",city.label_count," props ",city.props.size())
	var sky:=SkyCycle.new();add_child(sky);sky.setup("high",city)
	var cam:=Camera3D.new();add_child(cam);cam.current=true;cam.far=6000;cam.fov=62
	var views:=[[Vector3(-220,140,520),Vector3(0,0,0)],[Vector3(City.rc(2)+14,2,City.rc(8)+30),Vector3(City.rc(2)-10,6,City.rc(8)-20)],[Vector3(City.bc(7),3,City.rc(2)+8),Vector3(City.bc(7)+40,10,City.rc(2)+8)],[Vector3(City.bc(4)-20,2,City.bc(4)+28),Vector3(City.bc(4)+10,4,City.bc(4))],[Vector3(City.bc(6)-90,30,City.bc(4)+90),Vector3(City.bc(6),90,City.bc(4))]]
	var mins:=[int(OS.get_environment("MIN")) if OS.get_environment("MIN")!="" else 1260]
	for m in mins:
		G.minute=m
		for i in views.size():
			cam.position=views[i][0];cam.look_at(views[i][1])
			for k in 3:
				sky.update(.016,cam);await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/city_%d.png"%i)
	get_tree().quit()
