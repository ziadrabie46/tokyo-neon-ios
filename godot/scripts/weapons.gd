class_name Weapons extends Node3D
# Guns & melee (same stats as the web version), aiming with arm IK, shooting, enemies (gangs / cops),
# player health & armour, "wasted", the shooting range and the combat missions' waves.

const WDEF:={
	"pistol":{"m":"w_pistol","n":"مسدس 9 ملي","pr":2500,"dmg":28,"rate":.24,"mag":15,"box":30,"boxPr":300,"sp":.016,"rng":90,"two":false,"rl":1.2,"snd":1.0},
	"deagle":{"m":"w_deagle","n":"مسدس تقيل","pr":7500,"dmg":62,"rate":.5,"mag":7,"box":14,"boxPr":500,"sp":.012,"rng":110,"two":false,"rl":1.5,"snd":1.5},
	"smg":{"m":"w_smg","n":"رشاش صغير","pr":12000,"dmg":17,"rate":.075,"mag":30,"box":60,"boxPr":600,"sp":.038,"rng":70,"two":true,"auto":true,"rl":1.7,"snd":.85},
	"shotgun":{"m":"w_shotgun","n":"شوتجن","pr":16000,"dmg":16,"pel":8,"rate":.85,"mag":6,"box":12,"boxPr":500,"sp":.07,"rng":35,"two":true,"rl":2.3,"snd":1.9},
	"bat":{"m":"bat","n":"مضرب بيسبول","pr":1200,"dmg":45,"rate":.6,"mag":1,"box":0,"boxPr":0,"sp":0.0,"rng":2.0,"two":false,"rl":0.0,"snd":0.0,"melee":true},
	"knife":{"m":"knife","n":"سكينة","pr":2000,"dmg":65,"rate":.45,"mag":1,"box":0,"boxPr":0,"sp":0.0,"rng":1.8,"two":false,"rl":0.0,"snd":0.0,"melee":true},
	"rifle":{"m":"w_rifle","n":"بندقية آلية","pr":26000,"dmg":31,"rate":.1,"mag":30,"box":60,"boxPr":900,"sp":.02,"rng":140,"two":true,"auto":true,"rl":2.0,"snd":1.3}}
const GUNCFG:={"w_pistol":{"len":.19,"gz":.22,"gy":.62,"fz":.2,"fy":.45},"w_deagle":{"len":.27,"gz":.2,"gy":.62,"fz":.2,"fy":.45},"w_smg":{"len":.56,"gz":.4,"gy":.45,"fz":.68,"fy":.55},
	"w_shotgun":{"len":.98,"gz":.15,"gy":.36,"fz":.6,"fy":.5},"w_rifle":{"len":.88,"gz":.36,"gy":.45,"fz":.62,"fy":.5}}
const THUGS:=["dude","gordon","peter","paul","andrew"]

var main:Node
var city:City
var fx:FX
var tpl:={}            # prepared gun templates
var gun:Node3D         # gun in the player's hands
var gun_k:=""
var mod:AimMod
var mod_sk:Skeleton3D
var cd:=0.0
var rl:=0.0
var rl_k:=""
var last_shot:=-9.0
var trig:=false
var hurt_t:=-9.0
var hit_t:=-9.0
var dead:=false
var heat:=0.0
var punch_t:=0.0
var kick:=0.0
var tm:=0.0
var aim_t=null
var dbg_dir:=Vector3.ZERO   # dev: force the aim direction
var aim_tt:=-9.0
var enemies:=[]
var targets:=[]        # shooting-range targets {n,x,y,z,on,t,k}
var hud:Control
var xh:Control
var l_wp:Label
var l_am:Label
var ar_bg:ColorRect
var hp_bar:ColorRect
var ar_bar:ColorRect
var hurt_fx:ColorRect
var icons:={}          # weapon -> ViewportTexture rendered from the real model
var wbox:VBoxContainer
var wbars:Control
var wbar:HBoxContainer # weapon strip on the HUD (fists + 2 slots)
var wbar_sig:=""

func setup(m:Node,c:City,f:FX):
	main=m;city=c;fx=f
	_state()
	_hud()

static func st()->Dictionary:
	return G.wp

func _state():
	if typeof(G.wp)!=TYPE_DICTIONARY or not G.wp.has("own"): G.wp={"own":{},"sl":["",""],"cur":0}

# ---------------------------------------------------------------- gun models
func gun_mesh(k:String)->Node3D:
	var W:Dictionary=WDEF[k]
	if W.get("melee",false): return _melee_mesh(k)
	var id:String=W.m
	if not tpl.has(id): tpl[id]=_prep_gun(id)
	var T:Node3D=tpl[id]
	if not T: return null
	var g:Node3D=T.duplicate();for mk in T.get_meta_list(): g.set_meta(mk,T.get_meta(mk))
	return g

