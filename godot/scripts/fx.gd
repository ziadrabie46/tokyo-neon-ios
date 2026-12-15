class_name FX extends Node3D
# CPU particle pools drawn with two MultiMeshes (additive glow + alpha smoke), like the web version's GPU points:
# tire smoke, exhaust, crash sparks, explosions, muzzle flashes, bullet tracers, rain splashes,
# cherry-blossom petals, ramen steam and fireworks.

const ADD:=0
const ALPHA:=1
var pools:=[]          # [ {mm,mmi,n,p:PackedVector3Array,v:PackedVector3Array,life,age,size0,size1,col:PackedColorArray,grav,drag,used} ]
var tracers:=[]
var flash_light:OmniLight3D
var flash_t:=0.0
var boom_lights:=[]
var quality:="high"
# skid marks: a ring of flat dark quads that fade away
var skid_mm:MultiMesh
var skid_n:=300
var skid_i:=0
var skid_age:PackedFloat32Array
var skid_a:PackedFloat32Array
var skid_hi:=0

func setup(q:String):
	quality=q
	var n_add:int={"high":2400,"mid":1400,"low":700}.get(q,1400)
	var n_al:int={"high":900,"mid":520,"low":240}.get(q,520)
	pools=[_pool(n_add,true),_pool(n_al,false)]
	for i in 12:
		var m:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(.025,.025,1);m.mesh=bm
		var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(4,3.2,1.6,.9);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;m.visible=false;add_child(m);tracers.append({"m":m,"t":0.0})
	flash_light=OmniLight3D.new();flash_light.light_color=Color("#ffc860");flash_light.omni_range=7;flash_light.light_energy=0;add_child(flash_light)
	_setup_skids()
	for i in 2:
		var l:=OmniLight3D.new();l.light_color=Color("#ff7a2e");l.omni_range=26;l.light_energy=0;add_child(l);boom_lights.append({"l":l,"t":0.0})

func _setup_skids():
	skid_n={"high":300,"mid":200,"low":100}.get(quality,200)
	skid_mm=MultiMesh.new();skid_mm.transform_format=MultiMesh.TRANSFORM_3D;skid_mm.use_colors=true;skid_mm.instance_count=skid_n
	var q:=QuadMesh.new();q.size=Vector2(.26,.75);q.orientation=PlaneMesh.FACE_Y
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.vertex_color_use_as_albedo=true;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.albedo_color=Color(.02,.02,.02,1)
	m.disable_receive_shadows=true;q.material=m;skid_mm.mesh=q
	skid_age=PackedFloat32Array();skid_age.resize(skid_n);skid_a=PackedFloat32Array();skid_a.resize(skid_n)
	for i in skid_n:
		skid_mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO));skid_mm.set_instance_color(i,Color(0,0,0,0));skid_age[i]=99.0
	var mi:=MultiMeshInstance3D.new();mi.multimesh=skid_mm;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mi.extra_cull_margin=16000;add_child(mi)

func skid(p:Vector3,yaw:float,a:float):
	var i:=skid_i;skid_i=(i+1)%skid_n;skid_hi=maxi(skid_hi,i+1)
	skid_mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw),Vector3(p.x,.035,p.z)));skid_age[i]=0.0;skid_a[i]=clampf(a,.1,.7)
	skid_mm.set_instance_color(i,Color(1,1,1,skid_a[i]))

func dust(p:Vector3,amt:float,sand:bool):
	if randf()>amt: return
	var c:=Color(.78,.68,.48,.35) if sand else Color(.45,.4,.3,.3)
	emit(ALPHA,p+Vector3(randf()-.5,.15,randf()-.5)*.6,Vector3(randf()-.5,.6+randf()*.8,randf()-.5)*1.4,randf_range(.8,1.4),.4,2.0,c,-.15,1.4)

