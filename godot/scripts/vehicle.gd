class_name Vehicle extends Node3D
var burnt:=false
var pow_k:=1.0         # online modifiers: engine power / tyre grip multipliers
var grip_k:=1.0
# A car / bike: model, wheels, the same arcade driving model as the web version, and lane-following AI for traffic.

const CFG:={
	"kiri":{"name":"كيري 86","d":"هاتشباك يابانية خفيفة","price":9000,"type":"car","max":50,"acc":17,"brk":42,"grip":12},
	"negotiator":{"name":"نيجوشييتور 80","d":"سيدان كلاسيك مريحة","price":16000,"type":"car","max":54,"acc":15,"brk":40,"grip":11.5},
	"illinois":{"name":"إلينوي 90","d":"سيدان قوية للمشاوير","price":22000,"type":"car","max":58,"acc":17,"brk":42,"grip":12},
	"riverside":{"name":"ريفرسايد 88","d":"كوبيه أنيقة","price":26000,"type":"car","max":60,"acc":18,"brk":42,"grip":12},
	"phoenix":{"name":"فينكس 455","d":"عربية عضلات بموتور جامد","price":55000,"type":"car","max":72,"acc":24,"brk":44,"grip":12.5},
	"milano":{"name":"ميلانو 95","d":"هاتشباك صغيرة اقتصادية","price":7000,"type":"car","max":46,"acc":15,"brk":40,"grip":12},
	"fairsw":{"name":"فيرهيفن ستيشن","d":"ستيشن واجن واسعة للعيلة","price":12000,"type":"car","max":50,"acc":13,"brk":38,"grip":11},
	"carter":{"name":"كارتر 98","d":"سيدان حديثة ومريحة","price":20000,"type":"car","max":56,"acc":16,"brk":42,"grip":12},
	"doutrive":{"name":"دوتريف 78","d":"كوبيه كلاسيك طويلة","price":24000,"type":"car","max":60,"acc":17,"brk":40,"grip":11.5},
	"lightbody":{"name":"لايتبودي 4×4","d":"بيك أب مرفوعة وقوية","price":34000,"type":"car","max":52,"acc":16,"brk":38,"grip":11},
	"hazer":{"name":"هيزر تيربو","d":"رياضية يابانية بتيربو","price":42000,"type":"car","max":70,"acc":23,"brk":46,"grip":13},
	"lasley":{"name":"لاسلي 67","d":"عربية صغيرة كلاسيك للمدينة","price":6000,"type":"car","max":44,"acc":14,"brk":38,"grip":12},
	"fairlt":{"name":"فيرهيفن LT","d":"سيدان أمريكي كبير","price":15000,"type":"car","max":55,"acc":14,"brk":38,"grip":11},
	"bokaroo":{"name":"بوكارو 67","d":"جيب كلاسيك للطرق الصعبة","price":28000,"type":"car","max":48,"acc":15,"brk":38,"grip":11},
	"canyon":{"name":"تاكسي كانيون","d":"تاكسي واسع للشغل","price":18000,"type":"car","max":52,"acc":14,"brk":40,"grip":11},
	"lct07":{"name":"شاحنة LCT 07","d":"شاحنة نقل حديثة","price":36000,"type":"car","max":42,"acc":10,"brk":32,"grip":10},
	"armored":{"name":"عربية مصفّحة","d":"عربية نقل أموال تقيلة","price":60000,"type":"car","max":46,"acc":11,"brk":34,"grip":10.5},
	"van":{"name":"شفان فان","d":"فان واسعة للتوصيل","price":14000,"type":"car","max":44,"acc":12,"brk":36,"grip":10.5},
	"truck":{"name":"شاحنة LCT","d":"شاحنة نقل تقيلة","price":30000,"type":"car","max":38,"acc":9,"brk":30,"grip":9.5},
	"taxi":{"name":"تاكسي طوكيو","d":"","price":0,"type":"car","max":54,"acc":15,"brk":40,"grip":11.5},
	"police":{"name":"عربية شرطة","d":"","price":0,"type":"car","max":70,"acc":22,"brk":44,"grip":12.5,"police":1},
	"ambulance":{"name":"إسعاف","d":"","price":0,"type":"car","max":52,"acc":14,"brk":38,"grip":10.5},
	"bus":{"name":"أتوبيس المدينة","d":"","price":0,"type":"car","max":30,"acc":7,"brk":26,"grip":9,"len":11.5,"bus":1},
	"caferacer":{"name":"كافيه ريسر","d":"موتوسيكل رياضي كلاسيك","price":32000,"type":"bike","max":64,"acc":26,"brk":46,"grip":14,"len":2.25},
	"plane":{"name":"طيارة خفيفة","d":"طيارة بمروحة، بتقلع من مطار نيون","price":120000,"type":"plane","len":8.6,"rot":0.0,"max":80,"acc":10,"brk":20,"grip":10},
	"scooter":{"name":"سكوتر","d":"سكوتر عملي للمدينة","price":5000,"type":"bike","max":30,"acc":12,"brk":36,"grip":13,"len":1.85,"rot":0.0},
}
const TRAF:=["kiri","taxi","negotiator","illinois","taxi","van","riverside","kiri","phoenix","truck","bus","taxi","negotiator","ambulance","illinois","kiri","van","bus","taxi","riverside","negotiator","truck","milano","carter","hazer","lightbody","fairsw","doutrive","milano","carter","taxi","fairsw","police","lasley","fairlt","bokaroo","canyon","lct07","armored","canyon","lasley"]