func _prep_gun(id:String)->Node3D:
	var cfg:Dictionary=GUNCFG.get(id,{});if cfg.is_empty(): return null
	var ps:PackedScene=load("res://models/%s.glb"%id);if not ps: return null
	var src:Node3D=ps.instantiate()
	var inst:=_bake(src);src.free()
	# all vertices in the model's root space
	var pts:=PackedVector3Array()
	for mi in inst.get_children():
		var m:MeshInstance3D=mi
		for si in m.mesh.get_surface_count():
			var arr:=m.mesh.surface_get_arrays(si);var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			pts.append_array(v)
	if pts.is_empty(): return null
	var lo:=pts[0];var hi:=pts[0]
	for p in pts: lo=lo.min(p);hi=hi.max(p)
	var sz:=hi-lo;var ax:=[0,1,2];ax.sort_custom(func(a,b): return sz[a]>sz[b])
	var L:int=ax[0];var U:int=ax[1];var len:float=sz[L]
	var hA:=Vector2(1e9,-1e9);var hB:=Vector2(1e9,-1e9);var sum:=0.0
	for p in pts:
		var t:float=(p[L]-lo[L])/len
		if t<.12: hA=Vector2(minf(hA.x,p[U]),maxf(hA.y,p[U]))
		if t>.88: hB=Vector2(minf(hB.x,p[U]),maxf(hB.y,p[U]))
		sum+=p[U]
	var muz:=1.0 if (hB.y-hB.x)<(hA.y-hA.x) else -1.0
	var cU:=(lo[U]+hi[U])/2;var up_s:=1.0 if sum/pts.size()>cU else -1.0
	var fw:=Vector3.ZERO;fw[L]=muz;var up:=Vector3.ZERO;up[U]=up_s
	var B:=Basis(up.cross(fw),up,fw)    # gun -> model
	var M:=B.transposed()                # model -> gun
	var s:float=float(cfg.len)/len;var c:=(lo+hi)/2
	# bounds in gun space
	var tlo:=Vector3(1e9,1e9,1e9);var thi:=-tlo
	for p in pts:
		var q:=M*(p-c)*s;tlo=tlo.min(q);thi=thi.max(q)
	var hy:=thi.y-tlo.y;var lz:=thi.z-tlo.z
	var gp:=Vector3(0,tlo.y+hy*float(cfg.gy),tlo.z+lz*float(cfg.gz))
	inst.transform=Transform3D(M.scaled(Vector3(s,s,s)),-(M*c)*s-gp)
	for mi in inst.find_children("*","MeshInstance3D",true,false): (mi as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var G3:=Node3D.new();G3.add_child(inst)
	G3.set_meta("stock",Vector3(0,0,tlo.z-gp.z));G3.set_meta("muzzle",Vector3(0,thi.y-gp.y-hy*.25,thi.z-gp.z))
	G3.set_meta("fore",Vector3(0,tlo.y+hy*float(cfg.fy)-gp.y,tlo.z+lz*float(cfg.fz)-gp.z))
	return G3

# skinned glb -> static meshes in the model's root space (applies bind poses like three.js boneTransform)
func _bake(src:Node3D)->Node3D:
	var out:=Node3D.new()
	for mi in src.find_children("*","MeshInstance3D",true,false):
		var m:MeshInstance3D=mi;if not m.mesh: continue
		var X:=Chars._xf_to(src,m)
		var sk:Skeleton3D=m.get_node_or_null(m.skeleton) as Skeleton3D if m.skin else null
		var XS:=Chars._xf_to(src,sk) if sk else X
		var mats:=[]   # per bind: skeleton-space matrix
		if sk and m.skin:
			for bi in m.skin.get_bind_count():
				var bone:=m.skin.get_bind_bone(bi)
				if bone<0: bone=sk.find_bone(m.skin.get_bind_name(bi))
				mats.append(sk.get_bone_global_pose(maxi(bone,0))*m.skin.get_bind_pose(bi))
		var am:=ArrayMesh.new()
		for si in m.mesh.get_surface_count():
			var arr:=m.mesh.surface_get_arrays(si)
			var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var nr=arr[Mesh.ARRAY_NORMAL]
			var bo=arr[Mesh.ARRAY_BONES];var we=arr[Mesh.ARRAY_WEIGHTS]
			var nv:=PackedVector3Array();nv.resize(v.size());var nn:=PackedVector3Array();nn.resize(v.size())
			var per:int=(we.size()/v.size()) if we!=null and v.size()>0 else 0
			for i in v.size():
				var p:=v[i];var n:Vector3=nr[i] if nr!=null else Vector3.UP
				if mats.size() and per>0:
					var acc:=Vector3.ZERO;var accn:=Vector3.ZERO;var tw:=0.0
					for j in per:
						var w:float=we[i*per+j]
						if w<=0: continue
						var T:Transform3D=mats[mini(int(bo[i*per+j]),mats.size()-1)];acc+=T*p*w;accn+=(T.basis*n)*w;tw+=w
					if tw>0: p=acc/tw;n=accn
					p=XS*p;n=XS.basis*n
				else: p=X*p;n=X.basis*n
				nv[i]=p;nn[i]=n.normalized()
			var na:=[];na.resize(Mesh.ARRAY_MAX)
			na[Mesh.ARRAY_VERTEX]=nv;na[Mesh.ARRAY_NORMAL]=nn;na[Mesh.ARRAY_TEX_UV]=arr[Mesh.ARRAY_TEX_UV];na[Mesh.ARRAY_INDEX]=arr[Mesh.ARRAY_INDEX]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,na)
			var mat:Material=m.get_active_material(si)
			if mat: am.surface_set_material(si,mat)
		var o:=MeshInstance3D.new();o.mesh=am;out.add_child(o)
	return out

func _melee_mesh(k:String)->Node3D:
	var g:=Node3D.new()
	if k=="bat":
		var m:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=.035;cm.bottom_radius=.018;cm.height=.84;m.mesh=cm
		var mt:=StandardMaterial3D.new();mt.albedo_color=Color("#b07a40");mt.roughness=.6;m.material_override=mt;m.rotation.x=PI/2;m.position.z=.36;g.add_child(m)
	else:
		var h:=MeshInstance3D.new();var hb:=BoxMesh.new();hb.size=Vector3(.03,.03,.11);h.mesh=hb;var hm:=StandardMaterial3D.new();hm.albedo_color=Color(.1,.1,.1);h.material_override=hm;g.add_child(h)
		var b:=MeshInstance3D.new();var bb:=PrismMesh.new();bb.size=Vector3(.008,.2,.035);b.mesh=bb;var bmm:=StandardMaterial3D.new();bmm.albedo_color=Color(.85,.86,.9);bmm.metallic=.9;bmm.roughness=.2;b.material_override=bmm;b.rotation.x=PI/2;b.position.z=.15;g.add_child(b)
	g.set_meta("muzzle",Vector3(0,0,.7));g.set_meta("fore",Vector3.ZERO);g.set_meta("stock",Vector3.ZERO)
	return g

# ---------------------------------------------------------------- state helpers
func cur_w()->String:
	var w:=st();var c:int=int(w.cur)
	if c<=0: return ""
	var k:String=str(w.sl[c-1])
	return k if k!="" and w.own.has(k) else ""

func can_hold()->bool:
	var I=main.interiors.inside if main.interiors else null
	return not main.player.car and not main.in_dialog and not dead and main.player.seat==null and (I==null or I.kind=="guns")

func drawn()->bool: return cur_w()!="" and can_hold()
func aiming()->bool: return drawn() and (main.IN.get("aim",false) or main.IN.get("fire",false) or tm-last_shot<.7)

func give(k:String,ammo:=-1):
	var w:=st();var W:Dictionary=WDEF[k]
	if not w.own.has(k): w.own[k]={"mg":int(W.mag),"am":int(W.box) if ammo<0 else ammo}
	else: w.own[k].am=int(w.own[k].am)+(int(W.box) if ammo<0 else ammo)
	var slot:=1 if bool(W.two) else 0
	if str(w.sl[slot])=="" or not w.own.has(str(w.sl[slot])): w.sl[slot]=k

func cycle():
	var w:=st();var opts:=[0]
	for i in 2:
		var k:String=str(w.sl[i])
		if k!="" and w.own.has(k): opts.append(i+1)
	if opts.size()<2: main.msg("معاكش سلاح","اشتري من محل السلاح في أكيهابارا (المسدس الأحمر على الخريطة)",2.4);return
	w.cur=opts[(opts.find(int(w.cur))+1)%opts.size()];rl=0;main.sfx("click")
	var k:=cur_w()
	main.msg(str(WDEF[k].n) if k!="" else "شِلت السلاح",("%d / %d"%[int(w.own[k].mg),int(w.own[k].am)]) if k!="" and not WDEF[k].get("melee",false) else "",1.1)

func reload():
	var k:=cur_w();if k=="" or rl>0 or WDEF[k].get("melee",false): return
	var s:Dictionary=st().own[k];var W:Dictionary=WDEF[k]
	if int(s.mg)>=int(W.mag) or int(s.am)<=0: return
	rl=float(W.rl);rl_k=k;main.sfx("reload")

func _finish_reload():
	if not st().own.has(rl_k): return
	var s:Dictionary=st().own[rl_k];var n:=mini(int(WDEF[rl_k].mag)-int(s.mg),int(s.am));s.mg=int(s.mg)+n;s.am=int(s.am)-n

