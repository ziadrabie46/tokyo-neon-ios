class_name JawMod extends SkeletonModifier3D
# Lip sync while talking: opens the jaw bone by `open` (0..1). Rigs without a jaw bone get a small head nod instead.
# Runs after the AnimationPlayer, so it layers on top of idle/walk.

var open:=0.0        # target 0..1, set every frame by the dialog
var cur:=0.0
var jaw:=-1
var jaw_end:=-1
var head:=-1
var neck:=-1

func _ready():
	var sk:=get_skeleton()
	if not sk: return
	for i in sk.get_bone_count():
		var n:=sk.get_bone_name(i).to_lower()
		if n.contains("jaw") and not n.contains("end") and jaw<0: jaw=i
		elif n.contains("jaw") and n.contains("end"): jaw_end=i
	var rig:=Chars.rig_map(sk)
	head=int(rig.get("head",-1));neck=int(rig.get("neck",-1))
	if jaw>=0 and jaw_end<0:
		for c in sk.get_bone_children(jaw): jaw_end=c;break

func _process_modification_with_delta(d:float):
	var sk:=get_skeleton()
	if not sk: return
	cur=lerpf(cur,open,minf(1.0,d*22.0))
	if cur<.01: return
	var inv:=sk.global_transform.affine_inverse()
	# the character's right axis and world up, in skeleton space (rigs can be Z-up)
	var R:=(inv.basis*sk.global_basis.x.normalized()).normalized()
	var root:=sk.get_parent()
	while root and not (root is Node3D and (root as Node3D).has_meta("model")): root=root.get_parent()
	if root: R=(inv.basis*(root as Node3D).global_basis.x).normalized()
	var U:=(inv.basis*Vector3.UP).normalized()
	if jaw>=0:
		var gp:=sk.get_bone_global_pose(jaw)
		# open around the head's own side axis (the head can be turned by the idle animation)
		var hu:=U
		if head>=0 and neck>=0: hu=(sk.get_bone_global_pose(head).origin-sk.get_bone_global_pose(neck).origin).normalized()
		var A:=R
		if jaw_end>=0:
			var v:=(sk.get_bone_global_pose(jaw_end).origin-gp.origin)
			var c:=v.cross(hu)
			if c.length()>1e-4: A=c.normalized()
		var ang:=cur*.2
		if jaw_end>=0:
			var v2:=sk.get_bone_global_pose(jaw_end).origin-gp.origin
			if (Basis(A,ang)*v2).dot(hu)>v2.dot(hu): ang=-ang
		var gb:=gp.basis.orthonormalized().inverse()
		var r:=sk.get_bone_pose_rotation(jaw)*Quaternion((gb*A).normalized(),ang)
		sk.set_bone_pose_rotation(jaw,r.normalized())
	elif head>=0:
		var gp2:=sk.get_bone_global_pose(head)
		var gb2:=gp2.basis.orthonormalized().inverse()
		var r2:=sk.get_bone_pose_rotation(head)*Quaternion((gb2*R).normalized(),cur*.07)
		sk.set_bone_pose_rotation(head,r2.normalized())