# v4 handling profile: drv = which wheels are driven (rwd cars kick the tail out under power, fwd cars push wide),
# stab = how forgiving the tail is (1 = stable, lower = tail-happy)
const HAND:={
	"phoenix":{"drv":"rwd","stab":.74},"hazer":{"drv":"awd","stab":1.12},"riverside":{"drv":"rwd","stab":.9},"doutrive":{"drv":"rwd","stab":.88},
	"illinois":{"drv":"rwd","stab":.95},"negotiator":{"drv":"rwd","stab":.96},"fairlt":{"drv":"rwd","stab":.9},"lasley":{"drv":"rwd","stab":.92},
	"lightbody":{"drv":"awd","stab":1.05},"bokaroo":{"drv":"awd","stab":1.0},"police":{"drv":"rwd","stab":.95},"armored":{"drv":"awd","stab":1.2},
	"truck":{"drv":"rwd","stab":1.2},"lct07":{"drv":"rwd","stab":1.2},"bus":{"drv":"rwd","stab":1.3},"van":{"drv":"rwd","stab":1.1},"canyon":{"drv":"rwd","stab":.98},"taxi":{"drv":"rwd","stab":.98}}

static var TPL:={}   # key -> {scene, L, W, H}

var key:String
var m:Dictionary
var body:Node3D
var wheels:=[]
var h:=0.0          # heading (radians), forward = (sin h, cos h)
var vx:=0.0
var vz:=0.0
var speed:=0.0
var steer_a:=0.0
var st_in:=0.0
var slip:=0.0
var yawv:=0.0
var rp:=0.0
var rr_:=0.0
var vp:=0.0
var vr:=0.0
var L:=4.4
var W:=1.8
var wb:=1.3
var wr:=.32
var spin:=0.0
var ai:Dictionary={}
var parked:=false
var wreck:=false
var hp:=100.0
var city:City
var lights:Array=[]
var brake_mat:StandardMaterial3D
var player_driven:=false
# tuning (player cars): engine level, nitro, neon underglow, paint
var tune:Dictionary={}
var nitro:=1.0          # charge 0..1
var boosting:=false
var want_boost:=false
var neon_l:OmniLight3D
var neon_q:MeshInstance3D
# v4 driving state
var drv:="fwd"
var stab:=1.0
var gear:=1
var rpm:=.2             # 0..1
var shift_t:=0.0
var loose:=0.0          # 0..1 how far the tail has stepped out
var slip_ang:=0.0       # angle between where the car points and where it travels (rad)
var drifting:=false
var drift_pts:=0.0
var drift_mult:=1.0
var drift_hold:=0.0
var last_drift:=0.0     # points of the drift that just ended (main.gd reads and clears it)
var surf:=0             # 0 road, 1 pavement, 2 grass, 3 sand, 4 lot
var last_imp:=0.0
var hl_on:=false
var hl_spot:SpotLight3D

static func prep(k:String)->Dictionary:
	if TPL.has(k): return TPL[k]
	var cfg:Dictionary=CFG[k]
	var ps:PackedScene=load("res://models/%s.glb"%k)
	var tmp:Node3D=ps.instantiate()
	var aabb:=Chars._aabb(tmp);tmp.free()
	var rot:float=cfg.get("rot",-PI/2)
	# model length is along x for most cars (rot -90 turns it to z)
	var lenm:=maxf(aabb.size.x,aabb.size.z)
	var s:float=float(cfg.len)/lenm if cfg.has("len") else 1.0
	var t:={"scene":ps,"rot":rot,"s":s,"mirror":cfg.type=="car"}
	TPL[k]=t;return t