# ---------------------------------------------------------------- frame
func update(dt:float):
	tm+=dt;cd-=dt;kick*=exp(-dt*9);heat=maxf(0,heat-dt*.3)
	if rl>0:
		rl-=dt
		if rl<=0: _finish_reload()
	var P:Player=main.player
	# (re)attach the aim modifier to the player's current skeleton
	var sk:=Chars.skel_of(P.model) if P.model else null
	if sk!=mod_sk:
		mod_sk=sk;mod=null
		if sk: mod=AimMod.new();mod.active=false;sk.add_child(mod)
	var k:=cur_w() if drawn() else ""
	if k!=gun_k:
		if gun: gun.queue_free()
		gun=gun_mesh(k) if k!="" else null
		if gun: main.world.add_child(gun)
		gun_k=k
	var want:bool=main.IN.get("fire",false)
	# drive-by with one-handed guns
	if k=="" and P.car and P.car.m.type!="plane":
		var dk:=cur_w()
		if dk!="" and not WDEF[dk].get("melee",false) and not WDEF[dk].two and want and cd<=0 and (WDEF[dk].get("auto",false) or not trig): shoot()
	if k!="":
		var W:Dictionary=WDEF[k]
		if want and cd<=0 and (W.get("auto",false) or not trig): shoot()
		var s:Dictionary=st().own[k]
		if not W.get("melee",false) and int(s.mg)<=0 and int(s.am)>0 and rl<=0: reload()
	elif want and not trig and not P.car and can_hold() and cd<=0 and main.started and not main.in_dialog: _punch()
	trig=want
	_pose(dt)
	_update_enemies(dt)
	_update_range(dt)
	# health regen + medkits
	if tm-hurt_t>7 and G.hp<60 and G.hp>0: G.hp=minf(60,G.hp+dt*3)
	if G.hp<35 and G.hp>0 and int(G.med)>0: G.med=int(G.med)-1;G.hp=minf(100,G.hp+50);main.msg("استخدمت شنطة إسعافات","+50 صحة · فاضل %d"%int(G.med),1.8)
	_hud_update(dt)

# arms + gun placement for the player
func _pose(dt:float):
	var P:Player=main.player
	if not mod: return
	punch_t=maxf(0,punch_t-dt)
	var holding:=gun!=null
	mod.active=(holding or punch_t>0) and P.model.visible
	if not mod.active: return
	var cam:Camera3D=main.cam
	var am:=aiming()
	var d:Vector3
	if am:
		if aim_t!=null and tm-aim_tt<.8: d=((aim_t as Vector3)-(P.position+Vector3(0,1.4,0))).normalized()
		else:
			var tgt:=cam.global_position-cam.global_basis.z*30.0;d=(tgt-(P.position+Vector3(0,1.4,0))).normalized()
	else:
		var c:=cos(.7);d=Vector3(sin(P.yaw)*c,-sin(.7),cos(P.yaw)*c)
	if dbg_dir!=Vector3.ZERO and am: d=dbg_dir.normalized()
	var W:Dictionary=WDEF[gun_k] if holding else {"two":false}
	_place(mod,gun,P.model,d,bool(W.two),not am,P.yaw)
	if punch_t>0:
		var sh:=_bone_world(mod_sk,mod.rig.get("armR",-1))
		var f:=Vector3(sin(P.yaw),0,cos(P.yaw));var k2:=sin((1.0-punch_t/.3)*PI)
		mod.swing=sh+f*(.25+.45*k2)+Vector3(0,-.05,0);mod.use_left=false
	else: mod.swing=Vector3.ZERO;mod.use_left=true
	if holding and WDEF[gun_k].get("melee",false):
		mod.use_left=false
		if punch_t>0:
			var sh2:=_bone_world(mod_sk,mod.rig.get("armR",-1));var f2:=Vector3(sin(P.yaw),0,cos(P.yaw));var r2:=Vector3(f2.z,0,-f2.x)
			var a:=(1.0-punch_t/.3)
			mod.swing=sh2+f2*.45+r2*lerpf(.5,-.4,a)+Vector3(0,lerpf(.3,-.2,a),0)
			gun.global_transform=Transform3D(Basis.looking_at((f2+r2*lerpf(-1,1,a)).normalized(),Vector3.UP,true),mod.swing)

func _bone_world(sk:Skeleton3D,b:int)->Vector3:
	if not sk or b<0: return Vector3.ZERO
	return sk.global_transform*sk.get_bone_global_pose(b).origin

# set IK targets + gun transform for a character; d = aim dir
func _place(m:AimMod,g:Node3D,_root:Node3D,d:Vector3,two:bool,low:bool,yaw:float):
	var sk:=m.get_skeleton();if not sk or not m.rig.has("armR"): return
	var sR:=_bone_world(sk,m.rig.armR);var sL:=_bone_world(sk,m.rig.get("armL",m.rig.armR));var mid:=(sR+sL)*.5
	var rg:=d.cross(Vector3.UP).normalized();var up:=rg.cross(d).normalized()
	var Gp:Vector3
	if two: Gp=sR+d*((-float((g.get_meta("stock",Vector3(0,0,-.3)) as Vector3).z) if g else .3)+.03)-up*.08-rg*.07
	else: Gp=mid+d*(.36 if low else .52)+up*(-.06 if low else .02)+rg*.03
	m.aim_dir=d;m.two=two
	var face:=Vector3(sin(yaw),0,cos(yaw));m.twist=clampf(wrapf(atan2(d.x,d.z)-atan2(face.x,face.z),-PI,PI),-.8,.8)
	m.grip_r=Gp-d*.075+up*.015
	if g:
		g.global_transform=Transform3D(Basis.looking_at(d,up if absf(d.y)<.99 else Vector3.FORWARD,true),Gp)
		if two and not low: m.grip_l=g.global_transform*(g.get_meta("fore",Vector3.ZERO) as Vector3)-d*.05-up*.02
		else: m.grip_l=Gp-rg*.045-d*.06-up*.03
		g.visible=main.player.model.visible if m==mod else true
	else: m.grip_l=Gp-rg*.045-d*.06-up*.03

