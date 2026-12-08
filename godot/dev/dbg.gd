extends SceneTree
func _init():
	await process_frame
	for id in ["andrew","paul","jessica","sophia"]:
		var c:=Chars.make(id);root.add_child(c)
		var sks:=c.find_children("*","Skeleton3D",true,false)
		var s:=""
		for mi in c.find_children("*","MeshInstance3D",true,false):
			var m:=mi as MeshInstance3D
			s+=str(m.name)+"->"+str(m.skeleton)+" vis:"+str(m.is_visible_in_tree())+" | "
		print(id," skeletons:",sks.size()," ",s.substr(0,600))
	quit()
