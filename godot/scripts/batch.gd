class_name Batch
# Collects quads/boxes into one mesh per material (few draw calls, fast on phones).
var st:=SurfaceTool.new()
var n:=0

func _init():
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,uv:=PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)])):
	var nr:=(b-a).cross(d-a).normalized()
	# Godot front faces are clockwise when seen from the front; a,b,c,d are given counter-clockwise like three.js
	for i in [0,2,1,0,3,2]:
		st.set_normal(nr);st.set_uv(uv[i]);st.add_vertex([a,b,c,d][i])
	n+=1

# box with world-scaled uvs (u per `su` metres, v per `sv` metres), no bottom face
func box(x0:float,x1:float,z0:float,z1:float,y0:float,y1:float,su:=1.0,sv:=1.0,top:=true,uo:=0.0):
	var va:=y0/sv;var vb:=y1/sv;var wu:=(x1-x0)/su;var dz:=(z1-z0)/su
	var uv:=func(U:float)->PackedVector2Array: return PackedVector2Array([Vector2(uo,-va),Vector2(uo+U,-va),Vector2(uo+U,-vb),Vector2(uo,-vb)])
	quad(Vector3(x1,y0,z1),Vector3(x1,y0,z0),Vector3(x1,y1,z0),Vector3(x1,y1,z1),uv.call(dz))
	quad(Vector3(x0,y0,z0),Vector3(x0,y0,z1),Vector3(x0,y1,z1),Vector3(x0,y1,z0),uv.call(dz))
	quad(Vector3(x0,y0,z1),Vector3(x1,y0,z1),Vector3(x1,y1,z1),Vector3(x0,y1,z1),uv.call(wu))
	quad(Vector3(x1,y0,z0),Vector3(x0,y0,z0),Vector3(x0,y1,z0),Vector3(x1,y1,z0),uv.call(wu))
	if top:
		quad(Vector3(x0,y1,z1),Vector3(x1,y1,z1),Vector3(x1,y1,z0),Vector3(x0,y1,z0),PackedVector2Array([Vector2(x0/su,z1/su),Vector2(x1/su,z1/su),Vector2(x1/su,z0/su),Vector2(x0/su,z0/su)]))

# flat horizontal rectangle at height y (uv in metres / rep)
func flat(x0:float,z0:float,x1:float,z1:float,y:float,rep:=1.0):
	quad(Vector3(x0,y,z1),Vector3(x1,y,z1),Vector3(x1,y,z0),Vector3(x0,y,z0),PackedVector2Array([Vector2(x0/rep,z1/rep),Vector2(x1/rep,z1/rep),Vector2(x1/rep,z0/rep),Vector2(x0/rep,z0/rep)]))

# vertical panel centred at c facing normal (nx,nz), half width hw, half height hh
func panel(c:Vector3,nx:float,nz:float,hw:float,hh:float):
	var r:=Vector3(nz,0,-nx)
	quad(c-r*hw-Vector3(0,hh,0),c+r*hw-Vector3(0,hh,0),c+r*hw+Vector3(0,hh,0),c-r*hw+Vector3(0,hh,0))

func build(parent:Node,mat:Material,shadow:=true,name:="B")->MeshInstance3D:
	if n==0: return null
	st.generate_tangents()
	var m:=MeshInstance3D.new();m.name=name;m.mesh=st.commit();m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m);return m