# ---------------------------------------------------------------- shooting
func shoot():
	var k:=cur_w();if k=="": return
	var W:Dictionary=WDEF[k];var s:Dictionary=st().own[k]
	if rl>0 or cd>0: return
	if W.get("melee",false):
		if not main.player.car: _melee(W)
		return
	if int(s.mg)<=0:
		if int(s.am)>0: reload()
		else: main.sfx("click");main.msg("الذخيرة خلصت","اشتري ذخيرة من محل السلاح",1.8)
		cd=.25;return
	if not (main.missions.active() and main.missions.cur.kind=="range"): s.mg=int(s.mg)-1
	cd=float(W.rate);last_shot=tm
	var cam:Camera3D=main.cam;var o:=cam.global_position;var dir:=-cam.global_basis.z
	var t_aim=_auto_aim(o,dir)
	if t_aim!=null: dir=((t_aim as Vector3)-o).normalized();aim_t=t_aim;aim_tt=tm
	var P:Player=main.player
	var muz:Vector3=gun.global_transform*(gun.get_meta("muzzle") as Vector3) if gun else P.position+Vector3(0,1.4,0)
	var t0:=o.distance_to(P.position+Vector3(0,1.3,0))+(.45 if not P.car else P.car.L*.6)
	for n in int(W.get("pel",1)):
		var d:=(dir+Vector3(randf()-.5,randf()-.5,randf()-.5)*float(W.sp)*2).normalized()
		var h:=_trace(o,d,float(W.rng),t0)
		var end:=o+d*float(h.t)
		fx.tracer(muz,end)
		if main.online.active: main.online.send_shot(muz,end,k)
		match h.kind:
			"rp": main.online.hit_remote(h,float(W.dmg),k);fx.impact(end,true)
			"en": _dmg_en(h.o,float(W.dmg)*(2.0 if float(h.y)>float(h.o.head) else 1.0),d);hit_t=tm;fx.impact(end,true)
			"ped": main.peds.kill(h.o,d);fx.impact(end,true);main.sfx("thud")
			"rt": _hit_target(h.o)
			"wall": fx.impact(end,false)
			"car":
				var c:Vehicle=h.o;fx.impact(end,false);c.hp-=float(W.dmg)*.22
				if not c.ai.is_empty(): c.ai.cruise=maxf(float(c.ai.get("cruise",12)),22.0)
				if c.hp<=0: main._explode(c)
		if h.kind=="ped" and not (main.missions.active() and main.missions.cur.get("combat",false)): main.missions.add_star(2)
	fx.muzzle(muz,dir)
	main.sfx("shot");kick=minf(.12,kick+.014*float(W.snd));main.player.shake=maxf(main.player.shake,.02*float(W.snd))
	main.peds.panic(P.position,45.0)
	var inside=main.interiors.inside
	if inside==null and not (main.missions.active() and main.missions.cur.get("combat",false) and main.missions.cur.get("st",false)):
		heat+=float(W.snd)
		if heat>7 or (heat>1.5 and main.peds.near_count(P.position,40.0)>0): main.missions.add_star(1);heat=0

func _auto_aim(o:Vector3,d:Vector3):
	var lim:=.22 if main.touch else .05;var best=null;var bs:=lim
	var cand:=[]
	for e in enemies:
		if e.dead: continue
		cand.append(Vector3(e.x,1.2*float(e.s),e.z));cand.append(Vector3(e.x,1.58*float(e.s),e.z))
	if main.touch:
		for r in targets:
			if r.on: cand.append(Vector3(r.x,r.y,r.z))
	for p in cand:
		var v:Vector3=p-o;var L:=v.length()
		if L>65 or L<.5: continue
		var a:=acos(clampf(v.normalized().dot(d),-1,1))
		if a<bs: bs=a;best=p
	return best

func _ray_cap(o:Vector3,d:Vector3,cx:float,cz:float,y0:float,y1:float,r:float):
	var ox:=o.x-cx;var oz:=o.z-cz;var a:=d.x*d.x+d.z*d.z
	if a<1e-6: return null
	var b:=2*(ox*d.x+oz*d.z);var c:=ox*ox+oz*oz-r*r;var q:=b*b-4*a*c
	if q<0: return null
	var t:=(-b-sqrt(q))/(2*a)
	if t<0: return null
	var y:=o.y+d.y*t
	if y<y0 or y>y1: return null
	return [t,y]

func _wall_t(o:Vector3,d:Vector3,maxt:float):
	var gt:=-o.y/d.y if d.y<-1e-3 else 1e9;var lim:=minf(maxt,gt)
	var I=main.interiors.inside
	if I!=null:
		var t:=.5
		while t<lim:
			var p:=o+d*t
			if absf(p.x-float(I.ox))>float(I.w)/2 or absf(p.z-float(I.oz))>float(I.d)/2 or p.y>float(I.h): return t
			t+=.4
	else:
		var t:=1.0
		while t<lim:
			var p:=o+d*t
			if p.y>14: break
			if city.solid(p.x,p.z,.05): return t
			t+=.7
	return lim if lim<maxt else null

func _trace(o:Vector3,d:Vector3,mx:float,t0:float)->Dictionary:
	var best:={"kind":"none","t":mx}
	var wt=_wall_t(o,d,mx)
	if wt!=null and float(wt)<float(best.t): best={"kind":"wall","t":wt}
	for e in enemies:
		if e.dead: continue
		var h=_ray_cap(o,d,e.x,e.z,0,1.8*float(e.s),.36)
		if h!=null and h[0]>t0 and h[0]<float(best.t): best={"kind":"en","t":h[0],"o":e,"y":h[1]}
	if main.interiors.inside==null:
		for p in main.peds.list:
			if p.down>0 or not (p.m as Node3D).visible: continue
			var g:Vector3=(p.m as Node3D).position
			if absf(g.x-o.x)>mx or absf(g.z-o.z)>mx: continue
			var h=_ray_cap(o,d,g.x,g.z,0,1.75,.32)
			if h!=null and h[0]>t0 and h[0]<float(best.t): best={"kind":"ped","t":h[0],"o":p,"y":h[1]}
	if main.interiors.inside==null:
		for v in main.cars:
			var c:Vehicle=v
			if c==main.player.car or c.burnt or not c.visible or c.m.type=="plane": continue
			if absf(c.position.x-o.x)>mx or absf(c.position.z-o.z)>mx: continue
			var t=_ray_box(o,d,c)
			if t!=null and float(t)>t0 and float(t)<float(best.t): best={"kind":"car","t":t,"o":c,"y":0.0}
	for r in targets:
		if not r.on or absf(d.z)<1e-4: continue
		var t:float=(float(r.z)-o.z)/d.z
		if t<t0 or t>float(best.t): continue
		var x:=o.x+d.x*t;var y:=o.y+d.y*t
		if Vector2(x-float(r.x),y-float(r.y)).length()<float(r.r): best={"kind":"rt","t":t,"o":r,"y":y}
	if main.online.active:
		var rp=main.online.trace(o,d,mx,t0,float(best.t))
		if rp!=null: best=rp
	return best

# ray vs the car's box (local frame: x = width, z = length, y 0..1.6)
func _ray_box(o:Vector3,d:Vector3,c:Vehicle):
	var b:=Basis(Vector3.UP,c.h).inverse();var lo:Vector3=b*(o-c.position);var ld:Vector3=b*d
	var mn:=Vector3(-c.W/2,0,-c.L/2);var mxv:=Vector3(c.W/2,1.6,c.L/2);var t0:=-1e9;var t1:=1e9
	for a in 3:
		if absf(ld[a])<1e-6:
			if lo[a]<mn[a] or lo[a]>mxv[a]: return null
			continue
		var ta:=(mn[a]-lo[a])/ld[a];var tb:=(mxv[a]-lo[a])/ld[a]
		t0=maxf(t0,minf(ta,tb));t1=minf(t1,maxf(ta,tb))
	if t1<maxf(t0,0): return null
	return t0

func _punch():
	cd=.45;punch_t=.3;main.sfx("whoosh")
	_melee_hits(12.0,1.6)

