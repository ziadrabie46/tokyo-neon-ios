class_name Interiors extends Node3D
# Shops you can walk into. Rooms are built far outside the map (like the web version) and the player
# is moved there through the door: konbini, ramen, flower shop, café, museum, home, gun shop (+ range).

const IX0:=3300.0
const IZ0:=3300.0
var main:Node
var city:City
var rooms:={}
var inside=null            # current room Dictionary or null
var back:=Vector3.ZERO     # where to put the player when leaving
var back_yaw:=0.0
var light:OmniLight3D
var light2:OmniLight3D
var keeper:Node3D
var keeper_ap:AnimationPlayer
var doors:=[]              # {x,z,kind,txt}
var mats:={}

func setup(m:Node,c:City):
	main=m;city=c
	light=OmniLight3D.new();light.omni_range=30;light.light_energy=0;light.shadow_enabled=false;add_child(light)
	light2=OmniLight3D.new();light2.omni_range=30;light2.light_energy=0;add_child(light2)
	_konbini();_ramen();_flower();_cafe();_museum();_home();_guns()
	_city_doors()
	visible=false

# ---------------------------------------------------------------- building helpers
func _mat(col:Color,metal:=0.0,rough:=.7,emit:=0.0)->StandardMaterial3D:
	var key:="%s|%s|%s|%s"%[col.to_html(),metal,rough,emit]
	if mats.has(key): return mats[key]
	var m:=StandardMaterial3D.new();m.albedo_color=col;m.metallic=metal;m.roughness=rough
	if emit>0: m.emission_enabled=true;m.emission=col;m.emission_energy_multiplier=emit
	mats[key]=m;return m

func box(x0:float,x1:float,z0:float,z1:float,y0:float,y1:float,col:Color,metal:=0.0,rough:=.7,emit:=0.0)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=Vector3(x1-x0,y1-y0,z1-z0);mi.mesh=b
	mi.material_override=_mat(col,metal,rough,emit);mi.position=Vector3((x0+x1)/2,(y0+y1)/2,(z0+z1)/2);add_child(mi);return mi

func cyl(x:float,y:float,z:float,r0:float,r1:float,h:float,col:Color,metal:=0.0,rough:=.6,emit:=0.0)->MeshInstance3D:
	var mi:=MeshInstance3D.new();var c:=CylinderMesh.new();c.top_radius=r0;c.bottom_radius=r1;c.height=h;mi.mesh=c
	mi.material_override=_mat(col,metal,rough,emit);mi.position=Vector3(x,y,z);add_child(mi);return mi

