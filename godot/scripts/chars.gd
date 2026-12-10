class_name Chars
# Character models: loading, scaling to real height, and shared bone lookup.
# Animations for every character live in res://anims/<model>.res (baked by scripts/bake_anims.gd).

const HEIGHT:={"businessman":1.8,"sophia":1.68,"jpman":1.74,"kana":1.72,"mrman":1.8,"father":1.78,"oldman":1.92,
	"andrew":1.8,"paul":1.77,"jessica":1.66,"dude":1.82,"gordon":1.79,"peter":1.8,"golden":.8,"pigeon":.32,"crow":.45,"doe":1.35}

# playable characters (same people as the web version)
const PCH:={
	"zigoon":{"name":"زيجون","model":"businessman","col":"#29e7ff","unlock":0,"bio":"جاي من القاهرة بشنطة واحدة وحلم كبير. بيحب العربيات من وهو صغير، وعايز يثبت لنفسه إنه يقدر يبدأ من الصفر في أصعب مدينة في الدنيا.","perk":"سواق محترف: كنترول أحسن في العربيات والدرفت"},
	"lojeh":{"name":"لوجيه","model":"sophia","col":"#ff2e88","unlock":0,"bio":"مصوّرة شاطرة عايشة في طوكيو من 5 سنين. هي اللي قنعت زيجون ييجي، وبتعرف كل ركن في المدينة… وقلبها متعلق بيه من زمان.","perk":"مصورة: فلوس زيادة 50% من كل المهمات"},
	"ken":{"name":"كين","model":"jpman","col":"#7cff6b","unlock":2,"bio":"سوّاق سباقات شوارع من شينجوكو. اتعلم السواقة في الجراج بتاع أبوه، ونفسه يدخل سباق رسمي قبل ما الفرصة تفوته.","perk":"رياضي: جري أسرع وطاقته بتخلص أبطأ"},
	"hassan":{"name":"جدو حسن","model":"oldman","col":"#ffd23f","unlock":5,"bio":"مصري عايش في طوكيو من 40 سنة. فتح أول محل كشري في أكيهابارا، وكل الحي عارفه. بيعتبر زيجون زي حفيده.","perk":"خبرة السنين: الشرطة بتهدى أسرع والأكل أرخص"},
	"tanaka":{"name":"تاناكا","model":"mrman","col":"#9ad0ff","unlock":3,"bio":"رجل أعمال صاحب معرض عربيات في جينزا. بدأ بائع صغير وبقى غني، بس لسه بيدوّر على حد يثق فيه.","perk":"رجل أعمال: المعرض بيديك خصم 15%"},
	"karim":{"name":"كريم","model":"father","col":"#ffb070","unlock":6,"bio":"ميكانيكي مصري جه طوكيو يشتغل في ورشة صغيرة. إيده تتلف في حرير، وأي عربية بتطلع من تحت إيده طيارة.","perk":"ميكانيكي: العربيات بتسرّع أكتر"},
	"yuki":{"name":"يوكي","model":"kana","col":"#b56bff","unlock":4,"bio":"طالبة فن في هاراجوكو ومصممة هدوم. اتعرفت على لوجيه في معرض صور، وبقت أقرب صاحبة ليها.","perk":"خفيفة: الجوع والتعب بيزيدوا أبطأ"},
}
const PEDS:=["andrew","paul","jessica","dude","gordon","peter","jessica","andrew","dude","jessica"]

# bone roles -> name patterns (same rules as the web version)
const RMAP:={"hips":"(^|_|mixamorig)(hips|hip|pelvis)_\\d+$","spine":"(^|_|mixamorig)spine(_01)?_\\d+$","neck":"(^|_|mixamorig)neck_\\d+$","head":"(^|_|mixamorig)head_\\d+$",
	"shL":"(clavicle_l|leftshoulder|shoulder_l)_\\d+$","armL":"(upper_arm_l|leftarm|upperarm_l)_\\d+$","foreL":"(lower_arm_l|leftforearm|lowerarm_l)_\\d+$","handL":"(hand_l|lefthand)_\\d+$",
	"shR":"(clavicle_r|rightshoulder|shoulder_r)_\\d+$","armR":"(upper_arm_r|rightarm|upperarm_r)_\\d+$","foreR":"(lower_arm_r|rightforearm|lowerarm_r)_\\d+$","handR":"(hand_r|righthand)_\\d+$",
	"thighL":"(upper_leg_l|leftupleg|upperleg_l)_\\d+$","shinL":"(lower_leg_l|leftleg|lowerleg_l)_\\d+$","footL":"(foot_l|leftfoot)_\\d+$",
	"thighR":"(upper_leg_r|rightupleg|upperleg_r)_\\d+$","shinR":"(lower_leg_r|rightleg|lowerleg_r)_\\d+$","footR":"(foot_r|rightfoot)_\\d+$"}