func _melee(W:Dictionary):
	cd=float(W.rate);punch_t=.3;main.sfx("whoosh")
	_melee_hits(float(W.dmg),float(W.rng))

func _melee_hits(dmg:float,rng:float):
	var P:Player=main.player;var f:=Vector3(sin(P.yaw),0,cos(P.yaw))
	if main.online.active:
		main.online.melee(P.position,f,dmg,rng);return
	for e in enemies:
		if e.dead: continue
		var v:=Vector3(float(e.x)-P.position.x,0,float(e.z)-P.position.z);var dd:=v.length()
		if dd<rng and dd>.01 and v.normalized().dot(f)>.4: _dmg_en(e,dmg,f);main.sfx("thud");hit_t=tm
	for p in main.peds.list:
		if p.down>0: continue
		var v:=(p.m as Node3D).position-P.position;v.y=0;var dd:=v.length()
		if dd<rng and dd>.01 and v.normalized().dot(f)>.4:
			main.peds.kill(p,f);main.sfx("thud")
			if not (main.missions.active() and main.missions.cur.get("combat",false)): main.missions.add_star(1)

# ---------------------------------------------------------------- player damage
func hurt(dm:float):
	if dead or main.paused: return
	if main.player.car: dm*=.5
	if float(G.arm)>0:
		var ab:=minf(float(G.arm),dm*.9);G.arm=float(G.arm)-ab;dm-=ab
	G.hp=maxf(0,G.hp-dm);hurt_t=tm;(hurt_fx.get_meta("tex") as TextureRect).modulate.a=minf(1.0,.45+dm*.04);main.sfx("hit")
	if G.hp<=0: _wasted()

func _wasted():
	if main.online.active and main.online.on_local_death(): return
	dead=true
	var fee:=mini(G.money,maxi(300,int(G.money*.06)))
	if main.missions.active() and main.missions.cur.get("combat",false): main.missions.fail("اتصابت")
	main.msg("مُت!","صحيت في المستشفى · العلاج بـ ¥"+UI.money(fee),3.4)
	await get_tree().create_timer(1.8).timeout
	if main.player.car: main.player.exit_car()
	if main.interiors.inside!=null: main.interiors.leave(true)
	clear_enemies()
	G.add_money(-fee);main.missions.clear_wanted()
	var h:Vector2=city.places.get("hospital",city.places.home)
	main.player.position=Vector3(h.x,city.ground_y(h.x,h.y),h.y);G.hp=100;dead=false;st().cur=0;G.save_game()

# ---------------------------------------------------------------- enemies
func spawn_thug(x:float,z:float,w:String,o:={})->Dictionary:
	if city.solid(x,z,.5) and main.interiors.inside==null:
		for t in 16:
			var a:=t*.9;var r:=1.5+t*.6;var qx:=x+cos(a)*r;var qz:=z+sin(a)*r
			if not city.solid(qx,qz,.5): x=qx;z=qz;break
	var model:String=THUGS[randi()%THUGS.size()]
	var s:float=1.08 if o.get("boss",false) else randf_range(.96,1.04)
	var m:=Chars.make(model,Chars.HEIGHT.get(model,1.8)*s);main.world.add_child(m)
	var ap:=Chars.animate(m);ap.play("idle")
	var sk:=Chars.skel_of(m);var em:AimMod=null
	if sk: em=AimMod.new();sk.add_child(em)
	# cap so gangs / cops / bosses read at a glance
	var capm:=StandardMaterial3D.new();capm.albedo_color=Color("#101a33") if o.get("cop",false) else (Color("#d4a017") if o.get("boss",false) else Color("#8a1010"));capm.roughness=.7
	var cap:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=.14;sm.height=.14;sm.is_hemisphere=true;cap.mesh=sm;cap.material_override=capm
	if sk and em and em.rig.has("head"):
		var ba:=BoneAttachment3D.new();ba.bone_idx=em.rig.head;sk.add_child(ba);cap.position=Vector3(0,.1,0)/maxf(.01,m.get_child(0).scale.x);cap.scale=Vector3.ONE/maxf(.01,m.get_child(0).scale.x);ba.add_child(cap)
	var e:={"m":m,"ap":ap,"mod":em,"gun":gun_mesh(w),"x":x,"z":z,"h":randf()*6,"hp":float(o.get("hp",100)),"s":s,"w":w,"cd":1+randf()*1.4,"burst":0,
		"alert":o.get("alert",false),"dead":false,"dt":0.0,"sg":1.0 if randf()<.5 else -1.0,"sgT":2+randf()*2,"head":1.5*s,"flinch":0.0,"boss":o.get("boss",false),"cop":o.get("cop",false),"ry":0.0,"fx":0.0,"fz":0.0}
	if e.gun: main.world.add_child(e.gun)
	m.position=Vector3(x,0,z);enemies.append(e);return e

func _rem(e:Dictionary):
	(e.m as Node3D).queue_free()
	if e.gun: (e.gun as Node3D).queue_free()

func clear_enemies(keep_dead:=false):
	for i in range(enemies.size()-1,-1,-1):
		var e:Dictionary=enemies[i]
		if keep_dead and e.dead: continue
		_rem(e);enemies.remove_at(i)

func alive()->int:
	var n:=0
	for e in enemies:
		if not e.dead and not e.cop: n+=1
	return n

func _dmg_en(e:Dictionary,dmg:float,d:Vector3):
	if e.dead: return
	e.hp=float(e.hp)-dmg;e.alert=true;e.flinch=.5
	if not city.solid(float(e.x)+d.x*.3,float(e.z)+d.z*.3,.35): e.x=float(e.x)+d.x*.3;e.z=float(e.z)+d.z*.3
	main.sfx("hit")
	if e.cop and main.missions.stars<2: main.missions.add_star(1)
	if float(e.hp)<=0:
		e.dead=true;e.dt=0.0;e.ry=atan2(-d.x,-d.z);e.fx=d.x;e.fz=d.z
		if e.gun: (e.gun as Node3D).visible=false
		if e.mod: (e.mod as AimMod).active=false
		G.kills=int(G.kills)+1
		if e.cop or not (main.missions.active() and main.missions.cur.get("combat",false)): main.missions.add_star(1)
		main.peds.panic(Vector3(e.x,0,e.z),30.0)

func _los(ax:float,az:float,bx:float,bz:float,d:float)->bool:
	if main.interiors.inside!=null: return true
	var t:=1.2
	while t<d-.8:
		var k:=t/d
		if city.solid(ax+(bx-ax)*k,az+(bz-az)*k,.05): return false
		t+=.9
	return true

