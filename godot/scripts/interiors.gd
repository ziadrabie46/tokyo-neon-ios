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

# ---------------------------------------------------------------- decoration helpers
var _font:Font
func label(txt:String,pos:Vector3,yaw:float,px:float,col:Color,emit:=true)->Label3D:
	if _font==null: _font=load("res://fonts/cairo-arabic-900-normal.woff2")
	var l:=Label3D.new();l.text=txt;l.font=_font;l.font_size=64;l.pixel_size=px;l.modulate=col*(1.6 if emit else 1.0);l.modulate.a=1
	l.shaded=false;l.position=pos;l.rotation.y=yaw;l.outline_size=0;add_child(l);return l

# skirting board + coloured band around the four walls of a room
func trim(R:Dictionary,base:Color,band:Color,band_y:=1.05,band_h:=.16):
	var ox:float=R.ox;var oz:float=R.oz;var hw:float=float(R.w)/2;var hd:float=float(R.d)/2
	for y in [[0.0,.14,base],[band_y,band_y+band_h,band]]:
		var a:float=y[0];var b:float=y[1];var c:Color=y[2]
		box(ox-hw,ox+hw,oz-hd,oz-hd+.05,a,b,c,0,.6);box(ox-hw,ox-hw+.05,oz-hd,oz+hd,a,b,c,0,.6);box(ox+hw-.05,ox+hw,oz-hd,oz+hd,a,b,c,0,.6);box(ox-hw,ox+hw,oz+hd-.05,oz+hd,a,b,c,0,.6)

# framed picture / poster on a wall. yaw: 0 = on a wall facing +z (back wall), PI = facing -z, +-PI/2 = side walls
func poster(x:float,y:float,z:float,yaw:float,w:float,h:float,col:Color,frame:=Color("#222226")):
	var n:=Vector3(sin(yaw),0,cos(yaw))
	var f:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=Vector3(w+.12,h+.12,.05);f.mesh=b;f.material_override=_mat(frame,.3,.5);f.position=Vector3(x,y,z)+n*.03;f.rotation.y=yaw;add_child(f)
	var q:=MeshInstance3D.new();var qm:=QuadMesh.new();qm.size=Vector2(w,h);q.mesh=qm;q.material_override=_mat(col,0,.6,.35);q.position=Vector3(x,y,z)+n*.065;q.rotation.y=yaw;add_child(q)

# glowing "window" so rooms do not feel like sealed boxes
func window(x:float,y:float,z:float,yaw:float,w:float,h:float,col:=Color("#bfe0ff")):
	var n:=Vector3(sin(yaw),0,cos(yaw))
	var f:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=Vector3(w+.2,h+.2,.06);f.mesh=b;f.material_override=_mat(Color("#2a2a2e"),.3,.5);f.position=Vector3(x,y,z)+n*.03;f.rotation.y=yaw;add_child(f)
	var q:=MeshInstance3D.new();var qm:=QuadMesh.new();qm.size=Vector2(w,h);q.mesh=qm;q.material_override=_mat(col,0,.2,1.3);q.position=Vector3(x,y,z)+n*.07;q.rotation.y=yaw;add_child(q)

func plant(x:float,z:float,sc:=1.0):
	cyl(x,.25*sc,z,.26*sc,.2*sc,.5*sc,Color("#7a4a30"),0,.7)
	for k in 5:
		var a:=k*TAU/5.0
		var l:=cyl(x+cos(a)*.14*sc,.78*sc,z+sin(a)*.14*sc,.0,.2*sc,.7*sc,Color("#3a9a4a").darkened(randf()*.25),0,.7)
		l.rotation=Vector3(sin(a)*.35,0,-cos(a)*.35)

# a staff member standing at (x,z) looking towards (tx,tz)
func staff(R:Dictionary,model:String,x:float,z:float,tx:float,tz:float)->Node3D:
	var k:=Chars.make(model);k.position=Vector3(x,0,z);k.rotation.y=atan2(tx-x,tz-z);add_child(k)
	var ap:=Chars.animate(k)
	if ap and ap.has_animation("idle"): ap.play("idle")
	return k