func setup(k:String,c:City):
	key=k;m=CFG[k];city=c;name=k
	var H:Dictionary=HAND.get(k,{});drv=str(H.get("drv","fwd"));stab=float(H.get("stab",1.0))
	var t:=prep(k)
	body=Node3D.new();add_child(body)
	var holder:=Node3D.new();body.add_child(holder)
	var inst:Node3D=t.scene.instantiate();holder.add_child(inst)
	inst.rotation.y=t.rot;inst.scale=Vector3.ONE*t.s
	if t.mirror: holder.scale.x=-1
	# centre the model and put the wheels on the ground
	var bb:=Chars._aabb(body)
	holder.position=Vector3(-bb.get_center().x,-bb.position.y,-bb.get_center().z)
	bb=Chars._aabb(body);L=bb.size.z;W=bb.size.x
	for mi in inst.find_children("*","MeshInstance3D",true,false):
		(mi as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var re:=RegEx.create_from_string("(?i)wh(ee|el)l(stock|stamp|hubcaps?)?_(fl|fr|rl|rr)\\d*$")
	for n in inst.find_children("*","Node3D",true,false):
		if re.search(n.name):
			var wn:Node3D=n;var wbb:=Chars._aabb(wn)
			if wbb.size.y<=0: continue
			var ax:=Vector3.RIGHT
			var ws:=wbb.size
			if ws.y<ws.x and ws.y<ws.z: ax=Vector3.UP
			elif ws.z<ws.x: ax=Vector3.BACK
			wheels.append({"n":wn,"r":wbb.size.y/2,"front":(Chars._xf_to(body,wn).origin.z>0),"rest":wn.basis,"axle":ax})
			wb=maxf(wb,absf(Chars._xf_to(body,wn).origin.z))
	if wheels.size(): wr=float(wheels[0].r)*float(t.s)
	if wb<=1.3: wb=L*.3
	_merge_body(inst,t)
	_add_lights()
	Chars.vrange(self,200.0,true)

# perf: bake every non-wheel part of the model into one mesh (one surface per material), cached per model.
# ~35 draw calls per car become ~6-12.
func _merge_body(inst:Node3D,t:Dictionary):
	var wn:=[]
	for w in wheels: wn.append(w.n)
	var parts:=[]
	for mi in inst.find_children("*","MeshInstance3D",true,false):
		var ok:bool=(mi as MeshInstance3D).mesh!=null and (mi as MeshInstance3D).skin==null
		for w in wn:
			if w==mi or (w as Node).is_ancestor_of(mi): ok=false
		var n:Node=mi
		while ok and n!=inst:
			if n is Node3D and not (n as Node3D).visible: ok=false
			n=n.get_parent()
		if ok: parts.append(mi)
	if parts.size()<3: return
	if not t.has("merged"):
		var groups:={};var order:=[]
		for mi in parts:
			var mm:MeshInstance3D=mi;var xf:=Chars._xf_to(inst,mm)
			var nb:=xf.basis.inverse().transposed();var flip:=xf.basis.determinant()<0
			for s in mm.mesh.get_surface_count():
				if mm.mesh.surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES: continue
				var a:=mm.mesh.surface_get_arrays(s);var mat:=mm.get_active_material(s)
				var has:=[a[Mesh.ARRAY_NORMAL]!=null,a[Mesh.ARRAY_TANGENT]!=null,a[Mesh.ARRAY_TEX_UV]!=null,a[Mesh.ARRAY_TEX_UV2]!=null,a[Mesh.ARRAY_COLOR]!=null]
				var key:=str(mat.get_instance_id() if mat else 0)+str(has)
				if not groups.has(key):
					groups[key]={"mat":mat,"has":has,"v":PackedVector3Array(),"n":PackedVector3Array(),"tg":PackedFloat32Array(),"uv":PackedVector2Array(),"uv2":PackedVector2Array(),"c":PackedColorArray(),"i":PackedInt32Array()};order.append(key)
				var g:Dictionary=groups[key];var base:int=(g.v as PackedVector3Array).size()
				var V:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
				for v in V: g.v.append(xf*v)
				if has[0]:
					for v in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array): g.n.append((nb*v).normalized())
				if has[1]:
					var T:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
					for k in range(0,T.size(),4):
						var tv:=(xf.basis*Vector3(T[k],T[k+1],T[k+2])).normalized()
						g.tg.append(tv.x);g.tg.append(tv.y);g.tg.append(tv.z);g.tg.append(-T[k+3] if flip else T[k+3])
				if has[2]: g.uv.append_array(a[Mesh.ARRAY_TEX_UV])
				if has[3]: g.uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
				if has[4]: g.c.append_array(a[Mesh.ARRAY_COLOR])
				var I=a[Mesh.ARRAY_INDEX]
				if I==null or (I as PackedInt32Array).is_empty():
					I=PackedInt32Array();for k in V.size(): I.append(k)
				var I2:PackedInt32Array=I
				for k in range(0,I2.size(),3):
					if flip: g.i.append(base+I2[k]);g.i.append(base+I2[k+2]);g.i.append(base+I2[k+1])
					else: g.i.append(base+I2[k]);g.i.append(base+I2[k+1]);g.i.append(base+I2[k+2])
		var am:=ArrayMesh.new()
		for key in order:
			var g:Dictionary=groups[key];var arr:=[];arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX]=g.v;arr[Mesh.ARRAY_INDEX]=g.i
			if g.has[0]: arr[Mesh.ARRAY_NORMAL]=g.n
			if g.has[1]: arr[Mesh.ARRAY_TANGENT]=g.tg
			if g.has[2]: arr[Mesh.ARRAY_TEX_UV]=g.uv
			if g.has[3]: arr[Mesh.ARRAY_TEX_UV2]=g.uv2
			if g.has[4]: arr[Mesh.ARRAY_COLOR]=g.c
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			am.surface_set_material(am.get_surface_count()-1,g.mat)
		t.merged=am
	var mi2:=MeshInstance3D.new();mi2.name="Merged";mi2.mesh=t.merged;inst.add_child(mi2)
	for mi in parts:
		(mi as MeshInstance3D).mesh=null;(mi as Node3D).visible=false

