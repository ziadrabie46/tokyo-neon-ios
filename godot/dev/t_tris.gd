extends Node
# dev: triangle/instance breakdown of the running game by node path group
func _ready():
	G.settings.quality=OS.get_environment("Q") if OS.get_environment("Q")!="" else "high";G.settings.set=1;G.ver=3;G.daily=Time.get_date_string_from_system()
	var M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();for i in 10: await get_tree().process_frame
	var agg:={}
	for g in M.find_children("*","GeometryInstance3D",true,false):
		if not g.is_visible_in_tree(): continue
		var cam:Camera3D=get_viewport().get_camera_3d()
		if g.visibility_range_end>0 and cam.global_position.distance_to(g.global_position)>g.visibility_range_end: continue
		var tris:=0;var inst:=1;var nm:=""
		if g is MeshInstance3D and g.mesh:
			tris=_t(g.mesh);nm=g.mesh.resource_name
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			inst=g.multimesh.visible_instance_count if g.multimesh.visible_instance_count>=0 else g.multimesh.instance_count
			tris=_t(g.multimesh.mesh)*inst;nm="MM"
		else: continue
		var p:=str(M.get_path_to(g)).split("/")
		var key:=p[0]+"/"+(p[1] if p.size()>1 else "")
		if p.size()>2 and key.begins_with("World/City"): key+="/"+str(p[2]).left(14)
		if not agg.has(key): agg[key]=[0,0,0,0]
		agg[key][0]+=tris;agg[key][1]+=1;agg[key][2]+=inst
		agg[key][3]+=(g.mesh.get_surface_count() if g is MeshInstance3D else g.multimesh.mesh.get_surface_count())
	var ks:=agg.keys();ks.sort_custom(func(a,b): return agg[a][0]>agg[b][0])
	var tot:=0
	for k in ks: tot+=agg[k][0]
	print("TOTAL tris ",tot)
	for k in ks.slice(0,40): print("TRIS %9d  nodes %5d inst %6d surf %5d  %s"%[agg[k][0],agg[k][1],agg[k][2],agg[k][3],k])
	get_tree().quit()
func _t(m:Mesh)->int:
	var t:=0
	for s in m.get_surface_count():
		var a:=m.surface_get_arrays(s)
		if a[Mesh.ARRAY_INDEX]!=null and a[Mesh.ARRAY_INDEX].size()>0: t+=a[Mesh.ARRAY_INDEX].size()/3
		else: t+=a[Mesh.ARRAY_VERTEX].size()/3
	return t