func _enemy_shot(e:Dictionary,T:Dictionary,d:float):
	var W:Dictionary=WDEF[e.w]
	var mz:Vector3=(e.gun as Node3D).global_transform*((e.gun as Node3D).get_meta("muzzle") as Vector3) if e.gun else Vector3(e.x,1.4,e.z)
	var diff:float=float(main.missions.cur.get("diff",1.0)) if main.missions.active() else 1.0
	var p:=clampf(.58-d*.011,.12,.58)*diff
	var P:Player=main.player
	if T.p and P.car: p*=.55
	if T.p and Vector2(P.vel.x,P.vel.z).length()>1: p*=.55 if main.IN.run else .75
	var hit:=randf()<p;var end:=Vector3(T.x,T.y,T.z)
	if not hit: end+=Vector3((randf()-.5)*2.6,(randf()-.3)*1.4,(randf()-.5)*2.6)
	fx.tracer(mz,end);fx.muzzle(mz,(end-mz).normalized())
	main.sfx_at("shot",Vector3(e.x,1,e.z))
	if randf()<.3: main.peds.panic(Vector3(e.x,0,e.z),35.0)
	if hit:
		var dm:=float(10 if e.cop else (13 if e.w=="rifle" else (8 if e.w=="smg" else 11)))*maxf(.6,1-d/90)
		if T.p: hurt(dm)
		elif main.missions.active():
			var m:Dictionary=main.missions.cur;m.frHp=maxf(0,float(m.get("frHp",100))-dm)
			if float(m.frHp)<=0: main.missions.fail(main.fr_name()+" اتصابت")

func _update_enemies(dt:float):
	if enemies.is_empty(): return
	var P:Player=main.player;var pc:Vehicle=P.car;var cam:Camera3D=main.cam
	for i in range(enemies.size()-1,-1,-1):
		var e:Dictionary=enemies[i];var m:Node3D=e.m;var ap:AnimationPlayer=e.ap
		if e.dead:
			e.dt=float(e.dt)+dt;var k:=minf(1,float(e.dt)/.5)
			if float(e.dt)<.5: e.x=float(e.x)+float(e.fx)*dt*1.4;e.z=float(e.z)+float(e.fz)*dt*1.4
			m.rotation=Vector3(-PI/2*(1-(1-k)*(1-k)),float(e.ry),0);m.position=Vector3(e.x,.12*k,e.z);ap.pause()
			if float(e.dt)>9: _rem(e);enemies.remove_at(i)
			continue
		# run over by the player's car
		if pc and pc.m.type!="plane" and absf(pc.speed)>4 and Vector2(pc.position.x-float(e.x),pc.position.z-float(e.z)).length()<maxf(1.5,pc.L*.42):
			_dmg_en(e,999,Vector3(sin(pc.h),0,cos(pc.h)));main.sfx("thud");continue
		var T:={"x":pc.position.x if pc else P.position.x,"z":pc.position.z if pc else P.position.z,"y":1.0 if pc else P.position.y+1.2,"p":true}
		var mis:Dictionary=main.missions.cur
		if main.missions.active() and mis.get("protect",false) and main.friend:
			var fp:Vector3=main.friend.position
			if Vector2(fp.x-float(e.x),fp.z-float(e.z)).length()<Vector2(float(T.x)-float(e.x),float(T.z)-float(e.z)).length()*.7: T={"x":fp.x,"z":fp.z,"y":1.2,"p":false}
		var dx:=float(T.x)-float(e.x);var dz:=float(T.z)-float(e.z);var d:=maxf(.01,Vector2(dx,dz).length())
		if not e.alert and (d<36 or (tm-last_shot<1 and d<80)): e.alert=true
		var sp:=0.0
		if e.alert:
			e.sgT=float(e.sgT)-dt
			if float(e.sgT)<=0: e.sgT=1.5+randf()*2.5;e.sg=-float(e.sg)
			var vx:float;var vz:float
			if d>17: vx=dx/d;vz=dz/d;sp=3.3
			elif d<6: vx=-dx/d;vz=-dz/d;sp=1.8
			else: vx=-dz/d*float(e.sg);vz=dx/d*float(e.sg);sp=1.3
			if float(e.flinch)>0: e.flinch=float(e.flinch)-dt;sp*=.3
			for o in enemies:
				if o==e or o.dead: continue
				var ox:=float(e.x)-float(o.x);var oz:=float(e.z)-float(o.z);var l:=Vector2(ox,oz).length()
				if l<1.3 and l>1e-3: vx+=ox/l;vz+=oz/l
			var l2:=maxf(.001,Vector2(vx,vz).length());var nx:=float(e.x)+vx/l2*sp*dt;var nz:=float(e.z)+vz/l2*sp*dt
			if not _blocked(nx,float(e.z)): e.x=nx
			else: e.sg=-float(e.sg)
			if not _blocked(float(e.x),nz): e.z=nz
			e.h=atan2(dx,dz)
			e.cd=float(e.cd)-dt
			if float(e.cd)<=0 and d<48 and not main.in_dialog:
				var W:Dictionary=WDEF[e.w]
				if int(e.burst)>0 or _los(float(e.x),float(e.z),float(T.x),float(T.z),d):
					_enemy_shot(e,T,d)
					if W.get("auto",false):
						e.burst=int(e.burst)-1 if int(e.burst)>0 else 2;e.cd=float(W.rate)*1.5 if int(e.burst)>0 else 1.3+randf()*1.3
					else: e.cd=1+randf()*1.2
				else: e.cd=.5
		m.position=Vector3(e.x,0,e.z);m.rotation=Vector3(0,float(e.h),0)
		var an:="walk" if sp>0 else "idle"
		if ap.current_animation!=an: ap.play(an,.2)
		ap.speed_scale=1.8 if sp>3 else 1.0
		var near:=Vector2(float(e.x)-cam.global_position.x,float(e.z)-cam.global_position.z).length()<95
		m.visible=near
		if e.gun: (e.gun as Node3D).visible=near
		if near and e.mod:
			var em:AimMod=e.mod;em.active=true
			var ad:=Vector3(float(T.x)-float(e.x),float(T.y)-1.35*float(e.s),float(T.z)-float(e.z)).normalized() if e.alert else Vector3(sin(float(e.h))*.6,-.8,cos(float(e.h))*.6).normalized()
			_place(em,e.gun,m,ad,bool(WDEF[e.w].two),not e.alert,float(e.h))

func _blocked(x:float,z:float)->bool:
	var I=main.interiors.inside
	if I!=null: return main.interiors.solid(x,z,.35)
	return city.solid(x,z,.35)

# ---------------------------------------------------------------- shooting range (inside the gun shop)
func build_range(ox:float,oz:float):
	var tex:=_target_tex()
	var tm2:=StandardMaterial3D.new();tm2.albedo_texture=tex;tm2.cull_mode=BaseMaterial3D.CULL_DISABLED;tm2.roughness=.9
	var pm:=StandardMaterial3D.new();pm.albedo_color=Color(.16,.16,.18)
	for i in 8:
		var x:=ox-6+(i%4)*4+randf()*1.2;var z:=oz-4.5-(randf()*3 if i<4 else 5+randf()*4);var y:=1.45
		var g:=Node3D.new();var pl:=MeshInstance3D.new();var q:=QuadMesh.new();q.size=Vector2(.72,.9);pl.mesh=q;pl.material_override=tm2;pl.position.y=y-.08;pl.rotation.y=PI;g.add_child(pl)
		var pole:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(.05,y-.5,.05);pole.mesh=bm;pole.material_override=pm;pole.position.y=(y-.5)/2;g.add_child(pole)
		g.position=Vector3(x,0,z);g.visible=false;main.world.add_child(g)
		targets.append({"n":g,"x":x,"y":y+.12,"z":z+.01,"r":.4,"on":false,"t":0.0,"k":0.0})