func _add_lights():
	# head/tail light glow quads at the car's nose and back
	var hm:=StandardMaterial3D.new();hm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;hm.albedo_color=Color(2.4,2.3,2.0)
	brake_mat=StandardMaterial3D.new();brake_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;brake_mat.albedo_color=Color(1.6,.05,.05)
	var bike:bool=m.type=="bike"
	for s in ([0.0] if bike else [-1.0,1.0]):
		var q:=MeshInstance3D.new();var qm:=BoxMesh.new();qm.size=Vector3(.32,.12,.04);q.mesh=qm;q.material_override=hm;q.position=Vector3(s*W*.34,.72 if not bike else .9,L/2-.02);body.add_child(q);lights.append(q)
		var b:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(.32,.1,.04);b.mesh=bm;b.material_override=brake_mat;b.position=Vector3(s*W*.36,.8 if not bike else .8,-L/2+.02);body.add_child(b)

# real headlights (one spot light) for the car the player is driving
func set_headlights(on:bool):
	hl_on=on
	if on and hl_spot==null:
		hl_spot=SpotLight3D.new();hl_spot.spot_range=46;hl_spot.spot_angle=34;hl_spot.spot_attenuation=.8;hl_spot.light_energy=3.2;hl_spot.light_color=Color(1,.96,.85)
		hl_spot.shadow_enabled=false;hl_spot.position=Vector3(0,.8,L/2-.1);hl_spot.rotation=Vector3(deg_to_rad(-4),PI,0);body.add_child(hl_spot)
	if hl_spot: hl_spot.visible=on

# apply paint / neon from a tune dict (player cars only)
func apply_tune(t:Dictionary):
	tune=t
	var paint:String=str(t.get("paint",""))
	if paint!="": _paint(Color(paint))
	var neon:String=str(t.get("neon",""))
	if neon_l: neon_l.queue_free();neon_l=null
	if neon_q: neon_q.queue_free();neon_q=null
	if neon!="" and m.type=="car":
		var c:=Color(neon)
		neon_l=OmniLight3D.new();neon_l.light_color=c;neon_l.light_energy=1.1;neon_l.omni_range=maxf(L,3.5)*.7;neon_l.position=Vector3(0,.12,0);neon_l.shadow_enabled=false;body.add_child(neon_l)
		neon_q=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(W*1.05,L*.92);neon_q.mesh=pm
		var nm:=StandardMaterial3D.new();nm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;nm.albedo_color=Color(c.r*2,c.g*2,c.b*2,.55);nm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		var g:=Gradient.new();g.colors=PackedColorArray([Color(1,1,1,1),Color(1,1,1,0)]);var gt:=GradientTexture2D.new();gt.gradient=g;gt.fill=GradientTexture2D.FILL_RADIAL;gt.fill_from=Vector2(.5,.5);gt.fill_to=Vector2(1,.5);nm.albedo_texture=gt
		neon_q.material_override=nm;neon_q.position=Vector3(0,.04,0);neon_q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;body.add_child(neon_q)

