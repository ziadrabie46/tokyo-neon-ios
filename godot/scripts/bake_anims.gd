extends SceneTree
# Dev tool: copies the motion-capture clips between the different character skeletons and saves
# one AnimationLibrary per character in res://anims/<model>.res with: idle, walk, run, jump, sit.
# Run:  godot --headless --path godot -s res://scripts/bake_anims.gd
const MEN:=["andrew","paul","dude","gordon","peter"]
const ORD:=["hips","spine","chest","neck","head","shL","armL","foreL","handL","shR","armR","foreR","handR","thighL","shinL","footL","thighR","shinR","footR"]
const DIR:={"shL":"armL","armL":"foreL","foreL":"handL","shR":"armR","armR":"foreR","foreR":"handR","thighL":"shinL","shinL":"footL","thighR":"shinR","shinR":"footR"}
# [source model, source clip, target name]
const BM:=["businessman"]
var cache:={}

func plan()->Dictionary:
	var P:={}
	var idle:=["businessman","Rig|idle"];var run:=["businessman","Rig|run"];var jump:=["businessman","Rig|jump"];var sit:=["businessman","Rig|sitting_idle"]
	for m in MEN: P[m]={"walk":["jpman","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["jessica"]={"walk":["kana","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["sophia"]={"walk":["kana","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["kana"]={"walk":["kana","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["jpman"]={"walk":["jpman","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["mrman"]={"walk":["mrman","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["oldman"]={"walk":["jpman","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["father"]={"walk":["jpman","mixamo_com"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	P["businessman"]={"walk":["businessman","Rig|walk"],"idle":idle,"run":run,"jump":jump,"sit":sit}
	return P

func get_char(id:String)->Dictionary:
	if cache.has(id): return cache[id]
	var c:Node3D=Chars.make(id);root.add_child(c)
	var inst:Node3D=c.get_child(0);var sk:Skeleton3D=Chars.skel_of(inst)
	var ap:AnimationPlayer=null
	var a:=inst.find_children("*","AnimationPlayer",true,false)
	if a.size(): ap=a[0]
	var d:={"node":c,"inst":inst,"sk":sk,"ap":ap,"map":Chars.rig_map(sk)}
	cache[id]=d;return d

func wq(sk:Skeleton3D,i:int)->Quaternion:
	if i<0: return sk.global_basis.get_rotation_quaternion()
	return (sk.global_basis*sk.get_bone_global_pose(i).basis).get_rotation_quaternion()
func wp(sk:Skeleton3D,i:int)->Vector3:
	return sk.global_transform*sk.get_bone_global_pose(i).origin

func reset(d:Dictionary):
	var sk:Skeleton3D=d.sk
	if d.ap: d.ap.stop()
	sk.reset_bone_poses()

func copy_native(src:Dictionary,clip:String)->Animation:
	return (src.ap.get_animation(clip) as Animation).duplicate(true)

func retarget(src:Dictionary,clip:String,dst:Dictionary)->Animation:
	var S:Skeleton3D=src.sk;var D:Skeleton3D=dst.sk;var sm:Dictionary=src.map;var dm:Dictionary=dst.map
	if not sm.has("hips") or not dm.has("hips"): return null
	reset(src);reset(dst)
	var keys:=[]
	for k in ORD: if sm.has(k) and dm.has(k): keys.append(k)
	var sRW:={};var dRW:={};var dRL:={}
	for k in keys:
		sRW[k]=wq(S,sm[k]).inverse();dRW[k]=wq(D,dm[k]);dRL[k]=D.get_bone_pose_rotation(dm[k])
	var sH0:=wp(S,sm.hips);var dH0:=wp(D,dm.hips);var dHL0:=D.get_bone_pose_position(dm.hips)
	var ratio:float=(dH0.y-dst.node.global_position.y)/maxf(.1,sH0.y-src.node.global_position.y)
	var A:Animation=src.ap.get_animation(clip)
	var dur:=A.length;var fps:=24.0;var n:=maxi(2,int(round(dur*fps))+1)
	var out:={};for k in keys: out[k]=[]
	var hp:=[];var times:=[]
	src.ap.play(clip);src.ap.pause()
	for f in n:
		var t:=minf(dur,f/fps);times.append(t)
		src.ap.seek(t,true)
		for k in keys: D.set_bone_pose_rotation(dm[k],dRL[k])
		D.set_bone_pose_position(dm.hips,dHL0)
		# hips position (scaled by leg length)
		var tp:Vector3=(wp(S,sm.hips)-sH0)*ratio+dH0
		var hpar:=D.get_bone_parent(dm.hips)
		var px:=D.global_transform*(D.get_bone_global_pose(hpar) if hpar>=0 else Transform3D.IDENTITY)
		D.set_bone_pose_position(dm.hips,px.affine_inverse()*tp)
		for k in keys:
			var bi:int=dm[k];var par:=D.get_bone_parent(bi);var nw:Quaternion
			if k=="handL" or k=="handR":
				out[k].append(D.get_bone_pose_rotation(bi));continue
			if DIR.has(k) and sm.has(DIR[k]) and dm.has(DIR[k]):
				var a:=(wp(S,sm[DIR[k]])-wp(S,sm[k])).normalized()
				var c:=(wp(D,dm[DIR[k]])-wp(D,bi)).normalized()
				var q1:=Quaternion(c,a) if c.dot(a)>-0.9999 else Quaternion(Vector3.UP,PI)
				nw=q1*wq(D,bi)
			else:
				nw=wq(S,sm[k])*sRW[k]*dRW[k]
			var loc:=(wq(D,par).inverse()*nw).normalized()
			D.set_bone_pose_rotation(bi,loc)
			out[k].append(loc)
		hp.append(D.get_bone_pose_position(dm.hips))
	src.ap.stop()
	var R:=Animation.new();R.length=dur;R.loop_mode=Animation.LOOP_LINEAR
	var base:=str(dst.inst.get_path_to(D))
	for k in keys:
		var ti:=R.add_track(Animation.TYPE_ROTATION_3D);R.track_set_path(ti,base+":"+D.get_bone_name(dm[k]))
		for f in n: R.rotation_track_insert_key(ti,times[f],out[k][f])
	var tj:=R.add_track(Animation.TYPE_POSITION_3D);R.track_set_path(tj,base+":"+D.get_bone_name(dm.hips))
	for f in n: R.position_track_insert_key(tj,times[f],hp[f])
	reset(dst)
	return R

# in-place clips: remove the forward travel of the hips (keep the up/down bounce)
func fix_drift(A:Animation,hips:String):
	for ti in A.get_track_count():
		if A.track_get_type(ti)!=Animation.TYPE_POSITION_3D or not str(A.track_get_path(ti)).ends_with(":"+hips): continue
		var n:=A.track_get_key_count(ti)
		if n<2: continue
		var v0:Vector3=A.track_get_key_value(ti,0);var v1:Vector3=A.track_get_key_value(ti,n-1);var d:=v1-v0;var du:=maxf(.001,A.track_get_key_time(ti,n-1))
		for k in n:
			var v:Vector3=A.track_get_key_value(ti,k);var f:=A.track_get_key_time(ti,k)/du
			if absf(d.x)>.02: v.x-=d.x*f
			if absf(d.z)>.02: v.z-=d.z*f
			A.track_set_key_value(ti,k,v)

func _init():
	DirAccess.make_dir_recursive_absolute("res://anims")
	await process_frame
	var P:=plan()
	for id in P:
		var dst:=get_char(id);var lib:=AnimationLibrary.new()
		for nm in P[id]:
			var s:Array=P[id][nm];var src:=get_char(s[0]);var A:Animation
			if s[0]==id and src.ap and src.ap.has_animation(s[1]):
				A=copy_native(src,s[1])
			else:
				A=retarget(src,s[1],dst)
			if A==null: print("FAIL ",id," ",nm);continue
			A.loop_mode=Animation.LOOP_NONE if nm=="jump" else Animation.LOOP_LINEAR
			fix_drift(A,dst.sk.get_bone_name(dst.map.hips))
			lib.add_animation(nm,A)
		var e:=ResourceSaver.save(lib,"res://anims/%s.res"%id,ResourceSaver.FLAG_COMPRESS)
		print(id," -> ",lib.get_animation_list()," err ",e)
	quit()