func _target_tex()->ImageTexture:
	var w:=128;var h:=160;var img:=Image.create(w,h,false,Image.FORMAT_RGBA8);img.fill(Color("#f2efe6"))
	for y in h:
		for x in w:
			var c:=Color("#f2efe6")
			if Vector2(x-64,y-44).length()<22: c=Color("#1a1a1a")
			if y>74 and absf(x-64)<lerpf(20,44,clampf((y-74)/40.0,0,1)): c=Color("#1a1a1a")
			var r:=Vector2(x-64,y-104).length()
			if r<34: c=Color("#f2efe6")
			if r<26: c=Color("#1a1a1a")
			if r<18: c=Color("#f2efe6")
			if r<10: c=Color("#e03a2a")
			img.set_pixel(x,y,c)
	return ImageTexture.create_from_image(img)

func _update_range(dt:float):
	var I=main.interiors.inside
	var in_range:bool=I!=null and I.kind=="guns" and drawn() and main.player.position.z<float(I.oz)+3
	var rangem:bool=main.missions.active() and main.missions.cur.kind=="range"
	if in_range and (not main.missions.active() or rangem):
		var on:=0
		for r in targets: if r.on: on+=1
		heat=0
		_rsp-=dt
		if on<2 and _rsp<=0:
			var fr:=targets.filter(func(r): return not r.on)
			if fr.size():
				var r:Dictionary=fr[randi()%fr.size()];r.on=true;r.t=2.6 if rangem else 3.0;r.k=0.0;(r.n as Node3D).visible=true;_rsp=.45 if rangem else .7
	for r in targets:
		var n:Node3D=r.n
		if r.on:
			r.t=float(r.t)-dt;r.k=minf(1,float(r.k)+dt*6);n.scale.y=maxf(.01,float(r.k))
			if float(r.t)<=0: r.on=false
		elif n.visible:
			r.k=float(r.k)-dt*5;n.scale.y=maxf(.01,float(r.k))
			if float(r.k)<=0: n.visible=false
var _rsp:=0.0

func _hit_target(r:Dictionary):
	r.on=false;main.sfx("check")
	if main.missions.active() and main.missions.cur.kind=="range":
		var m:Dictionary=main.missions.cur;m.hits=int(m.hits)+1
		if int(m.hits)>=int(m.need): main.missions.done_now()

# ---------------------------------------------------------------- combat missions (waves)
func wave(m:Dictionary,i:int):
	m.wi=i;var wv:Array=m.waves[i];var n:int=wv[0];var w:String=wv[1];var o:Dictionary=wv[2] if wv.size()>2 else {}
	var at:Vector2=m.at;var pp:Vector3=main.player.position
	for k in n:
		var x:=at.x;var z:=at.y;var ok:=false;var t:=0
		while t<40 and not ok:
			var a:=randf()*TAU;var r:=(20.0 if i>0 else 9.0)+randf()*10;x=at.x+cos(a)*r;z=at.y+sin(a)*r
			ok=not city.solid(x,z,.6) and Vector2(x-pp.x,z-pp.z).length()>9 and _los(at.x,at.y,x,z,Vector2(x-at.x,z-at.y).length());t+=1
		var oo:={"alert":i>0,"hp":340 if o.get("boss",false) else 100};oo.merge(o)
		spawn_thug(x,z,w,oo)

# returns "" while running, "ok" when won, or a failure reason
func combat_update(m:Dictionary,dt:float)->String:
	var pp:Vector3=main.player.position;var at:Vector2=m.at
	var d:=Vector2(at.x-pp.x,at.y-pp.z).length()
	if float(m.get("timer2",0))>0 and m.st:
		m.timer2=float(m.timer2)-dt
		if float(m.timer2)<=0: return "الوقت خلص والحرامية هربوا"
	if not m.st:
		if d<70:
			m.st=true;wave(m,0)
			if m.get("truck",false): main.give_vehicle_at("armored",Vector3(at.x,0,at.y))
			main.msg(str(m.title),"احمي "+main.fr_name()+"!" if m.get("protect",false) else "اقضي عليهم كلهم",2.2)
		return ""
	if d>240: return "سِبت المكان"
	if alive()==0:
		if int(m.wi)+1>=(m.waves as Array).size(): return "ok"
		wave(m,int(m.wi)+1);main.msg("موجة جديدة!","فاضل %d موجة"%((m.waves as Array).size()-int(m.wi)),1.8)
	return ""

# ---------------------------------------------------------------- HUD (health, armour, weapon, crosshair)
func _hud():
	hud=Control.new();hud.set_anchors_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;main.hud.add_child(hud)
	# web "#hurt": red vignette
	hurt_fx=ColorRect.new();hurt_fx.set_anchors_preset(Control.PRESET_FULL_RECT);hurt_fx.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var g:=Gradient.new();g.offsets=PackedFloat32Array([0,.42,1]);g.colors=PackedColorArray([Color(0,0,0,0),Color(0,0,0,0),Color(.75,0,0,.7)])
	var gt:=GradientTexture2D.new();gt.gradient=g;gt.fill=GradientTexture2D.FILL_RADIAL;gt.fill_from=Vector2(.5,.5);gt.fill_to=Vector2(1.05,.5);gt.width=256;gt.height=256
	var tr:=TextureRect.new();tr.texture=gt;tr.set_anchors_preset(Control.PRESET_FULL_RECT);tr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;tr.stretch_mode=TextureRect.STRETCH_SCALE;tr.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hurt_fx.color=Color(1,1,1,0);hurt_fx.add_child(tr);hurt_fx.clip_children=CanvasItem.CLIP_CHILDREN_DISABLED;hud.add_child(hurt_fx)
	hurt_fx.set_meta("tex",tr);tr.modulate.a=0
	# web "#wpH": weapon name, ammo, health and armour bars under the money (top-right)
	var box:=VBoxContainer.new();wbox=box;box.set_anchors_preset(Control.PRESET_TOP_RIGHT);box.offset_left=-216;box.offset_top=92;box.offset_right=-16;box.offset_bottom=182;box.add_theme_constant_override("separation",0);box.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(box)
	l_wp=UI.label("",14,Color.WHITE,2);UI.shade(l_wp,3);l_wp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;box.add_child(l_wp)
	l_am=UI.label("",22,Color("#ffd23f"),2);UI.shade(l_am,4);l_am.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;l_am.text_direction=Control.TEXT_DIRECTION_LTR;box.add_child(l_am)
	var bars:=Control.new();wbars=bars;bars.custom_minimum_size=Vector2(200,16);bars.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.add_child(bars)
	var bg:=ColorRect.new();bg.color=Color(0,0,0,.55);bg.position=Vector2(80,4);bg.size=Vector2(120,6);bars.add_child(bg)
	hp_bar=ColorRect.new();hp_bar.color=Color("#e0443c");hp_bar.position=Vector2(80,4);hp_bar.size=Vector2(120,6);bars.add_child(hp_bar)
	var bg2:=ColorRect.new();bg2.color=Color(0,0,0,.55);bg2.position=Vector2(80,11);bg2.size=Vector2(120,5);bars.add_child(bg2);bg2.name="ArBg"
	ar_bar=ColorRect.new();ar_bar.color=Color("#3a8dff");ar_bar.position=Vector2(80,11);ar_bar.size=Vector2(0,5);bars.add_child(ar_bar)
	wbar=HBoxContainer.new();wbar.alignment=BoxContainer.ALIGNMENT_END;wbar.add_theme_constant_override("separation",4);wbar.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.add_child(wbar)
	ar_bg=bg2
	xh=Control.new();xh.set_anchors_preset(Control.PRESET_CENTER);xh.offset_left=-17;xh.offset_top=-17;xh.offset_right=17;xh.offset_bottom=17;xh.mouse_filter=Control.MOUSE_FILTER_IGNORE;xh.draw.connect(_draw_xh);hud.add_child(xh)