func _glow_tex()->ImageTexture:
	var s:=64;var img:=Image.create(s,s,false,Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d:=Vector2(x-s/2.0+.5,y-s/2.0+.5).length()/(s/2.0)
			var a:=clampf(1.0-d,0,1);a=a*a*(3-2*a)
			img.set_pixel(x,y,Color(1,1,1,a))
	return ImageTexture.create_from_image(img)

func _pool(n:int,additive:bool)->Dictionary:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.instance_count=n;mm.visible_instance_count=0
	var q:=QuadMesh.new();q.size=Vector2(1,1)
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.vertex_color_use_as_albedo=true;m.albedo_texture=_glow_tex()
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;m.billboard_keep_scale=true;m.no_depth_test=false
	if additive: m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows=true;q.material=m;mm.mesh=q
	var mmi:=MultiMeshInstance3D.new();mmi.multimesh=mm;mmi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mmi.extra_cull_margin=16000;add_child(mmi)
	var P:={"mm":mm,"n":n,"cur":0,"hi":0}
	for k in ["p","v"]:
		var a:=PackedVector3Array();a.resize(n);P[k]=a
	for k in ["life","age","s0","s1","g","dr"]:
		var a:=PackedFloat32Array();a.resize(n);P[k]=a
	var c:=PackedColorArray();c.resize(n);P["c"]=c
	return P

# spawn one particle; blend ADD or ALPHA (fixed-size ring buffer, oldest gets replaced)
func emit(blend:int,pos:Vector3,vel:Vector3,life:float,s0:float,s1:float,col:Color,grav:=0.0,drag:=0.0):
	var P:Dictionary=pools[blend];var i:int=P.cur
	P.cur=(i+1)%int(P.n);P.hi=maxi(int(P.hi),i+1)
	P.p[i]=pos;P.v[i]=vel;P.life[i]=life;P.age[i]=0.0;P.s0[i]=s0;P.s1[i]=s1;P.c[i]=col;P.g[i]=grav;P.dr[i]=drag

func _process(dt:float):
	for i in skid_hi:
		if skid_age[i]>=30.0: continue
		skid_age[i]+=dt
		var f:=skid_age[i]/30.0
		skid_mm.set_instance_color(i,Color(1,1,1,skid_a[i]*(1.0-f)*(1.0-f)))
		if skid_age[i]>=30.0: skid_mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO))
	for P in pools:
		var mm:MultiMesh=P.mm;var hi:int=P.hi
		var pp:PackedVector3Array=P.p;var vv:PackedVector3Array=P.v;var age:PackedFloat32Array=P.age;var life:PackedFloat32Array=P.life
		var g:PackedFloat32Array=P.g;var dr:PackedFloat32Array=P.dr;var s0:PackedFloat32Array=P.s0;var s1:PackedFloat32Array=P.s1;var cc:PackedColorArray=P.c
		var k:=0;var top:=0
		for j in hi:
			if age[j]>=life[j]: continue
			age[j]+=dt
			if age[j]>=life[j]: continue
			top=j+1
			var v:=vv[j];v.y-=g[j]*dt;v*=exp(-dr[j]*dt);vv[j]=v;pp[j]+=v*dt
			var f:=age[j]/life[j];var s:=lerpf(s0[j],s1[j],f)
			mm.set_instance_transform(k,Transform3D(Basis.from_scale(Vector3(s,s,s)),pp[j]))
			var c:=cc[j];c.a*=(1.0-f)*minf(1.0,age[j]*12.0+.3)
			mm.set_instance_color(k,c);k+=1
		mm.visible_instance_count=k
		P.p=pp;P.v=vv;P.age=age
		if int(P.cur)<top: top=maxi(top,int(P.cur))
		P.hi=maxi(top,int(P.cur)) if top>0 else int(P.cur)
	for t in tracers:
		if t.t>0:
			t.t-=dt
			if t.t<=0: (t.m as MeshInstance3D).visible=false
	if flash_t>0:
		flash_t-=dt;flash_light.light_energy=maxf(0,flash_t/.06)*6.0
	for b in boom_lights:
		if b.t>0:
			b.t-=dt;(b.l as OmniLight3D).light_energy=maxf(0,b.t)*14.0

# ---------------- effect presets ----------------
func muzzle(p:Vector3,dir:Vector3):
	emit(ADD,p,dir*2,.06,.35,.5,Color(4,2.6,1.2));emit(ADD,p+dir*.15,dir*4,.05,.25,.1,Color(4,3,1.5))
	flash_light.global_position=p;flash_t=.06