# open shelving unit running along x (double sided) with products on every board
func shelf_unit(R:Dictionary,x0:float,x1:float,z:float,rows:=4,hgt:=1.75,pal:Array=[]):
	if pal.is_empty(): pal=[Color("#ff4a4a"),Color("#40a0ff"),Color("#ffd040"),Color("#50d070"),Color("#f4f4f4"),Color("#ff8a20"),Color("#d060ff"),Color("#8a5a3a")]
	box(x0,x1,z-.03,z+.03,0,hgt,Color("#e4e6ea"),.2,.5)
	box(x0-.04,x0,z-.3,z+.3,0,hgt,Color("#b8bcc4"),.3,.4);box(x1,x1+.04,z-.3,z+.3,0,hgt,Color("#b8bcc4"),.3,.4)
	box(x0,x1,z-.3,z+.3,hgt,hgt+.04,Color("#b8bcc4"),.3,.4)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;var bm:=BoxMesh.new();bm.size=Vector3(1,1,1);mm.mesh=bm
	var L:=[];var C:=[]
	for r in rows:
		var y:=.12+r*((hgt-.25)/rows)
		box(x0,x1,z-.3,z+.3,y,y+.03,Color("#cfd2d8"),.3,.4)
		box(x0,x1,z-.31,z-.3,y,y+.06,Color("#ffd23f"),0,.6,.5);box(x0,x1,z+.3,z+.31,y,y+.06,Color("#ffd23f"),0,.6,.5)   # price rail
		for sd in [-1,1]:
			var x:=x0+.12
			while x<x1-.1:
				var wd:=randf_range(.14,.26);var ht:=randf_range(.18,.36);var dp:=randf_range(.14,.2)
				L.append(Transform3D(Basis.from_scale(Vector3(wd,ht,dp)),Vector3(x+wd/2,y+.03+ht/2,z+sd*.17)))
				C.append(pal[(L.size()*7+r*3)%pal.size()])
				x+=wd+.03
	mm.instance_count=L.size()
	for i in L.size(): mm.set_instance_transform(i,L[i]);mm.set_instance_color(i,C[i])
	var mi:=MultiMeshInstance3D.new();mi.multimesh=mm;var pm:=StandardMaterial3D.new();pm.vertex_color_use_as_albedo=true;pm.roughness=.45;mi.material_override=pm;add_child(mi)
	ob(R,x0-.05,x1+.05,z-.33,z+.33)

