class_name AimMod extends SkeletonModifier3D
# Arms holding a weapon: two-bone IK of the right hand to the grip and the left hand to the fore-grip,
# plus a little spine twist towards the aim. Targets are in world space and set every frame by Weapons.

var rig:={}
var grip_r:=Vector3.ZERO      # world target for the right hand
var grip_l:=Vector3.ZERO      # world target for the left hand (two-handed / support hand)
var aim_dir:=Vector3.FORWARD  # world aim direction
var two:=false
var use_left:=true
var twist:=0.0                # extra yaw for the spine (radians)
var spine_on:=true
var swing:=Vector3.ZERO       # melee: world target for the right hand (overrides grip_r when set)

func _ready():
	var sk:=get_skeleton()
	if sk: rig=Chars.rig_map(sk)

func _process_modification_with_delta(_d:float):
	var sk:=get_skeleton()
	if not sk or not rig.has("armR") or not rig.has("foreR") or not rig.has("handR"): return
	var inv:=sk.global_transform.affine_inverse()
	var d:=(inv.basis*aim_dir).normalized()
	var U:=(inv.basis*Vector3.UP).normalized()   # world up in skeleton space (rigs are often Z-up)
	# spine / chest lean towards the aim
	for k in (["spine","chest"] if spine_on else []):
		if rig.has(k):
			var b:int=rig[k];var gp:=sk.get_bone_global_pose(b)
			var pitch:=asin(clampf(d.dot(U),-1,1))*.25
			var right:=U.cross(d)
			right=right.normalized() if right.length()>.1 else U.cross(Vector3.RIGHT if absf(U.x)<.9 else Vector3.FORWARD).normalized()
			# rotate in the bone's local frame (writing the global pose here bent the whole torso)
			var gb:=gp.basis.orthonormalized().inverse()
			var r:=sk.get_bone_pose_rotation(b)
			r=r*Quaternion((gb*U).normalized(),twist*.5)*Quaternion((gb*right).normalized(),-pitch)
			sk.set_bone_pose_rotation(b,r.normalized())
	var pole_r:=(inv.basis*(Vector3.DOWN*.8+aim_dir.cross(Vector3.UP).normalized()*.9-aim_dir*.2)).normalized()
	_ik(sk,rig.armR,rig.foreR,rig.handR,inv*(swing if swing!=Vector3.ZERO else grip_r),pole_r,d)
	if use_left and rig.has("armL") and rig.has("foreL") and rig.has("handL"):
		var pole_l:=(inv.basis*(Vector3.DOWN*.8-aim_dir.cross(Vector3.UP).normalized()*.9-aim_dir*.2)).normalized()
		_ik(sk,rig.armL,rig.foreL,rig.handL,inv*grip_l,pole_l,d)

# analytic two-bone IK in skeleton space; the hand keeps pointing along `dir`
func _ik(sk:Skeleton3D,a:int,f:int,h:int,t:Vector3,pole:Vector3,dir:Vector3):
	var A:=sk.get_bone_global_pose(a);var F:=sk.get_bone_global_pose(f);var H:=sk.get_bone_global_pose(h)
	var la:=A.origin.distance_to(F.origin);var lb:=F.origin.distance_to(H.origin)
	if la<1e-4 or lb<1e-4: return
	var to:=t-A.origin;var dist:=clampf(to.length(),.05,(la+lb)*.999)
	var u:=to.normalized()
	var ca:=clampf((la*la+dist*dist-lb*lb)/(2*la*dist),-1,1);var sa:=sqrt(1-ca*ca)
	var p:=(pole-u*pole.dot(u))
	if p.length()<1e-3: p=Vector3.DOWN-u*u.y
	p=p.normalized()
	var E:=A.origin+u*la*ca+p*la*sa
	var T2:=A.origin+u*dist
	# upper arm
	var q1:=_from_to((F.origin-A.origin).normalized(),(E-A.origin).normalized())
	A.basis=Basis(q1)*A.basis;sk.set_bone_global_pose(a,A)
	F=sk.get_bone_global_pose(f);H=sk.get_bone_global_pose(h)
	var q2:=_from_to((H.origin-F.origin).normalized(),(T2-F.origin).normalized())
	F.basis=Basis(q2)*F.basis;sk.set_bone_global_pose(f,F)
	H=sk.get_bone_global_pose(h)
	# wrist: keep the hand roughly along the aim
	var fwd:=(T2-E).normalized()
	var q3:=_from_to(fwd,dir.normalized())
	H.basis=Basis(q3).slerp(Basis.IDENTITY,.4)*H.basis;sk.set_bone_global_pose(h,H)

static func _from_to(a:Vector3,b:Vector3)->Quaternion:
	var c:=a.cross(b);var dd:=a.dot(b)
	if dd<-0.9999:
		var ax:=a.cross(Vector3.UP)
		if ax.length()<1e-3: ax=a.cross(Vector3.RIGHT)
		return Quaternion(ax.normalized(),PI)
	var q:=Quaternion(c.x,c.y,c.z,1.0+dd)
	return q.normalized()
