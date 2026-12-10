extends Node
# dev: jaw closed vs open close-ups for lojeh (sophia) and zigoon (businessman) and a mixamo char (head nod)
func _ready():
	var we:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(.25,.25,.3);env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.6,.6,.65);we.environment=env;add_child(we)
	var l:=DirectionalLight3D.new();l.rotation_degrees=Vector3(-30,20,0);add_child(l)
	var cam:=Camera3D.new();add_child(cam);cam.current=true;cam.fov=22 if OS.get_environment("ONE")=="" else 13
	var i:=0
	for id in (["sophia"] if OS.get_environment("ONE")!="" else ["sophia","businessman","jpman"]):
		var c:=Chars.make(id);add_child(c);var ap:=Chars.animate(c);ap.play("idle")
		c.position=Vector3(i*10,0,0);var m:=JawMod.new();Chars.skel_of(c).add_child(m)
		var h:float=1.75*.92-(.07 if OS.get_environment("ONE")!="" else 0.0)
		cam.global_position=c.position+Vector3(0,h,.9);cam.look_at(c.position+Vector3(0,h-.02,0))
		for o in [0.0,.5,1.0]:
			m.open=o;m.cur=o
			for k in 6: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/jw_%s_%d.png"%[id,int(o*10)])
		print(id," jaw bone ",m.jaw," end ",m.jaw_end," head ",m.head)
		i+=1
	get_tree().quit()