static func skel_of(n:Node)->Skeleton3D:
	var a:=n.find_children("*","Skeleton3D",true,false)
	return a[0] if a.size() else null

static func rig_map(sk:Skeleton3D)->Dictionary:
	var m:={}
	for k in RMAP:
		var re:=RegEx.create_from_string("(?i)"+RMAP[k])
		for i in sk.get_bone_count():
			if re.search(sk.get_bone_name(i)):
				m[k]=i;break
	if m.has("neck"):
		var p:=sk.get_bone_parent(m.neck)
		if p>=0 and p!=m.get("spine",-1): m["chest"]=p
	return m

# Instance a model, scale it to its real height and put its feet on y=0. Returns a Node3D whose +Z is the face direction.
static func make(model:String,h:float=0.0)->Node3D:
	var root:=Node3D.new();root.name=model;root.set_meta("model",model)
	var ps:PackedScene=load("res://models/%s.glb"%model)
	var inst:Node3D=ps.instantiate();root.add_child(inst)
	var sk:=skel_of(inst)
	var hh:float=h if h>0 else HEIGHT.get(model,1.75)
	var lo:=INF;var hi:=-INF;var cx:=0.0;var cz:=0.0;var n:=0
	if sk:
		var X:=_xf_to(inst,sk)
		for i in sk.get_bone_count():
			var nm:=sk.get_bone_name(i).to_lower()
			if nm.contains("end") or nm.contains("top") or nm.contains("nub") or nm.begins_with("_root"): continue
			var p:Vector3=X*sk.get_bone_global_pose(i).origin
			lo=minf(lo,p.y);hi=maxf(hi,p.y);cx+=p.x;cz+=p.z;n+=1
	if n<4 or hi-lo<.01:
		var aabb:=_aabb(inst);lo=aabb.position.y;hi=aabb.end.y;cx=aabb.get_center().x;cz=aabb.get_center().z;n=1
	var s:=hh*.93/maxf(.01,hi-lo)
	inst.scale=Vector3.ONE*s
	inst.position=Vector3(-cx/n*s,-lo*s+.03,-cz/n*s)
	for mi in inst.find_children("*","MeshInstance3D",true,false):
		(mi as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(mi as MeshInstance3D).extra_cull_margin=2.0
	return root

# transform of node `to` in the space of `from` (to is a descendant of from)
static func _xf_to(from:Node3D,to:Node3D)->Transform3D:
	var t:=Transform3D.IDENTITY;var n:Node=to
	while n and n!=from:
		if n is Node3D: t=(n as Node3D).transform*t
		n=n.get_parent()
	return t

# distance culling: hide every mesh under n beyond d metres (scaled by quality via VR_K)
static var VR_K:=1.0
static func vrange(n:Node,d:float,no_shadow_small:=false):
	for g in n.find_children("*","GeometryInstance3D",true,false):
		var gi:=g as GeometryInstance3D
		gi.visibility_range_end=d*VR_K;gi.visibility_range_end_margin=6.0
		if no_shadow_small and gi is MeshInstance3D and (gi as MeshInstance3D).mesh and (gi as MeshInstance3D).get_aabb().get_longest_axis_size()<.35:
			gi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _aabb(n:Node3D)->AABB:
	var a:=AABB();var first:=true
	for mi in n.find_children("*","MeshInstance3D",true,false):
		var m:=mi as MeshInstance3D
		if not m.mesh: continue
		var b:=_xf_to(n,m)*m.get_aabb()
		if first: a=b;first=false
		else: a=a.merge(b)
	return a

# Attach an AnimationPlayer with the baked library (idle/walk/run/jump/sit) to a character made with make().
static func animate(c:Node3D)->AnimationPlayer:
	var inst:Node3D=c.get_child(0)
	for old in inst.find_children("*","AnimationPlayer",true,false): old.stop()
	var ap:=AnimationPlayer.new();ap.name="AP";inst.add_child(ap);ap.root_node=NodePath("..")
	var path:="res://anims/%s.res"%str(c.get_meta("model",c.name))
	if ResourceLoader.exists(path):
		ap.add_animation_library("",load(path))
	return ap
