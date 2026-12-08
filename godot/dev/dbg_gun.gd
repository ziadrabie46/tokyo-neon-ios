extends Node
func _ready():
	var W:=Weapons.new();add_child(W)
	for id in ["w_pistol","w_deagle","w_smg","w_shotgun","w_rifle"]:
		var g:=W._prep_gun(id)
		if g==null: print(id," NULL");continue
		add_child(g)
		var a:=AABB();var first:=true
		for mi in g.find_children("*","MeshInstance3D",true,false):
			var b:=(mi as MeshInstance3D).global_transform*(mi as MeshInstance3D).get_aabb()
			if first: a=b;first=false
			else: a=a.merge(b)
		print(id," aabb ",a," muzzle ",g.get_meta("muzzle"))
	get_tree().quit()
