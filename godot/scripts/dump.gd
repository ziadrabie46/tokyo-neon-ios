extends SceneTree
# dev: godot --headless -s res://scripts/dump.gd  -> prints skeleton bones + animations of character models
func _init():
	for id in ["businessman","sophia","jpman","kana","oldman","mrman","father","andrew","paul","jessica","dude","gordon","peter"]:
		var s:Node=load("res://models/%s.glb"%id).instantiate()
		var sk:Skeleton3D=s.find_children("*","Skeleton3D",true,false)[0]
		var names:=[]
		for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
		var ap=s.find_children("*","AnimationPlayer",true,false)
		print(id," path:",s.get_path_to(sk)," bones:",sk.get_bone_count()," anims:",ap[0].get_animation_list() if ap.size() else [])
		print("   ",", ".join(names.slice(0,70)))
	quit()
