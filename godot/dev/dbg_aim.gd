extends Node
var M
func frames(k:int):
	for i in k: await get_tree().process_frame
func _ready():
	G.minute=21*60;G.story=11;G.money=50000;G.wp={"own":{},"sl":["",""],"cur":0}
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(4)
	var P=M.player;var W=M.weapons
	W.give("rifle");W.give("pistol");G.wp.cur=2;await frames(6)
	var sk:Skeleton3D=W.mod_sk;var rig:Dictionary=W.mod.rig
	var rep=func(t:String):
		var f:=Vector3(sin(P.yaw),0,cos(P.yaw))
		print("== ",t," yaw=",P.yaw," f=",f," modelZ=",P.model.global_basis.z.normalized()," skZ=",sk.global_basis.z.normalized())
		for k in ["armR","foreR","handR","armL","handL","head"]:
			if rig.has(k): print("  ",k," ",(sk.global_transform*sk.get_bone_global_pose(rig[k]).origin)-P.position)
		print("  gun ",W.gun.global_position-P.position," gunZ ",W.gun.global_basis.z.normalized()," gripR ",W.mod.grip_r-P.position," active ",W.mod.active)
	rep.call("low rifle")
	M.aim_toggle=true;W.dbg_dir=Vector3(sin(P.yaw),.05,cos(P.yaw));await frames(6)
	rep.call("aim rifle")
	G.wp.cur=1;await frames(6);rep.call("aim pistol")
	for e in W.enemies if "enemies" in W else []: pass
	get_tree().quit()