# ---------------------------------------------------------------- rooms
func _konbini():
	var R:=room("konbini","كونبيني 24 ساعة",IX0,IZ0,15,11,3.4,{"wall":Color("#c8ccd2"),"floor":"tile"})
	var ox:float=R.ox;var oz:float=R.oz
	var cols:=[Color("#ff4a4a"),Color("#40a0ff"),Color("#ffd040"),Color("#50d070"),Color.WHITE,Color("#ff8a20"),Color("#d060ff"),Color("#8a5a3a")]
	trim(R,Color("#5a5e66"),Color("#2fbf5a"),1.1,.22)
	for z in [oz-1.8,oz+1.2]: shelf_unit(R,ox-5.5,ox+2.5,z,4,1.75,cols)
	for z in [oz-3.3,oz+2.7]: shelf_unit(R,ox-4.5,ox+.5,z,3,1.35,cols)
	box(ox-7.4,ox+1,oz-5.5,oz-4.6,0,2.6,Color("#c8ccd2"),.5,.3);box(ox-7.3,ox+.9,oz-4.6,oz-4.55,.2,2.4,Color("#e8f4ff"),0,1,.9);ob(R,ox-7.5,ox+1.1,oz-5.5,oz-4.25)
	# drinks fridge: shelves + bottles in front of the glow, door frames, cold light strip
	var bm2:=MultiMesh.new();bm2.transform_format=MultiMesh.TRANSFORM_3D;bm2.use_colors=true;var cm:=CylinderMesh.new();cm.top_radius=.04;cm.bottom_radius=.045;cm.height=.26;cm.radial_segments=8;bm2.mesh=cm
	var BL:=[];var BC:=[]
	for y in [.4,.9,1.4,1.9]:
		box(ox-7.3,ox+.9,oz-4.55,oz-4.3,y-.03,y,Color("#aab0b8"),.5,.3)
		var x:=ox-7.2
		while x<ox+.8: BL.append(Vector3(x,y+.13,oz-4.42));BC.append(cols[BL.size()*5%cols.size()]);x+=.13
	bm2.instance_count=BL.size()
	for i in BL.size(): bm2.set_instance_transform(i,Transform3D(Basis(),BL[i]));bm2.set_instance_color(i,BC[i])
	var bmi:=MultiMeshInstance3D.new();bmi.multimesh=bm2;var bpm:=StandardMaterial3D.new();bpm.vertex_color_use_as_albedo=true;bpm.roughness=.2;bpm.metallic=.2;bmi.material_override=bpm;add_child(bmi)
	for k in 6: box(ox-7.4+k*1.4-.03,ox-7.4+k*1.4+.03,oz-4.55,oz-4.45,.15,2.45,Color("#30343a"),.5,.3)
	label("ONIGIRI · BENTO · DRINKS",Vector3(ox-3.2,3.0,oz-5.42),0,.011,Color("#2fff7a"))
	label("24 ساعة",Vector3(ox+4.6,2.6,oz-5.42),0,.012,Color("#ffd23f"))
	poster(ox+4.6,1.8,oz-5.43,0,1.2,1.6,Color("#ff5a7a"));poster(ox+6.2,1.8,oz-5.43,0,1.2,1.6,Color("#40a0ff"))
	window(ox+7.46,1.9,oz-2.6,-PI/2,2.6,1.3);window(ox-7.46,1.9,oz+2.4,PI/2,2.6,1.3)
	# cashier counter along z with the clerk behind it
	box(ox+3.7,ox+4.5,oz-.2,oz+2.4,0,1.05,Color("#6a7a8a"),.3,.4);box(ox+3.68,ox+4.52,oz-.22,oz+2.42,1.05,1.1,Color("#e8f0f8"),.2,.3)
	box(ox+3.9,ox+4.35,oz+.6,oz+1.2,1.1,1.35,Color("#222428"));box(ox+3.95,ox+4.3,oz+.65,oz+1.15,1.2,1.4,Color("#40e0a0"),0,.4,1.2);ob(R,ox+3.6,ox+4.6,oz-.3,oz+2.5)
	box(ox+5.9,ox+7.4,oz-.4,oz+2.6,.0,2.0,Color("#d8dade"),.2,.4);for yy in [.5,1.0,1.5]: box(ox+5.9,ox+6.1,oz-.4,oz+2.6,yy,yy+.03,Color("#9aa0a8"))
	staff(R,"jessica",ox+5.2,oz+1.1,ox+3,oz+1.1)
	plant(ox-6.8,oz+4.7,1.1);plant(ox+6.8,oz+4.7,1.1)
	R.spots.append({"x":ox+2.9,"z":oz+1.1,"txt":"اشتري من الكاشير","fn":func(): shop_menu("konbini")})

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
	trim(R,Color("#1e1410"),Color("#c0392b"),1.0,.14)
	# bowls + chopsticks on the bar, hanging banners, menu board, chef
	for k in 6:
		var bx:=ox-4.0+k*1.6;cyl(bx,1.17,oz-1.25,.17,.1,.1,Color("#f4f0e8"),0,.3);cyl(bx,1.215,oz-1.25,.15,.15,.02,Color("#d8892a"),0,.5)
		box(bx+.12,bx+.13,oz-1.0,oz-.7,1.12,1.13,Color("#5a3a20"))
	for k in 4:
		var bx:=ox-4.5+k*3.0;box(bx-.45,bx+.45,oz-.55,oz-.5,1.9,2.5,Color("#b02a20"),0,.8,.15);box(bx-.45,bx+.45,oz-.55,oz-.5,1.85,1.9,Color("#1a1210"))
		label("رامن",Vector3(bx,2.2,oz-.46),0,.007,Color("#fff0d0"),false)
	box(ox-5.9,ox-3.3,oz+4.46,oz+4.5,1.2,2.8,Color("#14100c"),0,.8);box(ox-5.95,ox-3.25,oz+4.44,oz+4.46,1.15,2.85,Color("#8a5a32"))
	label("المنيو",Vector3(ox-4.6,2.55,oz+4.4),PI,.007,Color("#ffd23f"))
	label("رامن ١٠٠٪   ¥900\nجيوزا      ¥500\nشاي أخضر  ¥200",Vector3(ox-4.6,1.8,oz+4.4),PI,.0055,Color("#fff0d0"),false)
	window(ox+6.45,1.8,oz+1.5,-PI/2,2.2,1.1,Color("#ffb066"));poster(ox+6.46,1.8,oz-2.6,-PI/2,1.0,1.4,Color("#e04a3a"))
	staff(R,"paul",ox,oz-2.65,ox,oz+3)
	for k in 3: cyl(ox-1+k*1.0,1.16,oz-4.0,.22,.2,.28,Color("#c8ccd4"),.7,.3)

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
	trim(R,Color("#8a7a6a"),Color("#ff7aa8"),1.0,.18)
	# back-wall display shelves loaded with pots + hanging garlands + a neon sign
	for y in [.9,1.6,2.3]:
		box(ox-4.6,ox+4.6,oz-4.45,oz-4.0,y,y+.05,Color("#8a5a32"),0,.7)
		var x:=ox-4.4
		while x<ox+4.4:
			var c:Color=fc[int(x*3.0+y*5.0+100.0)%fc.size()]
			cyl(x,y+.18,oz-4.2,.13,.1,.26,Color("#c8a078"),0,.8);var fl:=MeshInstance3D.new();var sm2:=SphereMesh.new();sm2.radius=.14;sm2.height=.26;fl.mesh=sm2;fl.material_override=_mat(c,0,.6,.15);fl.position=Vector3(x,y+.42,oz-4.2);add_child(fl)
			x+=.55
	for k in 7:
		var gx:=ox-4.5+k*1.5;box(gx-.01,gx+.01,oz-3.2+k%2*.6,oz-3.18+k%2*.6,2.5,3.2,Color("#2f7a3a"));cyl(gx,2.45,oz-3.19+k%2*.6,.14,.14,.2,fc[k%fc.size()],0,.6,.2)
	label("محل ورد",Vector3(ox,3.0,oz-4.46),0,.012,Color("#ff7aa8"))
	for k in 4: cyl(ox-1.2+k*.8,1.13,oz-3.2,.1,.08,.25,Color("#c8e4ff"),.1,.1)
	for k in 4:
		var c2:Color=fc[k%fc.size()];var bb:=MeshInstance3D.new();var bs:=SphereMesh.new();bs.radius=.13;bs.height=.22;bb.mesh=bs;bb.material_override=_mat(c2,0,.6,.15);bb.position=Vector3(ox-1.2+k*.8,1.36,oz-3.2);add_child(bb)
	for tx in [-1.8,1.8]: box(ox+tx-.3,ox+tx+.3,oz+1.4,oz+2.0,0,.7,Color("#8a5a32"));cyl(ox+tx,.82,oz+1.7,.2,.16,.22,Color("#c8a078"),0,.7);var tb:=MeshInstance3D.new();var tbs:=SphereMesh.new();tbs.radius=.26;tbs.height=.44;tb.mesh=tbs;tb.material_override=_mat(fc[int(tx*5.0+10.0)%fc.size()],0,.6,.15);tb.position=Vector3(ox+tx,1.12,oz+1.7);add_child(tb);ob(R,ox+tx-.35,ox+tx+.35,oz+1.35,oz+2.05)
	window(ox+5.46,1.8,oz+1.0,-PI/2,2.4,1.2);window(ox-5.46,1.8,oz+1.0,PI/2,2.4,1.2)
	staff(R,"jessica",ox,oz-4.0,ox,oz+3)
	R.spots.append({"x":ox,"z":oz-2,"txt":"اشتري ورد وهدايا","fn":func(): shop_menu("flower")})

