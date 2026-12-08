class_name Trains extends Node3D
# Two 6-car trains running both ways on the elevated line (x = City.RAILX), lit windows at night.

var trains:=[]
const CAR_L:=17.0
const GAP:=.8
const SPD:=26.0

func setup(_q:String):
	var body:=StandardMaterial3D.new();body.albedo_color=Color("#d8dce4");body.metallic=.6;body.roughness=.35
	var stripe:=StandardMaterial3D.new();stripe.albedo_color=Color("#2a9a4a");stripe.roughness=.5
	var win:=StandardMaterial3D.new();win.albedo_color=Color("#1a2030");win.emission_enabled=true;win.emission=Color("#fff2d0");win.emission_energy_multiplier=1.6;win.roughness=.1
	var front:=StandardMaterial3D.new();front.albedo_color=Color("#20242c");front.emission_enabled=true;front.emission=Color("#ffffff");front.emission_energy_multiplier=3
	for dir in [1.0,-1.0]:
		var g:=Node3D.new();add_child(g)
		for k in 6:
			var c:=Node3D.new();c.position.z=-k*(CAR_L+GAP)*dir;g.add_child(c)
			_box(c,Vector3(3,3.2,CAR_L),Vector3(0,1.9,0),body)
			_box(c,Vector3(3.04,.35,CAR_L-.2),Vector3(0,1.1,0),stripe)
			for s in [-1,1]: _box(c,Vector3(.04,1.0,CAR_L-2),Vector3(s*1.51,2.5,0),win)
			_box(c,Vector3(2.8,.25,CAR_L-1),Vector3(0,3.55,0),body)
			if k==0: _box(c,Vector3(2.4,.8,.05),Vector3(0,2.6,CAR_L/2*dir+.01*dir),front)
		g.position=Vector3(City.RAILX+(-1.8 if dir>0 else 1.8),12.0,randf_range(-City.E2,City.E2))
		trains.append({"g":g,"dir":dir,"stop":0.0})

func _box(p:Node3D,size:Vector3,pos:Vector3,m:Material):
	var mi:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=size;mi.mesh=b;mi.material_override=m;mi.position=pos;p.add_child(mi)

func update(dt:float,cam:Camera3D):
	for t in trains:
		var g:Node3D=t.g;var dir:float=t.dir
		g.position.z+=SPD*dir*dt
		var tail:=6*(CAR_L+GAP)
		if dir>0 and g.position.z-tail>City.E2: g.position.z=-City.E2
		if dir<0 and g.position.z+tail<-City.E2: g.position.z=City.E2
		g.visible=absf(g.position.x-cam.global_position.x)<700