func _floor_tex(kind:String)->ImageTexture:
	var s:=128;var img:=Image.create(s,s,false,Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			var c:Color
			match kind:
				"tile": c=Color("#b8b8b4") if (x%64>2 and y%64>2) else Color("#98989a")
				"wood": c=Color("#8a5a3a") if (x/16)%2==0 else Color("#7a4e32");c=c.darkened(randf()*.08)
				"dark": c=Color("#6a4a30").darkened(.1 if y%16<2 else randf()*.05)
				"stone": c=Color("#a8a294").darkened(randf()*.06)
				"concrete": c=Color("#55575c").darkened(randf()*.08)
				_: c=Color("#8a847a").darkened(randf()*.08)
			img.set_pixel(x,y,c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func room(kind:String,name:String,ox:float,oz:float,w:float,d:float,h:float,o:Dictionary)->Dictionary:
	var R:={"kind":kind,"name":name,"ox":ox,"oz":oz,"w":w,"d":d,"h":h,"obs":[],"spots":[],"li":float(o.get("li",1.6)),"lamp":o.get("lamp",Color("#fff4e0"))}
	var hw:=w/2;var hd:=d/2;var t:=.3;var wc:Color=o.wall
	box(ox-hw-t,ox+hw+t,oz-hd-t,oz-hd,0,h,wc,0,.85);box(ox-hw-t,ox-hw,oz-hd,oz+hd,0,h,wc,0,.85);box(ox+hw,ox+hw+t,oz-hd,oz+hd,0,h,wc,0,.85);box(ox-hw-t,ox+hw+t,oz+hd,oz+hd+t,0,h,wc,0,.85)
	var fl:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(w,d);fl.mesh=pm
	var fm:=StandardMaterial3D.new();fm.albedo_texture=_floor_tex(o.get("floor","tile"));fm.uv1_scale=Vector3(w/4,d/4,1);fm.roughness=float(o.get("fr",.5));fl.material_override=fm;fl.position=Vector3(ox,.01,oz);add_child(fl)
	box(ox-hw,ox+hw,oz-hd,oz+hd,h,h+.05,o.get("ceil",Color("#f2f2f2")),0,.9)
	var lc:Color=R.lamp
	for i in [-1,0,1]:
		for j in [-1,1]: box(ox+i*w/3.4-minf(1.5,w/8),ox+i*w/3.4+minf(1.5,w/8),oz+j*d/4.5-.25,oz+j*d/4.5+.25,h-.04,h-.01,lc,0,1,2.2)
	# door + exit sign
	box(ox-1.1,ox+1.1,oz+hd-.06,oz+hd-.02,0,2.5,Color("#9fc4d8"),.4,.1,.35)
	box(ox-.5,ox+.5,oz+hd-.08,oz+hd-.04,2.65,2.95,Color("#30d070"),0,1,3.0)
	R.spots.append({"x":ox,"z":oz+hd-.9,"txt":"اخرج","fn":func(): leave()})
	rooms[kind]=R;return R

func ob(R:Dictionary,x0:float,x1:float,z0:float,z1:float): (R.obs as Array).append([x0,x1,z0,z1])

func solid(x:float,z:float,r:float)->bool:
	if inside==null: return false
	var R:Dictionary=inside
	if absf(x-float(R.ox))>float(R.w)/2-r or absf(z-float(R.oz))>float(R.d)/2-r: return true
	for o in R.obs:
		if x>o[0]-r and x<o[1]+r and z>o[2]-r and z<o[3]+r: return true
	return false

# ---------------------------------------------------------------- rooms
func _konbini():
	var R:=room("konbini","كونبيني 24 ساعة",IX0,IZ0,15,11,3.4,{"wall":Color("#c8ccd2"),"floor":"tile"})
	var ox:float=R.ox;var oz:float=R.oz
	var cols:=[Color("#ff4a4a"),Color("#40a0ff"),Color("#ffd040"),Color("#50d070"),Color.WHITE,Color("#ff8a20"),Color("#d060ff"),Color("#8a5a3a")]
	for z in [oz-1.8,oz+1.2]:
		box(ox-5.5,ox+2.5,z-.45,z+.45,0,1.7,Color("#d8dade"));ob(R,ox-5.6,ox+2.6,z-.5,z+.5)
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;var bm:=BoxMesh.new();bm.size=Vector3(.24,.3,.2);mm.mesh=bm
		var L:=[]
		for s in [-1,1]:
			for y in [.35,.85,1.35]:
				var x:=ox-5.3
				while x<ox+2.4: L.append(Vector3(x,y+.15,z+s*.32));x+=.3
		mm.instance_count=L.size()
		for i in L.size(): mm.set_instance_transform(i,Transform3D(Basis(),L[i]));mm.set_instance_color(i,cols[i*7%cols.size()])
		var mi:=MultiMeshInstance3D.new();mi.multimesh=mm;var pm:=StandardMaterial3D.new();pm.vertex_color_use_as_albedo=true;pm.roughness=.5;mi.material_override=pm;add_child(mi)
	box(ox-7.4,ox+1,oz-5.5,oz-4.6,0,2.6,Color("#c8ccd2"),.5,.3);box(ox-7.3,ox+.9,oz-4.6,oz-4.55,.2,2.4,Color("#e8f4ff"),0,1,.9);ob(R,ox-7.5,ox+1.1,oz-5.5,oz-4.5)
	box(ox+4.2,ox+7.5,oz-.2,oz+2.4,0,1.05,Color("#6a7a8a"));box(ox+4.6,ox+5.4,oz+.6,oz+1.2,1.05,1.45,Color("#222428"));ob(R,ox+4.1,ox+7.5,oz-.3,oz+2.5)
	R.spots.append({"x":ox+3.5,"z":oz+1.1,"txt":"اشتري من الكاشير","fn":func(): shop_menu("konbini")})

func _ramen():
	var R:=room("ramen","مطعم رامن",IX0+60,IZ0,13,9,3.2,{"wall":Color("#4a3424"),"ceil":Color("#2a1e16"),"lamp":Color("#ffd8a0"),"li":1.8,"floor":"dark"})
	var ox:float=R.ox;var oz:float=R.oz
	box(ox-5,ox+5,oz-1.7,oz-.7,0,1.05,Color("#8a5a32"));box(ox-5.1,ox+5.1,oz-1.8,oz-.6,1.05,1.12,Color("#c89a62"));ob(R,ox-5.1,ox+5.1,oz-4.5,oz-.6)
	box(ox-5,ox+5,oz-4.4,oz-3.5,0,1,Color("#8a8e96"),.6,.3)
	for k in 4: cyl(ox-3+k*2,1.2,oz-3.95,.3,.3,.4,Color("#b8bcc4"),.8,.3)
	R["steam"]=[]
	for k in 4: R.steam.append(Vector3(ox-3+k*2,1.45,oz-3.95))
	for k in 6:
		var x:=ox-4+k*1.6;var z:=oz-.05
		cyl(x,.375,z,.24,.2,.75,Color("#2a2a2a"),0,.5)
		var seat:={"x":x,"z":z,"h":PI,"y":.62,"ex":x,"ez":oz+1.2}
		R.spots.append({"x":x,"z":oz+.75,"txt":"اقعد واطلب رامن (¥900)","fn":func(): sit_eat(seat,900,"رامن سخن! الصحة رجعت 100%")})
	for k in 5: cyl(ox-4+k*2,2.75,oz-.6,.18,.18,.4,Color("#ff3a20"),0,1,2.0)

func _flower():
	var R:=room("flower","محل ورد",IX0+120,IZ0,11,9,3.2,{"wall":Color("#c8c0b4"),"floor":"plain"})
	var ox:float=R.ox;var oz:float=R.oz
	var fc:=[Color("#ff3a5a"),Color("#ff9ac0"),Color.WHITE,Color("#ffd040"),Color("#b070ff"),Color("#ff7a2a")]
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;var sm:=SphereMesh.new();sm.radius=.12;sm.height=.2;sm.radial_segments=8;sm.rings=4;mm.mesh=sm
	var L:=[];var C:=[]
	for k in 12:
		var side:=-1 if k<6 else 1;var x:=ox+side*(5.5-.6);var z:=oz-3.4+(k%6)*1.25
		cyl(x,.28,z,.3,.24,.55,Color("#5a6a7a"),.6,.3)
		for q in 40: L.append(Vector3(x+randf_range(-.25,.25),.6+randf()*.45,z+randf_range(-.25,.25)));C.append(Color("#3a8a3a") if q%5==0 else fc[k%fc.size()])
	mm.instance_count=L.size()
	for i in L.size(): mm.set_instance_transform(i,Transform3D(Basis(),L[i]));mm.set_instance_color(i,C[i])
	var mi:=MultiMeshInstance3D.new();mi.multimesh=mm;var pm:=StandardMaterial3D.new();pm.vertex_color_use_as_albedo=true;pm.roughness=.6;mi.material_override=pm;add_child(mi)
	ob(R,ox-5.5,ox-4.6,oz-4,oz+4);ob(R,ox+4.6,ox+5.5,oz-4,oz+4)
	box(ox-1.6,ox+1.6,oz-3.6,oz-2.8,0,1,Color("#e8dcc8"));ob(R,ox-1.7,ox+1.7,oz-3.7,oz-2.7)
	R.spots.append({"x":ox,"z":oz-2,"txt":"اشتري ورد وهدايا","fn":func(): shop_menu("flower")})

func _cafe():
	var R:=room("cafe","كافيه",IX0+180,IZ0,14,10,3.3,{"wall":Color("#a8927a"),"lamp":Color("#ffe2b0"),"floor":"wood"})
	var ox:float=R.ox;var oz:float=R.oz
	box(ox-6.5,ox-3,oz-4.6,oz-3.6,0,1.05,Color("#4a3020"));box(ox-5.9,ox-3.7,oz-4.45,oz-3.75,1.05,1.55,Color("#fff0d0"),0,1,1.4);ob(R,ox-6.6,ox-2.9,oz-4.7,oz-3.5)
	R.spots.append({"x":ox-4.8,"z":oz-2.8,"txt":"اطلب من الكاشير","fn":func(): shop_menu("cafe")})
	for tp in [[ox+1,oz-2],[ox+4.5,oz-2],[ox+1,oz+1.8],[ox+4.5,oz+1.8]]:
		var tx:float=tp[0];var tz:float=tp[1]
		cyl(tx,.76,tz,.5,.5,.05,Color("#f2efe8"),0,.3);box(tx-.05,tx+.05,tz-.05,tz+.05,0,.75,Color("#333333"))
		for s in [-1,1]:
			var cx:float=tx+s*.85;box(cx-.24,cx+.24,tz-.24,tz+.24,.42,.48,Color("#5a3a26"));box(cx+s*.2-.03,cx+s*.2+.03,tz-.24,tz+.24,.48,1,Color("#5a3a26"))
		ob(R,tx-.55,tx+.55,tz-.55,tz+.55)
		var seat:={"x":tx-.85,"z":tz,"h":PI/2,"y":.48,"ex":tx-1.7,"ez":tz}
		R.spots.append({"x":tx-1.6,"z":tz,"txt":"اقعد على الترابيزة","fn":func(): main.player.sit(seat)})

func _museum():
	var R:=room("museum","متحف طوكيو الوطني",IX0+260,IZ0,32,24,8,{"wall":Color("#b8ae9c"),"ceil":Color("#d8d2c8"),"li":2.4,"floor":"stone"})
	var ox:float=R.ox;var oz:float=R.oz
	box(ox-7,ox+7,oz-6.5,oz+.5,0,.6,Color("#3a3a40"));ob(R,ox-7,ox+7,oz-6.5,oz+.5)
	# dinosaur skeleton
	var bone:=Color("#d8ccb0");var D:=Node3D.new();D.position=Vector3(ox,.6,oz-3);add_child(D)
	var sp:=func(x:float,y:float,z:float,r:float):
		var m:=MeshInstance3D.new();var s:=SphereMesh.new();s.radius=r;s.height=r*2;s.radial_segments=10;s.rings=6;m.mesh=s;m.material_override=_mat(bone,0,.55);m.position=Vector3(x,y,z);D.add_child(m)
	var cy:=func(a:Vector3,b:Vector3,r:float):
		var m:=MeshInstance3D.new();var c:=CylinderMesh.new();c.top_radius=r*.8;c.bottom_radius=r;c.height=a.distance_to(b);c.radial_segments=8;m.mesh=c;m.material_override=_mat(bone,0,.55)
		var mid:=(a+b)/2;var dir:=(b-a).normalized();var bs:=Basis(Quaternion(Vector3.UP,dir));m.transform=Transform3D(bs,mid);D.add_child(m)
	var spine:=[]
	for k in 26:
		var t:=k/25.0;var x:=-6+t*12;var y:=3.2+sin(t*PI)*1.1-(maxf(0,t-.8)*3)+(minf(0,t-.15)*4)
		spine.append(Vector3(x,y,0));sp.call(x,y,0.0,.22-absf(t-.55)*.12)
	for k in range(8,17):
		var p:Vector3=spine[k];var rr:=.9-absf(k-12)*.06
		for a in 9:
			var ang:=PI*a/8.0;sp.call(p.x,p.y-.1-sin(ang)*rr,cos(ang)*rr,.05)
	var hp:Vector3=spine[25]
	var sk:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(1.4,.6,.6);sk.mesh=bm;sk.material_override=_mat(bone,0,.55);sk.position=hp+Vector3(.6,.2,0);D.add_child(sk)
	for s in [-1.0,1.0]:
		cy.call(Vector3(-.8,3.4,s*.5),Vector3(-.4,1.6,s*.55),.14);cy.call(Vector3(-.4,1.6,s*.55),Vector3(-.9,.6,s*.55),.11);cy.call(Vector3(2.6,3.4,s*.4),Vector3(2.9,2.2,s*.45),.08)
	# paintings and display cases
	for i in 4:
		var x:=ox-12+i*8.0;box(x-1.8,x+1.8,oz+11.6,oz+11.75,1.8,4.3,Color("#b89040"),.8,.35)
		box(x-1.6,x+1.6,oz+11.5,oz+11.6,2.0,4.1,Color.from_hsv(randf(),.5,.7),0,.8)
	for i in 3:
		var x:=ox-9+i*9.0;box(x-.8,x+.8,oz+5-.8,oz+5+.8,0,1,Color("#2a2a30"));box(x-.75,x+.75,oz+5-.75,oz+5+.75,1,1.9,Color("#c8e4ff"),.1,.05,.3);ob(R,x-.9,x+.9,oz+4.1,oz+5.9)
		cyl(x,1.25,oz+5,.18,.25,.5,Color.from_hsv(.08+i*.25,.7,.8),.6,.3)
	R.spots.append({"x":ox,"z":oz+1.5,"txt":"اقرا عن الديناصور","fn":func(): main.msg("تي-ريكس","عاش من 68 مليون سنة · طوله 12 متر",3)})

func _home():
	var R:=room("home","البيت",IX0+340,IZ0,14,10,3.1,{"wall":Color("#a89a88"),"ceil":Color("#d8d2c8"),"lamp":Color("#ffe2b8"),"li":1.5,"floor":"wood"})
	var ox:float=R.ox;var oz:float=R.oz
	# bed
	box(ox-6.6,ox-3.6,oz-4.6,oz-1.6,0,.45,Color("#5a3a26"));box(ox-6.5,ox-3.7,oz-4.5,oz-1.7,.45,.7,Color("#e8e4f0"));box(ox-6.4,ox-5.6,oz-4.4,oz-2,.7,.85,Color.WHITE);ob(R,ox-6.7,ox-3.5,oz-4.7,oz-1.5)
	# sofa + tv
	box(ox+1,ox+5,oz+1.6,oz+2.6,0,.5,Color("#3a4a7a"));box(ox+1,ox+5,oz+2.4,oz+2.8,.5,1.1,Color("#3a4a7a"));ob(R,ox+.9,ox+5.1,oz+1.5,oz+2.9)
	box(ox+1.5,ox+4.5,oz-4.9,oz-4.8,.9,2.6,Color("#141418"),.4,.2);box(ox+1.6,ox+4.4,oz-4.8,oz-4.78,1,2.5,Color("#29a7ff"),0,1,.6)
	box(ox+2,ox+4,oz-4.8,oz-4.2,0,.6,Color("#5a3a26"));ob(R,ox+1.4,ox+4.6,oz-5,oz-4.1)
	# armory rack
	box(ox-6.9,ox-6.6,oz+.5,oz+3.5,.5,2.6,Color("#3a3a40"),.5,.4);ob(R,ox-7,ox-6.4,oz+.4,oz+3.6)
	R.spots.append({"x":ox-5,"z":oz-3,"txt":"نام لحد الصبح (حفظ)","fn":func(): sleep()})
	R.spots.append({"x":ox+3,"z":oz+1,"txt":"اقعد على الكنبة","fn":func(): main.player.sit({"x":ox+3,"z":oz+2.1,"h":PI,"y":.5,"ex":ox+3,"ez":oz+.8})})
	R.spots.append({"x":ox-5.6,"z":oz+2,"txt":"مخزن السلاح","fn":func(): main.open_armory()})
	R.spots.append({"x":ox+3,"z":oz-3.6,"txt":"دولاب الهدوم","fn":func(): main.open_outfits()})

func _guns():
	var R:=room("guns","محل السلاح",IX0+440,IZ0,16,30,3.8,{"wall":Color("#4a4d55"),"ceil":Color("#2a2c30"),"lamp":Color("#f0f4ff"),"li":2.8,"floor":"concrete"})
	var ox:float=R.ox;var oz:float=R.oz
	box(ox-6,ox+1,oz+4.4,oz+5.2,0,1.05,Color("#2a2c30"),.4,.4);box(ox-5.9,ox+.9,oz+4.45,oz+5.15,1.05,1.1,Color("#c8e4ff"),.1,.05,.25);ob(R,ox-6.1,ox+1.1,oz+4.3,oz+5.3)
	# lanes divider + rail
	box(ox-7.9,ox+7.9,oz+2.4,oz+2.6,0,1.1,Color("#6a6d75"),.5,.4);ob(R,ox-7.9,ox+7.9,oz+2.3,oz+2.7)
	for i in 4: box(ox-6+i*4-.05,ox-6+i*4+.05,oz-14,oz+2.4,0,2.2,Color("#3a3d45"))
	# racks of guns on the wall
	var ks:=Weapons.WDEF.keys()
	for i in ks.size():
		for side in 2:
			var g:Node3D=main.weapons.gun_mesh(ks[i])
			if not g: continue
			var s:=1.6 if ks[i]=="pistol" or ks[i]=="deagle" else 1.15
			g.scale=Vector3.ONE*s;g.position=Vector3(ox-7.78,1.1+i*.42,oz+7+side*3.2);g.rotation=Vector3(0,(0.0 if side else PI)+PI/2,0);add_child(g)
	main.weapons.build_range(ox,oz)
	# shop keeper
	keeper=Chars.make("gordon");keeper.position=Vector3(ox-2.5,0,oz+5.9);keeper.rotation.y=PI;add_child(keeper);keeper_ap=Chars.animate(keeper);keeper_ap.play("idle")
	R.spots.append({"x":ox-2.5,"z":oz+6.6,"txt":"اشتري سلاح وذخيرة","fn":func(): main.open_gunshop()})
	R.spots.append({"x":ox+4,"z":oz+6.6,"txt":"مهمات صاحب المحل","fn":func(): main.open_wm()})

# ---------------------------------------------------------------- doors in the city
func _city_doors():
	for f in city.food:
		var k:String=f.kind
		if rooms.has(k): doors.append({"x":f.x,"z":f.z,"kind":k,"txt":"ادخل "+str(rooms[k].name)})
	var h:Vector2=city.places.home;doors.append({"x":h.x,"z":h.y,"kind":"home","txt":"ادخل البيت"})
	if city.places.has("museum"): var m:Vector2=city.places.museum;doors.append({"x":m.x,"z":m.y,"kind":"museum","txt":"ادخل المتحف"})
	# the gun shop in Akihabara and the hospital in Shinjuku get their own fronts + signs
	var gp:=_front("akiba",3);city.places["guns"]=Vector2(gp.x,gp.z);doors.append({"x":gp.x,"z":gp.z,"kind":"guns","txt":"ادخل محل السلاح"})
	city._shop_sign(Vector3(gp.x-gp.w.x*1.5,4.2,gp.z-gp.w.y*1.5),gp.w.x,gp.w.y,"محل السلاح","#ff3a3a")
	var hp:=_front("shinjuku",5);city.places["hospital"]=Vector2(hp.x,hp.z)
	city._shop_sign(Vector3(hp.x-hp.w.x*1.5,4.2,hp.z-hp.w.y*1.5),hp.w.x,hp.w.y,"مستشفى ✚","#ff4a5a")

# deterministic facade point on a block of district d; returns {x,z,w:Vector2 outward normal}
func _front(d:String,seed:int)->Dictionary:
	var cand:=[]
	for b in city.blocks:
		if b.d==d: cand.append(b)
	if cand.is_empty(): cand=city.blocks
	var b:Dictionary=cand[seed%cand.size()];var o:=City.HL-1.6
	return {"x":float(b.cx),"z":float(b.cz)+o,"w":Vector2(0,1)}

func door_near(p:Vector3):
	for d in doors:
		if Vector2(p.x-float(d.x),p.z-float(d.z)).length()<2.6: return d
	return null

func spot_near(p:Vector3):
	if inside==null: return null
	for s in inside.spots:
		if Vector2(p.x-float(s.x),p.z-float(s.z)).length()<1.5: return s
	return null

# ---------------------------------------------------------------- enter / leave
func enter(kind:String):
	var R:Dictionary=rooms[kind];var P:Player=main.player
	back=P.position;back_yaw=P.yaw+PI
	inside=R;visible=true;P.position=Vector3(float(R.ox),0,float(R.oz)+float(R.d)/2-1.6);P.yaw=PI;P.cam_yaw=0;P.vel=Vector3.ZERO
	light.global_position=Vector3(float(R.ox),float(R.h)-.4,float(R.oz)-float(R.d)/5);light.light_color=R.lamp;light.light_energy=float(R.li);light.omni_range=maxf(float(R.w),float(R.d))*1.1
	light2.global_position=Vector3(float(R.ox),float(R.h)-.4,float(R.oz)+float(R.d)/4);light2.light_color=R.lamp;light2.light_energy=float(R.li)*.8;light2.omni_range=light.omni_range
	main.sky.set_inside(true);main.msg(str(R.name),"",1.6);main.sfx("door")

func leave(silent:=false):
	if inside==null: return
	var P:Player=main.player;inside=null;visible=false;P.seat=null
	P.position=back;P.yaw=back_yaw;P.cam_yaw=back_yaw+PI
	light.light_energy=0;light2.light_energy=0;main.sky.set_inside(false)
	if not silent: main.sfx("door")

func update(dt:float):
	if keeper and keeper.visible and inside!=null and inside.kind=="guns":
		var P:Player=main.player;keeper.rotation.y=lerp_angle(keeper.rotation.y,atan2(P.position.x-keeper.position.x,P.position.z-keeper.position.z),minf(1,dt*2))
	if inside!=null and inside.has("steam"):
		for p in inside.steam:
			if randf()<dt*8: main.fx.steam(p)

# ---------------------------------------------------------------- shops
func shop_menu(kind:String):
	var items:Array
	match kind:
		"konbini": items=[["أونيجيري",300,"hp",25],["بنتو",900,"hp",60],["مشروب طاقة",400,"stam",1],["شنطة إسعافات",1500,"med",1]]
		"cafe": items=[["قهوة لاتيه",500,"hp",15],["كيكة فراولة",700,"hp",30],["ماتشا",450,"stam",1]]
		"flower": items=[["بوكيه ورد",1200,"gift","ورد"],["دبدوب",2500,"gift","دبدوب"],["شوكولاتة",900,"gift","شوكولاتة"]]
		_: items=[]
	main.open_shop(str(rooms[kind].name),items)

func sit_eat(seat:Dictionary,price:int,txt:String):
	if G.money<price: main.msg("الفلوس مش مكفية","",1.5);return
	G.add_money(-price);G.hp=100;main.player.sit(seat);main.msg(txt,"-¥"+UI.money(price),2.2)

func sleep():
	main.fade(func():
		if G.minute>6*60: G.day+=1
		G.minute=7*60;G.hp=100;G.save_game()
		main.msg("صباح الخير!","اتحفظت اللعبة",2.4))