func _cafe():
	var R:=room("cafe","كافيه",IX0+180,IZ0,14,10,3.3,{"wall":Color("#a8927a"),"lamp":Color("#ffe2b0"),"floor":"wood"})
	var ox:float=R.ox;var oz:float=R.oz
	trim(R,Color("#3a2618"),Color("#e0a050"),1.0,.14)
	box(ox-6.4,ox-3.1,oz-3.5,oz-2.9,0,1.05,Color("#5a3a26"),0,.5);box(ox-6.5,ox-3.0,oz-3.55,oz-2.85,1.05,1.1,Color("#e8dcc8"),.1,.3);ob(R,ox-6.6,ox-2.9,oz-3.6,oz-2.8)
	box(ox-6.4,ox-3.1,oz-4.92,oz-4.7,.0,.9,Color("#3a2618"));box(ox-6.4,ox-3.1,oz-4.92,oz-4.7,.9,.95,Color("#e8dcc8"))
	box(ox-5.6,ox-4.8,oz-4.85,oz-4.5,.95,1.45,Color("#c8ccd4"),.8,.25);cyl(ox-5.2,1.62,oz-4.7,.12,.12,.2,Color("#30343a"),.6,.3)
	for k in 4: box(ox-6.3+k*.35,ox-6.1+k*.35,oz-4.9,oz-4.75,1.5,1.7,Color("#e8dcc8"),0,.5)
	for k in 8: cyl(ox-6.2+k*.4,1.55,oz-4.88,.1,.1,.18,Color.from_hsv(randf(),.15,.9),0,.5)
	label("المنيو",Vector3(ox-4.75,2.8,oz-4.96),0,.009,Color("#ffd23f"))
	label("لاتيه ¥500\nكيك ¥700\nماتشا ¥450",Vector3(ox-4.75,2.15,oz-4.96),0,.0055,Color("#fff0d0"),false)
	for tp in [[1.0,-2.0],[4.5,-2.0],[1.0,1.8],[4.5,1.8]]:
		var px:float=ox+tp[0];var pz:float=oz+tp[1]
		box(px-.005,px+.005,pz-.005,pz+.005,2.0,3.3,Color("#222222"));cyl(px,1.92,pz,.18,.3,.22,Color("#ffcf7a"),0,.4,2.2)
	plant(ox+6.4,oz-4.4,1.2);plant(ox-6.5,oz+4.4,1.2);plant(ox+6.4,oz+4.4,1.0)
	window(ox+6.96,1.9,oz-1.0,-PI/2,3.0,1.3,Color("#ffe6b0"));window(ox-6.96,1.9,oz+1.5,PI/2,3.0,1.3,Color("#ffe6b0"))
	poster(ox+2.8,1.9,oz-4.96,0,1.4,1.0,Color("#8a5a3a"));poster(ox+5.0,1.9,oz-4.96,0,1.0,1.0,Color("#d0a060"))
	staff(R,"andrew",ox-4.75,oz-4.1,ox-4.75,oz+3)
	R.spots.append({"x":ox-4.8,"z":oz-2.4,"txt":"اطلب من الكاشير","fn":func(): shop_menu("cafe")})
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
	trim(R,Color("#5a5448"),Color("#8a2a2a"),1.2,.25)
	# columns, benches, rope posts round the T-rex, plaques, banners, guard
	for k in 6:
		for sx in [-1,1]:
			var cx:float=ox+sx*15.2;var cz:float=oz-9.5+k*4.0;cyl(cx,4.0,cz,.45,.5,8.0,Color("#d8d0c0"),0,.7);cyl(cx,.15,cz,.62,.62,.3,Color("#9a927f"));cyl(cx,7.85,cz,.62,.62,.3,Color("#9a927f"));ob(R,cx-.6,cx+.6,cz-.6,cz+.6)
	for k in 3: box(ox-2+k*2.0-.8,ox-2+k*2.0+.8,oz+8.0,oz+8.5,0,.45,Color("#6a4a30"));ob(R,ox-2.8+k*2.0,ox-1.2+k*2.0,oz+7.9,oz+8.6)
	for a in 14:
		var ang:=a*TAU/14.0;var rx:=ox+cos(ang)*8.4;var rz:=oz-3.0+sin(ang)*5.6
		if rz>oz+1.6 and absf(rx-ox)<3.0: continue
		cyl(rx,.5,rz,.04,.04,1.0,Color("#c8a040"),.8,.3);cyl(rx,1.02,rz,.08,.08,.05,Color("#c8a040"),.8,.3)
	box(ox-1.4,ox+1.4,oz+1.0,oz+1.4,.0,.8,Color("#1a1a1e"));label("TYRANNOSAURUS REX",Vector3(ox,.65,oz+1.42),0,.006,Color("#ffd23f"))
	label("متحف طوكيو الوطني",Vector3(ox,7.0,oz-11.85),0,.028,Color("#ffd23f"))
	for k in 4: box(ox-13+k*8.6-.9,ox-13+k*8.6+.9,oz-11.9,oz-11.85,3.4,6.2,Color.from_hsv(.02+k*.07,.6,.55),0,.8,.2)
	window(ox-15.9,4.5,oz+1.0,PI/2,5.0,2.5,Color("#cfe6ff"));window(ox+15.9,4.5,oz+1.0,-PI/2,5.0,2.5,Color("#cfe6ff"))
	staff(R,"peter",ox+5.0,oz+9.5,ox,oz-3)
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
	trim(R,Color("#4a3a2c"),Color("#c0a070"),1.0,.1)
	box(ox+1.6,ox+4.4,oz-.4,oz+.8,0,.04,Color("#7a2a3a"),0,.9)   # rug
	box(ox+2.3,ox+3.7,oz-.1,oz+.5,.0,.4,Color("#5a3a26"));box(ox+2.2,ox+3.8,oz-.15,oz+.55,.4,.44,Color("#c8e4ff"),.1,.1,.2)
	box(ox+5.9,ox+6.9,oz-1.0,oz+1.0,0,2.0,Color("#6a4a30"),0,.6);for yy in [.5,1.0,1.5]: box(ox+5.9,ox+6.9,oz-1.0,oz+1.0,yy,yy+.03,Color("#3a2618"))
	for k in 12: box(ox+6.0+(k%3)*.28,ox+6.2+(k%3)*.28,oz-.9+k*.15,oz-.78+k*.15,.55+(k%3)*.5,.95+(k%3)*.5,Color.from_hsv(randf(),.5,.7))
	ob(R,ox+5.8,ox+7.0,oz-1.1,oz+1.1)
	box(ox-3.3,ox-2.9,oz-4.5,oz-4.1,0,.5,Color("#5a3a26"));cyl(ox-3.1,.85,oz-4.3,.14,.2,.3,Color("#ffcf7a"),0,.4,1.8)
	plant(ox-6.5,oz+4.4,1.2);plant(ox+6.5,oz-4.4,1.1)
	window(ox-.5,1.7,oz-4.96,0,2.6,1.4,Color("#8ab8ff"));window(ox+6.96,1.7,oz+3.2,-PI/2,2.4,1.3,Color("#8ab8ff"))
	poster(ox-5.4,2.0,oz-4.96,0,.9,1.2,Color("#ff5aa8"));poster(ox-4.1,2.0,oz-4.96,0,.9,1.2,Color("#40d0ff"))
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
	trim(R,Color("#16181c"),Color("#ff3a3a"),1.4,.08)
	label("محل السلاح",Vector3(ox,3.1,oz+7.4),0,.02,Color("#ff3a3a"))
	label("GUNS · AMMO · ARMOR",Vector3(ox,2.55,oz+7.4),0,.009,Color("#ffd23f"))
	box(ox-7.9,ox-7.8,oz+5.5,oz+10.5,.5,2.5,Color("#22252b"),.3,.5)   # peg-board behind the guns
	for k in 3: poster(ox+7.86,1.9,oz+6.5+k*1.6,-PI/2,1.0,1.3,Color.from_hsv(.0+k*.08,.7,.6))
	box(ox+4,ox+7.8,oz+4.4,oz+5.2,0,1.05,Color("#22252b"),.4,.4);box(ox+4,ox+7.8,oz+4.4,oz+5.2,1.05,1.1,Color("#c8e4ff"),.1,.05,.25);ob(R,ox+3.9,ox+7.9,oz+4.3,oz+5.3)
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