# the body paint is the opaque material that covers most of the car's length
func _paint(col:Color):
	var best=null;var best_v:=0.0
	var by:={}
	for mi in body.find_children("*","MeshInstance3D",true,false):
		var mm:MeshInstance3D=mi
		if mm==neon_q or mm.mesh==null: continue
		var ab:=Chars._xf_to(body,mm)*mm.mesh.get_aabb()
		for si in mm.mesh.get_surface_count():
			var mat=mm.get_surface_override_material(si)
			if mat==null: mat=mm.mesh.surface_get_material(si)
			if not (mat is StandardMaterial3D) or (mat as StandardMaterial3D).transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			if not by.has(mat): by[mat]=AABB(ab.position,ab.size)
			else: by[mat]=(by[mat] as AABB).merge(ab)
	for mat in by:
		if str((mat as Resource).resource_name).to_lower().contains("body"): best=mat;break
	if best==null:
		for mat in by:
			var a:AABB=by[mat];var v:=a.size.x*a.size.y*a.size.z
			if v>best_v: best_v=v;best=mat
	if best==null: return
	var nm:StandardMaterial3D=(best as StandardMaterial3D).duplicate();nm.albedo_color=col;nm.metallic=maxf(nm.metallic,.45);nm.roughness=minf(nm.roughness,.35)
	for mi in body.find_children("*","MeshInstance3D",true,false):
		var mm:MeshInstance3D=mi
		if mm.mesh==null: continue
		for si in mm.mesh.get_surface_count():
			var mat=mm.get_surface_override_material(si)
			if mat==null: mat=mm.mesh.surface_get_material(si)
			if mat==best: mm.set_surface_override_material(si,nm)

func set_pose():
	position=Vector3(position.x,city.ground_y(position.x,position.z)*0.0,position.z)
	rotation.y=h