# phones: the weapon / health block sits under the minimap (the right side belongs to the touch buttons)
func place_hud(vs:Vector2):
	if wbox==null or not main.touch: return
	var ms:=clampf(vs.x*.16,118.0,172.0);var top:=12.0+ms+6.0;var l:float=16.0+float(main.safe_l)
	wbox.set_anchors_preset(Control.PRESET_TOP_LEFT)
	wbox.offset_left=l;wbox.offset_top=top;wbox.offset_right=l+150.0;wbox.offset_bottom=top+60.0
	l_wp.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;l_am.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	for c in wbars.get_children(): (c as Control).position.x=0.0

# small picture of every weapon, rendered once from its 3D model (side view, transparent background)
func _icon(k:String)->Texture2D:
	if icons.has(k): return icons[k]
	var vp:=SubViewport.new();vp.size=Vector2i(160,80);vp.transparent_bg=true;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ONCE;vp.msaa_3d=Viewport.MSAA_4X
	add_child(vp)
	var g:=gun_mesh(k)
	if g:
		vp.add_child(g)
		var len:=.9 if WDEF[k].two or WDEF[k].get("melee",false) else .32
		g.rotation=Vector3(0,-PI/2,0);g.position=Vector3(-(g.get_meta("muzzle",Vector3(0,0,len)) as Vector3).z*.5,0,0) if not WDEF[k].get("melee",false) else Vector3(-.35,0,0)
		var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=len*.62 if WDEF[k].get("melee",false) else len*.62;cam.position=Vector3(0,0,3);vp.add_child(cam);cam.current=true
		var l:=DirectionalLight3D.new();l.rotation_degrees=Vector3(-35,25,0);l.light_energy=2.2;vp.add_child(l)
		var env:=Environment.new();env.background_mode=Environment.BG_CLEAR_COLOR;env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.8,.82,.9);env.ambient_light_energy=1.2
		var we:=WorldEnvironment.new();we.environment=env;vp.add_child(we)
	icons[k]=vp.get_texture();return icons[k]

func _slot(k:String,on:bool,key:String)->Control:
	var p:=PanelContainer.new();p.custom_minimum_size=Vector2(58,44);p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var sb:=UI.box(Color(0,0,0,.55) if not on else Color(0,0,0,.72),4,3,1,Color("#f0c419") if on else Color(1,1,1,.18),2 if on else 1)
	p.add_theme_stylebox_override("panel",sb)
	var v:=VBoxContainer.new();v.add_theme_constant_override("separation",-2);v.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_child(v)
	if k=="":
		var f:=UI.label("إيد",14,Color.WHITE if on else Color(1,1,1,.6),2);f.custom_minimum_size=Vector2(52,28);f.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;v.add_child(f)
	else:
		var t:=TextureRect.new();t.texture=_icon(k);t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.custom_minimum_size=Vector2(52,28);t.modulate=Color.WHITE if on else Color(1,1,1,.55);t.mouse_filter=Control.MOUSE_FILTER_IGNORE;v.add_child(t)
	var s2:Dictionary=st().own.get(k,{}) if k!="" else {}
	var txt:=key if k=="" or WDEF[k].get("melee",false) else "%d/%d"%[int(s2.get("mg",0)),int(s2.get("am",0))]
	var l:=UI.label(txt,11,Color("#ffd23f") if on else Color(.85,.85,.9),2);l.text_direction=Control.TEXT_DIRECTION_LTR;l.custom_minimum_size=Vector2(52,14);v.add_child(l)
	return p

func _wbar_update():
	var w:=st();var have:=false
	for i in 2:
		if str(w.sl[i])!="" and w.own.has(str(w.sl[i])): have=true
	var sig:=str(w.cur)+"|"+str(w.sl)+"|"+str(w.own)
	wbar.visible=have and main.interiors.inside==null or (have and main.interiors.inside!=null and main.interiors.inside.kind=="guns")
	if main.touch: wbar.visible=false
	if sig==wbar_sig: return
	wbar_sig=sig
	for c in wbar.get_children(): c.queue_free()
	if not have: return
	wbar.add_child(_slot("",int(w.cur)==0,"Q"))
	for i in 2:
		var k:String=str(w.sl[i])
		if k!="" and w.own.has(k): wbar.add_child(_slot(k,int(w.cur)==i+1,""))

func _draw_xh():
	var red:=tm-hit_t<.16;var g:=2.0+kick*60.0;var o:=Vector2(17,17)
	var c:=Color(1,.25,.25) if red else Color.WHITE
	for v in [Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1)]:
		var a2:Vector2=o+v*(4+g);var b2:Vector2=o+v*(11+g)
		xh.draw_line(a2,b2,Color(0,0,0,.6),4.5,true);xh.draw_line(a2,b2,c,2.2,true)
	xh.draw_circle(o,2.8,Color(0,0,0,.6));xh.draw_circle(o,2.2,c)

func _hud_update(dt:float):
	hp_bar.size.x=120*clampf(G.hp/100.0,0,1);ar_bar.size.x=120*clampf(float(G.arm)/100.0,0,1);ar_bg.visible=float(G.arm)>0;ar_bar.visible=ar_bg.visible
	var k:=cur_w()
	if k!="":
		var s:Dictionary=st().own[k]
		l_wp.text=str(WDEF[k].n)
		l_am.text="—" if WDEF[k].get("melee",false) else ("..." if rl>0 else "%d / %d"%[int(s.mg),int(s.am)])
	else: l_wp.text="";l_am.text=""
	if main.player.car!=null: l_wp.text="";l_am.text=""
	l_wp.visible=l_wp.text!="";l_am.visible=l_am.text!=""
	_wbar_update()
	var P:Player=main.player
	xh.visible=(drawn() and not WDEF[gun_k].get("melee",false) if gun_k!="" else false) or (P.car!=null and k!="" and not WDEF[k].get("melee",false) and not WDEF[k].two)
	if xh.visible: xh.queue_redraw()
	var tr:TextureRect=hurt_fx.get_meta("tex")
	if tr.modulate.a>0: tr.modulate.a=maxf(0,tr.modulate.a-dt*1.1)
	if G.hp<30 and G.hp>0: tr.modulate.a=maxf(tr.modulate.a,.35+.2*sin(tm*6))