func tracer(a:Vector3,b:Vector3):
	for t in tracers:
		if t.t<=0:
			var m:MeshInstance3D=t.m;var L:=a.distance_to(b)
			if L<.5: return
			var k:=randf_range(.2,.5);var s:=a.lerp(b,k*.4)
			m.global_position=(s+b)/2;m.look_at_from_position((s+b)/2,b,Vector3.UP if absf((b-a).normalized().y)<.98 else Vector3.RIGHT);m.scale=Vector3(1,1,s.distance_to(b))
			m.visible=true;t.t=.05;return

func impact(p:Vector3,blood:bool):
	if blood:
		for i in 6: emit(ALPHA,p,Vector3(randf()-.5,randf()*.8,randf()-.5)*2.4,.35,.08,.22,Color(.55,.02,.02,.9),6.0,1.0)
	else:
		for i in 5: emit(ADD,p,Vector3(randf()-.5,randf()*.9,randf()-.5)*5,.22,.08,.02,Color(4,2.8,1.2),9.0,1.0)
		emit(ALPHA,p,Vector3(0,.4,0),.5,.15,.5,Color(.6,.58,.55,.5))

func sparks(p:Vector3,n:int,force:float):
	for i in n: emit(ADD,p+Vector3(0,.4,0),Vector3(randf()-.5,randf()*.7+.1,randf()-.5)*force,randf_range(.25,.6),.1,.02,Color(4,2.4,.8),12.0,.6)

func tire_smoke(p:Vector3,amt:float,wet:float):
	if randf()>amt: return
	var c:=Color(.85,.85,.88,.38) if wet<.3 else Color(.8,.86,.95,.3)
	emit(ALPHA,p+Vector3(randf()-.5,.2,randf()-.5)*.5,Vector3(randf()-.5,.8+randf(),randf()-.5)*1.2,randf_range(1.1,1.8),.5,2.6,c,-.2,1.2)

func exhaust(p:Vector3,dir:Vector3):
	emit(ALPHA,p,dir*1.5+Vector3(0,.3,0),.8,.15,.7,Color(.5,.5,.55,.18),-.1,1.5)

func explosion(p:Vector3):
	for i in 70:
		var d:=Vector3(randf()-.5,randf()*.8,randf()-.5).normalized()*randf_range(4,16)
		emit(ADD,p+Vector3(0,.8,0),d,randf_range(.4,1.0),1.4,.3,Color(4,1.6+randf(),.4),4.0,2.0)
	for i in 40:
		emit(ALPHA,p+Vector3(randf()-.5,1+randf(),randf()-.5)*2,Vector3(randf()-.5,1.5+randf()*2,randf()-.5)*2.4,randf_range(2,3.5),1.5,6.0,Color(.12,.11,.11,.6),-.4,.8)
	sparks(p,30,18.0)
	for b in boom_lights:
		if b.t<=0: (b.l as OmniLight3D).global_position=p+Vector3(0,2,0);b.t=1.0;break

func splash(p:Vector3):
	emit(ALPHA,p,Vector3(randf()-.5,1.8,randf()-.5),.25,.06,.18,Color(.8,.85,1,.45),9.0,0.0)

func petal(p:Vector3):
	emit(ALPHA,p,Vector3(randf()-.5+.6,-.5,randf()-.5),randf_range(5,8),.16,.14,Color(1,.7,.85,.95),.05,.3)

func steam(p:Vector3):
	emit(ALPHA,p,Vector3((randf()-.5)*.3,.9+randf()*.4,(randf()-.5)*.3),randf_range(2,3),1.2,4.6,Color(.82,.82,.85,.16),-.05,.4)

const FWC:=["#ff2e88","#29e7ff","#ffd23f","#8dff6a","#b56bff","#ffffff","#ff7a2e"]
func firework(p:Vector3):
	var c1:=Color(FWC[randi()%FWC.size()])*4.5;var c2:=Color(FWC[randi()%FWC.size()])*4.5;c1.a=1;c2.a=1
	var sp:=randf_range(22,34);var n:int={"high":140,"mid":90,"low":50}.get(quality,90)
	for i in n:
		var u:=randf()*2-1;var a:=randf()*TAU;var r:=sqrt(1-u*u)
		emit(ADD,p,Vector3(r*cos(a),u,r*sin(a))*sp*randf_range(.85,1.15),randf_range(1.8,2.6),3.4,1.1,c1 if i%2 else c2,6.0,1.05)
	for b in boom_lights:
		if b.t<=0: (b.l as OmniLight3D).global_position=p;b.t=.6;break