# ---------------- driving v4: gearbox, power oversteer, trail-braking, counter-steer assist, surfaces, drift scoring ----------------
func drive(thr:float,steer:float,hb:bool,dt:float,wet:float)->float:
	if burnt: thr=0;steer=0;hb=true
	var bike:bool=m.type=="bike"
	var pd:=player_driven
	var fx:=sin(h);var fz:=cos(h);var lx:=fz;var lz:=-fx
	var fwd:=vx*fx+vz*fz;var lat:=vx*lx+vz*lz;var pf:=fwd
	surf=City.surface(position.x,position.z)
	var sg:float=[1.0,.93,.62,.5,.86][surf]*grip_k          # grip on road, pavement, grass, sand, lot
	var sd:float=[0.0,.015,.38,.62,.04][surf]        # extra rolling drag
	var mx:float=m.max*pow_k;var ac:float=m.acc*pow_k;var br:float=m.brk
	var eng:=float(tune.get("eng",0));mx*=1.0+.07*eng;ac*=1.0+.13*eng
	br*=1.0+.1*float(tune.get("brk",0))
	boosting=want_boost and bool(tune.get("nitro",false)) and nitro>0.02 and thr>0 and not burnt
	if boosting: ac*=1.8;mx*=1.18;nitro=maxf(0,nitro-dt/3.5)
	elif tune.get("nitro",false): nitro=minf(1,nitro+dt/14.0)
	# --- automatic 5-speed box: pulls harder low in each gear, short torque cut on the shift
	var ratio:=clampf(absf(fwd)/maxf(mx,1.0),0,1.2)
	var g:=clampi(1+int(ratio*5.0),1,5)
	if g!=gear:
		if g>gear and pd: shift_t=.13
		gear=g
	shift_t=maxf(0,shift_t-dt)
	var inband:=clampf(ratio*5.0-float(gear-1),0,1)
	var rpm_t:=.2+(.78 if thr>0 else .5)*inband
	if absf(fwd)<1.5 and thr>0: rpm_t=.3+.6*thr
	rpm=lerpf(rpm,minf(rpm_t,1.0),minf(1,dt*(13.0 if rpm_t>rpm else 6.0)))
	var tq:=(1.2-.46*inband)*(.4 if shift_t>0 else 1.0)
	if thr>0:
		if fwd<-.5: fwd+=br*.25*dt
		else: fwd+=ac*.45*thr*dt*maxf(0,1-pow(fwd/mx,2))*tq
	elif thr<0:
		if fwd>.5: fwd-=br*.25*(1-wet*.3)*dt*(1.0 if surf<2 else .8)
		else: fwd=maxf(-9,fwd-3.6*dt)
	else:
		fwd-=fwd*.03*dt+signf(fwd)*minf(absf(fwd),.5*dt)
	fwd-=fwd*absf(fwd)*.0007*dt
	fwd-=fwd*sd*dt
	if hb: fwd-=signf(fwd)*minf(absf(fwd),3.5*dt)
	var sp0:=absf(fwd)
	var grip_n:float=float(m.grip)*(1-wet*.12)*(1.4+minf(.7,sp0/45))*sg*(1.0+.07*float(tune.get("tyre",0)))
	# --- steering (speed sensitive). The player gets a counter-steer assist when the tail slides.
	var cmd:=steer
	if pd and not bike and sp0>5.0 and absf(lat)>1.0:
		var asst:=clampf(lat/maxf(sp0,6.0)*1.7,-.75,.75)
		cmd=clampf(steer+asst*(1.0 if absf(steer)<.2 else .55),-1,1)
	st_in+=(cmd-st_in)*minf(1,dt*(6.0 if absf(cmd)>absf(st_in) else 11.0))
	var sp:=absf(fwd);var maxs:=(.5 if bike else .62)/(1+sp/21);var target:=st_in*maxs
	steer_a+=(target-steer_a)*minf(1,dt*9)
	var wbase:=maxf(1.2,2*wb);var yw0:=fwd*tan(steer_a)/wbase
	var mu0:=(1.05 if bike else .95)*(1-wet*.28)*sg
	# --- the tail steps out: handbrake, power oversteer (rwd/awd, big steering at speed), trail-braking, loose surfaces
	var stab_e:=stab+.06*float(tune.get("susp",0))
	var lock:=absf(st_in)
	var spf:=clampf((sp0-11.0)/18.0,0,1)                 # nothing happens at parking speeds
	var lt:=0.0
	if hb and not bike: lt=1.0
	elif pd and not bike and sp0>9.0:
		if drv!="fwd" and thr>.55 and lock>.5: lt=clampf((lock-.5)*2.4*thr*spf/stab_e*(1.0 if drv=="rwd" else .6),0,.9)
		if thr<-.4 and lock>.6 and sp0>16.0: lt=maxf(lt,clampf((lock-.6)*2.0*spf/stab_e,0,.6))
		if wet>.3: lt*=1.0+wet*.45
		if surf>=2: lt=maxf(lt,.3)
	loose+=(lt-loose)*minf(1,dt*(9.0 if lt>loose else 2.4))
	if bike: loose=0.0
	var grip:float=1.35+(grip_n-1.35)*pow(1.0-loose,2.0)
	lat*=exp(-grip*dt)
	var yw:=yw0*(1.0+.4*loose)
	var mu:=mu0*(1.0+1.7*loose);var ym:=mu*9.81/maxf(absf(fwd),3)
	if absf(yw)>ym:
		var ex:=absf(yw)-ym;yw=signf(yw)*ym;fwd-=signf(fwd)*minf(absf(fwd),ex*absf(fwd)*.15*dt)
	vx=fx*fwd+lx*lat;vz=fz*fwd+lz*lat;h+=yw*dt
	speed=fwd;slip=absf(lat)+(6.0 if (hb and sp>8) else 0.0)+(6.0 if (thr<0 and fwd>14) else 0.0)+loose*4.0
	slip_ang=atan2(lat,maxf(sp0,.5)) if sp0>1.0 else 0.0
	if yawv!=0:
		h+=yawv*dt;yawv*=exp(-2.6*dt)
		if absf(yawv)<.03: yawv=0
	var rad:=2.4 if m.has("bus") else (.8 if bike else 1.6)
	var nx:=position.x+vx*dt;var nz:=position.z+vz*dt;var v:=Vector2(vx,vz).length();var imp:=0.0
	if not city.solid(nx,nz,rad): position.x=nx;position.z=nz
	elif not city.solid(nx,position.z,rad): position.x=nx;imp=absf(vz);vz*=-.05;vx*=.9
	elif not city.solid(position.x,nz,rad): position.z=nz;imp=absf(vx);vx*=-.05;vz*=.9
	else: imp=v;vx*=-.06;vz*=-.06
	if imp>6 and not bike: yawv=clampf(yawv+(randf()-.5)*imp*.08,-1.8,1.8)
	last_imp=imp
	_drift_score(pd and not bike,sp0,lat,imp,dt)
	var acc:=(fwd-pf)/maxf(dt,1e-3)
	if bike:
		body.rotation.z+=(clampf(-atan(yw*sp/9.81),-.78,.78)-body.rotation.z)*minf(1,dt*6)
	else:
		var tp:=clampf(-acc*.0032,-.07,.07);var tr:=clampf(yw*fwd*.012,-.1,.1)
		vp+=((tp-rp)*75-vp*8)*dt;vr+=((tr-rr_)*60-vr*7)*dt;rp+=vp*dt;rr_+=vr*dt
		if imp>3: vp-=imp*.06;vr+=(randf()-.5)*imp*.05
		if surf>=2 and sp0>6: vp+=(randf()-.5)*sp0*.04;vr+=(randf()-.5)*sp0*.03   # bumpy off-road
		body.rotation.x=rp;body.rotation.z=rr_
	brake_mat.albedo_color=Color(4,.1,.1) if thr<0 or hb else Color(1.2,.04,.04)
	_wheels(dt)
	rotation.y=h
	return imp

# drift scoring: slide angle 11 deg+ at 7 m/s+ builds points and a growing multiplier; a short grace period keeps the chain alive
func _drift_score(on:bool,sp0:float,lat:float,imp:float,dt:float):
	if not on:
		drifting=false;return
	if imp>5.0:
		drift_pts=0.0;drift_mult=1.0;drifting=false;drift_hold=0.0;return
	if sp0>7.0 and absf(slip_ang)>.2 and absf(slip_ang)<1.45:
		drifting=true;drift_hold=1.1
		drift_mult=minf(6.0,drift_mult+dt*.35)
		drift_pts+=absf(lat)*sp0*.9*drift_mult*dt
	else:
		drifting=false;drift_hold-=dt
		if drift_hold<=0.0:
			if drift_pts>40.0: last_drift=drift_pts
			drift_pts=0.0;drift_mult=1.0

func _wheels(dt:float):
	# spin each wheel around its own axle (the axle is the wheel's thinnest axis)
	spin+=speed*dt/maxf(.2,wr)
	var sa:float=-steer_a if m.type=="car" else 0.0   # the model is mirrored for cars
	for w in wheels:
		var n:Node3D=w.n;var b:Basis=w.rest
		if bool(w.front) and sa!=0.0: n.basis=Basis(Vector3.UP,sa)*b*Basis(w.axle,spin)
		else: n.basis=b*Basis(w.axle,spin)

# ---------------- flying (plane) ----------------
var thr_set:=0.0
var pitch:=0.0
var roll:=0.0
var alt:=0.0
func fly(thr_in:float,roll_in:float,pit:float,dt:float)->String:
	thr_set=clampf(thr_set+thr_in*dt*.6,0,1)
	var ground:=alt<=.01
	var tgt:float=thr_set*float(m.max)
	speed+=(tgt-speed)*dt*(.35 if thr_set>speed/float(m.max) else .2)
	if ground:
		speed-=speed*(.9 if thr_set<.05 else .05)*dt;roll*=1-dt*5;h+=roll_in*dt*.8*minf(1,speed/8)
		if speed>27 and (pit>0 or thr_set>.75): pitch=minf(.22,pitch+dt*.45)
		else: pitch=maxf(0,pitch-dt)
	else:
		roll+=(roll_in*.85-roll)*minf(1,dt*2.2);h+=sin(roll)*dt*(.4+speed*.008)
		pitch+=(pit*.9-pitch*.35)*dt;pitch=clampf(pitch,-.6,.7)
		if speed<24: pitch-=dt*.5*(24-speed)/24
	var cp:=cos(pitch);position.x+=sin(h)*cp*speed*dt;position.z+=cos(h)*cp*speed*dt
	var vy:=sin(pitch)*speed
	if not ground and speed<24: vy-=(24-speed)*.6
	var was:=alt;alt=maxf(0,alt+vy*dt)
	if alt<=0 and was>0:
		if speed>48 or absf(roll)>.75 or pitch<-.4: return "هبوط جامد!"
		pitch=0;roll=0
	var on_air:bool=position.x>City.AF.x0 and position.x<City.AF.x1 and position.z>City.AF.z0 and position.z<City.AF.z1
	if alt<1 and not on_air and (absf(position.x)>City.E2 or absf(position.z)>City.E2): return "الطيارة نزلت في المية!"
	if alt<1 and not on_air and city.solid(position.x,position.z,1): return "اتخبطت!"
	for b in city.bld:
		if position.x>b[0] and position.x<b[1] and position.z>b[2] and position.z<b[3] and alt<b[4]: return "اتخبطت في مبنى!"
	position.y=alt;rotation=Vector3(-pitch,h,0);rotation_order=EULER_ORDER_YXZ;body.rotation.z=-roll
	vx=sin(h)*speed;vz=cos(h)*speed
	return ""

# ---------------- traffic AI ----------------
const DV:=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
static func dirs_at(i:int,j:int,back:int)->Array:
	var r:=[]
	for d in 4:
		var ni:int=i+DV[d].x;var nj:int=j+DV[d].y
		if ni>=0 and nj>=0 and ni<=City.N and nj<=City.N and d!=back: r.append(d)
	return r
static func lane_p(i:int,j:int,d:int,t:float)->Vector2:
	var dx:=float(DV[d].x);var dz:=float(DV[d].y)
	return Vector2(City.rc(i)+dx*t+dz*3.6,City.rc(j)+dz*t-dx*3.6)

func ai_init():
	var i:=randi()%(City.N+1);var j:=randi()%(City.N+1);var ds:=dirs_at(i,j,-1);var d:int=ds[randi()%ds.size()]
	var nd:=dirs_at(i+DV[d].x,j+DV[d].y,(d+2)%4)
	ai={"i":i,"j":j,"dir":d,"next":nd[randi()%nd.size()],"t":randf()*City.PITCH*.8,"cruise":8.0 if m.has("bus") else 9.0+randf()*5,"wait":0.0}
	var p:=lane_p(i,j,d,ai.t);position=Vector3(p.x,0,p.y);h=atan2(float(DV[d].x),float(DV[d].y));speed=ai.cruise;rotation.y=h

# like ai_init but on a lane dmin..dmax metres from `near` (falls back to the closest lane beyond dmin)
func ai_init_near(near:Vector3,dmin:float,dmax:float):
	var good:=[];var best:=[];var bd:=INF
	for i in City.N+1:
		for j in City.N+1:
			for d in dirs_at(i,j,-1):
				for t in [.2,.4,.6]:
					var p:=lane_p(i,j,d,t*City.PITCH);var dd:=Vector2(p.x-near.x,p.y-near.z).length()
					if dd>=dmin and dd<=dmax: good.append([i,j,d,t])
					elif dd>dmin and dd<bd: bd=dd;best=[i,j,d,t]
	var c:Array=good[randi()%good.size()] if not good.is_empty() else best
	if c.is_empty(): ai_init();return
	var d:int=c[2];var nd:=dirs_at(int(c[0])+DV[d].x,int(c[1])+DV[d].y,(d+2)%4)
	ai={"i":c[0],"j":c[1],"dir":d,"next":nd[randi()%nd.size()],"t":float(c[3])*City.PITCH,"cruise":9.0+randf()*5,"wait":0.0}
	var p:=lane_p(c[0],c[1],d,ai.t);position=Vector3(p.x,0,p.y);h=atan2(float(DV[d].x),float(DV[d].y));speed=ai.cruise;rotation.y=h

func ai_target(s:float)->Vector2:
	if s<=City.PITCH: return lane_p(ai.i,ai.j,ai.dir,s)
	var dv:Vector2i=DV[ai.dir]
	return lane_p(ai.i+dv.x,ai.j+dv.y,ai.next,s-City.PITCH)

func ai_step(dt:float,blocked:bool):
	var want:float=0.0 if blocked else float(ai.cruise)
	speed=move_toward(speed,want,(9.0 if want<speed else 3.0)*dt)
	ai.t+=speed*dt
	if ai.t>City.PITCH:
		var dv:Vector2i=DV[ai.dir]
		ai.i+=dv.x;ai.j+=dv.y;ai.t-=City.PITCH;var nd:int=ai.next;ai.dir=nd
		var dv2:Vector2i=DV[nd]
		var nn:=dirs_at(ai.i+dv2.x,ai.j+dv2.y,(nd+2)%4);ai.next=nn[randi()%nn.size()]
	var p:=ai_target(ai.t);var q:=ai_target(ai.t+4.0)
	var ph:=Vector2(position.x,position.z)
	position.x=p.x;position.z=p.y
	var dirv:=q-p
	if dirv.length()>.01:
		var th:=atan2(dirv.x,dirv.y)
		h=lerp_angle(h,th,minf(1,dt*6))
	vx=sin(h)*speed;vz=cos(h)*speed
	rotation.y=h
	brake_mat.albedo_color=Color(4,.1,.1) if blocked else Color(1.2,.04,.04)
