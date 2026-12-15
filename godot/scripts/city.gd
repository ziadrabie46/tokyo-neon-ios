class_name City extends Node3D
# Procedural Tokyo: the same 10x10 block layout as the web version (roads, districts, landmarks, beach, airport).

const N:=10
const ROAD:=18.0
const PITCH:=88.0
const SIDE:=4.0
const HALF:=N*PITCH/2.0            # 440
const LOT:=PITCH-ROAD-2*SIDE
const E2:=HALF+ROAD/2.0            # 449, outer road edge
const HL:=PITCH/2.0-ROAD/2.0       # 35, half size of a block
const TOWER:=Vector2i(6,4)
const SN:=Vector2i(2,8)            # Shibuya crossing
const SPECIAL:={"0,6":"museum","9,3":"skytree","8,1":"shrine","1,4":"stadium","2,2":"build","7,5":"gas","5,8":"parking","8,8":"court"}
const DN:={"museum":"متحف طوكيو الوطني","skytree":"سكاي تري","shrine":"معبد أساكوسا","stadium":"ملعب طوكيو","build":"موقع بناء","gas":"بنزينة نيون","parking":"جراج عمومي","court":"ملاعب وجنينة أطفال","beach":"شط أودايبا","shinjuku":"شينجوكو","akiba":"أكيهابارا","shibuya":"شيبويا","ginza":"غينزا","roppongi":"روبونغي","park":"حديقة يويوغي","tower":"برج ميناتو","air":"مطار نيون"}
const DC:={"museum":"#e8d8b0","skytree":"#8ad8ff","shrine":"#ff5a3a","stadium":"#7cff6b","build":"#ffb020","gas":"#ff2e88","parking":"#9fa8ff","court":"#ff9f43","beach":"#ffe08a","shinjuku":"#29e7ff","akiba":"#b56bff","shibuya":"#ff2e88","ginza":"#ffd23f","roppongi":"#7cff6b","park":"#5fd17a","tower":"#ff5a1f","air":"#b56bff"}
const DP:={"shinjuku":{"h":[45,120],"st":["office","office","warm"],"sg":.45},"akiba":{"h":[16,40],"st":["neon","warm","brick"],"sg":1.0},
	"shibuya":{"h":[18,46],"st":["neon","warm","office","brick"],"sg":.85},"ginza":{"h":[20,40],"st":["white","white","office"],"sg":.45},"roppongi":{"h":[22,85],"st":["office","warm","brick"],"sg":.4}}
const STY:={"office":["#6a7488",["#d8ecff","#a8d0ff","#fff1d0"],.55,true],"warm":["#8a6e5c",["#ffc56e","#ffaa55","#ffe2a6"],.45,false],
	"neon":["#5e4a6e",["#ff6ad5","#76f0ff","#fff07a","#ffffff"],.5,false],"white":["#d8d0c4",["#fff4dc","#ffe6b0"],.62,false],"brick":["#7a4a3a",["#ffcf8a","#ffe0b0"],.4,false]}
const NE:=["#ff2e88","#29e7ff","#ffd23f","#7cff6b","#b56bff","#ff7a2e","#ffffff"]
const VT:=["ラーメン","カラオケ","居酒屋","寿司","ゲーム","ホテル","薬局","焼肉","喫茶","アニメ","漫画","パチンコ"]
const HT:=["TOKYO","NEON","東京","24H","ARCADE","KARAOKE","HOTEL","カフェ","SALE","ラーメン","ゲーム","BAR"]
const SHOPN:={"konbini":"كونبيني 24 ساعة","ramen":"مطعم رامن","flower":"محل ورد","cafe":"كافيه"}

static func rc(i:float)->float: return -HALF+i*PITCH
static func bc(b:float)->float: return -HALF+b*PITCH+PITCH/2.0

var seed_:=20261201
func rnd()->float:
	seed_=(seed_*16807)%2147483647
	return float(seed_)/2147483647.0
func rr(a:float,b:float)->float: return a+rnd()*(b-a)
func pick(a:Array): return a[int(rnd()*a.size())%a.size()]

# collision: rectangles [x0,x1,z0,z1] per block ("bx,bz") + free list (beach/airport)
var obs:={}
var obs_free:=[]
var bld:=[]                 # [x0,x1,z0,z1,h] for every building (camera + minimap)
var food:=[]                # {x,z,kind}
var lamps:=[]               # Vector3 lamp head positions
var signs_mats:=[]
var places:={}              # named points for missions
var neon_mats:={}
var facade_mats:={}
var window_mats:=[]
var trees:=[]
var blocks:=[]
var lowq:=false

const RAILX:=-HALF+3*PITCH
const AF:={"x0":-340.0,"x1":340.0,"z0":E2-2,"z1":E2+170,"rz":E2+105}
const BEACH:={"x0":E2,"x1":E2+48,"z0":-HALF+20,"z1":HALF-80}
const PIER:={"x1":E2+140,"z":60.0}

static func district(bx:int,bz:int)->String:
	var k:="%d,%d"%[bx,bz]
	if SPECIAL.has(k): return SPECIAL[k]
	if bx==TOWER.x and bz==TOWER.y: return "tower"
	if bx>=4 and bx<=5 and bz>=4 and bz<=5: return "park"
	if bz<=3 and bx<=3: return "shinjuku"
	if bz<=3 and bx>=6: return "akiba"
	if bz>=6 and bx<=3: return "shibuya"
	if bz>=6 and bx>=6: return "ginza"
	return "roppongi"

static func dist_of(x:float,z:float)->String:
	if z>E2: return "air"
	if x>E2: return "beach"
	return district(clampi(int(floor((x+HALF)/PITCH)),0,N-1),clampi(int(floor((z+HALF)/PITCH)),0,N-1))

# ground under (x,z): 0 road, 1 pavement, 2 grass (park), 3 sand (beach), 4 other lot
static func surface(x:float,z:float)->int:
	if x>E2: return 3 if z<=E2 else 0
	if z>E2: return 0
	var ox:=absf(fposmod(x+HALF+PITCH/2.0,PITCH)-PITCH/2.0)   # distance to the nearest road centre line (x)
	var oz:=absf(fposmod(z+HALF+PITCH/2.0,PITCH)-PITCH/2.0)
	var d:=minf(ox,oz)
	if d<=ROAD/2.0: return 0
	if d<=ROAD/2.0+SIDE: return 1
	var bx:=clampi(int(floor((x+HALF)/PITCH)),0,N-1);var bz:=clampi(int(floor((z+HALF)/PITCH)),0,N-1)
	if district(bx,bz)=="park": return 2
	return 4

# is the point (x,z) with radius r blocked? (same rules as the web version)
func solid(x:float,z:float,r:float)->bool:
	var E:=E2-1
	if z>E-r and x>AF.x0+r and x<AF.x1-r and z<AF.z1-r:
		for o in obs_free:
			if x>o[0]-r and x<o[1]+r and z>o[2]-r and z<o[3]+r: return true
		return false
	if x>E-r and z>BEACH.z0+r and z<BEACH.z1-r:
		if x<BEACH.x1-r or (absf(z-PIER.z)<2.6-r and x<PIER.x1-r): return false
		return true
	if x<-E+r or x>E-r or z<-E+r or z>E-r: return true
	var tx:=x+HALF;var tz:=z+HALF;var bx:=int(floor(tx/PITCH));var bz:=int(floor(tz/PITCH))
	if bx<0 or bz<0 or bx>=N or bz>=N: return false
	var L=obs.get("%d,%d"%[bx,bz])
	if L!=null:
		for o in L:
			if x>o[0]-r and x<o[1]+r and z>o[2]-r and z<o[3]+r: return true
	return false

func ground_y(x:float,z:float)->float:
	var tx:=x+HALF;var tz:=z+HALF
	if tx<0 or tz<0 or tx>N*PITCH or tz>N*PITCH: return 0.0
	var lx:=fmod(tx,PITCH);var lz:=fmod(tz,PITCH)
	if lx>ROAD/2 and lx<PITCH-ROAD/2 and lz>ROAD/2 and lz<PITCH-ROAD/2: return 0.18
	return 0.0

func add_obs(x0:float,x1:float,z0:float,z1:float,h:float=10.0):
	var bx0:=int(floor((x0+HALF)/PITCH));var bx1:=int(floor((x1+HALF)/PITCH))
	var bz0:=int(floor((z0+HALF)/PITCH));var bz1:=int(floor((z1+HALF)/PITCH))
	var added:=false
	for bx in range(bx0,bx1+1):
		for bz in range(bz0,bz1+1):
			if bx<0 or bz<0 or bx>=N or bz>=N: continue
			var k:="%d,%d"%[bx,bz]
			if not obs.has(k): obs[k]=[]
			obs[k].append([x0,x1,z0,z1]);added=true
	if not added: obs_free.append([x0,x1,z0,z1])
	bld.append([x0,x1,z0,z1,h])

# ---------------- textures ----------------
func _facade(wall:String,lit:Array,p:float,glass:bool)->Array:
	var W:=256;var H:=512
	var a:=Image.create(W,H,false,Image.FORMAT_RGBA8);var e:=Image.create(W,H,false,Image.FORMAT_RGBA8)
	var wc:=Color(wall);a.fill(wc);e.fill(Color.BLACK)
	for i in 1500:
		var v:=0.0 if rnd()<.5 else 1.0
		a.fill_rect(Rect2i(int(rnd()*W),int(rnd()*H),int(rr(1,4)),int(rr(1,4))),wc.lerp(Color(v,v,v),rnd()*.06))
	for i in 30:
		a.fill_rect(Rect2i(int(rnd()*W),int(rnd()*H),int(rr(1,3)),int(rr(20,90))),wc.darkened(rnd()*.1))
	var gA:=Color("#5a7aa8") if glass else Color("#3a4458");var gB:=Color("#22344e") if glass else Color("#141a26")
	for r in 15:
		a.fill_rect(Rect2i(0,r*32+29,W,3),wc.lightened(.08));a.fill_rect(Rect2i(0,r*32+31,W,1),wc.darkened(.25))
		for c in 8:
			var X:=c*32+4;var Y:=r*32+5;var w:=24;var h:=21
			for yy in h:
				a.fill_rect(Rect2i(X,Y+yy,w,1),gA.lerp(gB,absf(float(yy)/h-.5)*2.0 if false else float(yy)/h))
			a.fill_rect(Rect2i(X-1,Y-1,w+2,1),wc.lightened(.18));a.fill_rect(Rect2i(X+w/2,Y,1,h),wc.lightened(.1))
			if rnd()<p:
				var col:=Color(pick(lit))*rr(.45,1.0)
				for yy in h:
					e.fill_rect(Rect2i(X,Y+yy,w,1),col*(0.55+0.45*float(yy)/h))
				if rnd()<.35:
					for s in range(0,h,3): e.fill_rect(Rect2i(X,Y+s,w,1),col*.4)
				if rnd()<.25: e.fill_rect(Rect2i(X+int(rr(2,w-8)),Y+int(rr(6,h-10)),int(rr(4,7)),h-6),Color(0,0,0))
			if not glass and rnd()<.15: a.fill_rect(Rect2i(X+3,Y+h-6,10,6),Color("#8a8f98"))
			a.fill_rect(Rect2i(X,Y+h,w,2),wc.lightened(.2))
	var sy:=15*32;a.fill_rect(Rect2i(0,sy,W,32),Color("#14101c"))
	for c in 4:
		var X:=c*64+4;var col:=Color(pick(lit))
		a.fill_rect(Rect2i(X,sy+10,56,20),Color("#3a3020"))
		for yy in 20: e.fill_rect(Rect2i(X,sy+10+yy,56,1),col*lerpf(.75,.35,float(yy)/20.0))
		e.fill_rect(Rect2i(X,sy+16,56,1),col*.15);e.fill_rect(Rect2i(X,sy+22,56,1),col*.15)    # shelves
		for k in int(rr(1,4)):                                                                    # shoppers / goods
			var px:=X+int(rr(3,50));e.fill_rect(Rect2i(px,sy+15,3,15),Color(0,0,0));e.fill_rect(Rect2i(px,sy+13,3,2),Color(0,0,0))
		for k in 3: e.fill_rect(Rect2i(X+14+k*14,sy+10,1,20),Color(0,0,0));a.fill_rect(Rect2i(X+14+k*14,sy+10,1,20),Color("#202028"))  # mullions
		var aw:=Color(pick(["#ff2e88","#29e7ff","#ffd23f","#c0392b","#f5f5f5"]))
		a.fill_rect(Rect2i(X-2,sy+3,60,6),aw);e.fill_rect(Rect2i(X-2,sy+3,60,6),aw*.5)
	a.generate_mipmaps();e.generate_mipmaps()
	return [ImageTexture.create_from_image(a),ImageTexture.create_from_image(e)]

func _noise_tex(base:Color,n:int,amt:float,sz:int=256,spots:=Color(0,0,0,0))->ImageTexture:
	var im:=Image.create(sz,sz,false,Image.FORMAT_RGBA8);im.fill(base)
	for i in n:
		var v:=rnd()
		im.fill_rect(Rect2i(int(rnd()*sz),int(rnd()*sz),int(rr(1,3)),int(rr(1,3))),base.lerp(Color(v,v,v),amt))
	if spots.a>0:
		for i in 40: im.fill_rect(Rect2i(int(rnd()*sz),int(rnd()*sz),int(rr(6,26)),int(rr(6,26))),base.lerp(spots,rnd()*spots.a))
	im.generate_mipmaps();return ImageTexture.create_from_image(im)

func _tiles_tex()->ImageTexture:
	var im:=Image.create(256,256,false,Image.FORMAT_RGBA8);im.fill(Color("#4a4852"))
	for i in 4:
		for j in 4:
			var c:=Color.from_hsv(.7,.06,rr(.38,.48));im.fill_rect(Rect2i(i*64+2,j*64+2,60,60),c)
	for i in 3000:
		var v:=rnd();im.fill_rect(Rect2i(int(rnd()*256),int(rnd()*256),1,1),Color(v,v,v,1).lerp(Color("#555"),.8))
	im.generate_mipmaps();return ImageTexture.create_from_image(im)

func _road_tex()->ImageTexture:
	var W:=256;var H:=256;var im:=Image.create(W,H,false,Image.FORMAT_RGBA8);var base:=Color("#36353c");im.fill(base)
	for i in 9000:
		var v:=rnd();im.fill_rect(Rect2i(int(rnd()*W),int(rnd()*H),1,1),base.lerp(Color(v,v,v),.18))
	for i in 25: im.fill_rect(Rect2i(int(rnd()*W),int(rnd()*H),int(rr(10,50)),int(rr(4,20))),base.darkened(rr(.05,.18)))
	im.generate_mipmaps();return ImageTexture.create_from_image(im)

func mat(col:String,rough:=.8,metal:=0.0,emis:=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(col);m.roughness=rough;m.metallic=metal
	if emis>0: m.emission_enabled=true;m.emission=Color(col);m.emission_energy_multiplier=emis
	return m

func neon(col:String,k:=3.0)->StandardMaterial3D:
	var key:="%s%.1f"%[col,k]
	if neon_mats.has(key): return neon_mats[key]
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(col)*k
	m.albedo_color.a=1.0
	neon_mats[key]=m;return m

# ---------------- build ----------------
var B:={}
func batch(k:String)->Batch:
	if not B.has(k): B[k]=Batch.new()
	return B[k]

var label_count:=0
var max_labels:=160
var sign_font:Font

func build_all(quality:String):
	lowq=quality=="low"
	max_labels=60 if quality=="low" else (110 if quality=="mid" else 180)
	var sf:=SystemFont.new();sf.font_names=PackedStringArray(["Noto Sans CJK JP","Hiragino Sans","Yu Gothic","Meiryo","Noto Sans JP","Droid Sans Fallback","sans-serif"]);sf.font_weight=800
	sign_font=sf
	for k in STY:
		var s:Array=STY[k];var t:=_facade(s[0],s[1],s[2],s[3])
		var m:=StandardMaterial3D.new();m.albedo_texture=t[0];m.emission_enabled=true;m.emission_texture=t[1];m.emission=Color.BLACK;m.emission_operator=BaseMaterial3D.EMISSION_OP_ADD;m.emission_energy_multiplier=1.6
		m.roughness=.25 if s[3] else .82;m.metallic=.5 if s[3] else .04;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		facade_mats[k]=m;window_mats.append(m)
	_ground()
	for bx in N:
		for bz in N:
			_block(bx,bz)
	_landmark_tower();_beach();_airport();_rail();_sea_and_mountain();_lamps();_road_marks()
	# commit batches
	var mats:={"road":_road_mat(),"side":_side_mat(),"curb":mat("#8a8a90",.7),"roof":mat("#2a2830",.9),"grass":_grass_mat(),
		"edge":neon("#d8f4ff",2.5),"white":mat("#e8e4dc",.6),"red":mat("#c8241c",.55,0,.15),"metal":mat("#8a8e96",.4,.7),"dark":mat("#1c1a22",.8),
		"wood":mat("#6a4a32",.8),"sand":_sand_mat(),"mark":mat("#e8e8e2",.6),"yellow":mat("#ffc83a",.6),"glass":_glass_mat(),"field":mat("#3a8a3a",.9),
		"water_pool":mat("#2a6a9a",.1,.2),"roofjp":mat("#2c3440",.6,.3),"lampp":mat("#3a3a40",.5,.6),"court":mat("#c0563a",.85),"runway":mat("#2a2a2e",.85)}
	for k in facade_mats: mats[k]=facade_mats[k]
	for col in NE: mats["neon"+col]=neon(col,3.2)
	for k in B:
		var shadow:bool=not (k.begins_with("neon") or k=="edge" or k=="mark" or k=="road" or k=="grass" or k=="side" or k=="sand")
		if not mats.has(k) and k.begins_with("neon#"): mats[k]=neon(k.substr(4),3.2)
		if mats.has(k): (B[k] as Batch).build(self,mats[k],shadow,k)
		else: push_warning("no material "+k)
	B.clear()

func _road_mat()->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_texture=_road_tex();m.uv1_scale=Vector3(1,1,1);m.roughness=.78;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
func _side_mat()->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_texture=_tiles_tex();m.roughness=.85;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;return m
func _grass_mat()->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_texture=_noise_tex(Color("#2f6a36"),9000,.25,256,Color("#5a8a3a",.4));m.roughness=.95;return m
func _sand_mat()->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_texture=_noise_tex(Color("#d8c08a"),6000,.2);m.roughness=1.0;return m
func _glass_mat()->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(.35,.5,.65,.55);m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.roughness=.05;m.metallic=.8;return m

func _ground():
	var R:=batch("road")
	R.flat(-E2-40,-E2-40,E2,E2+2,0.0,16.0)

func _road_marks():
	var M:=batch("mark");var Y:=batch("yellow")
	for i in N+1:
		var c:=rc(i)
		# centre lines (yellow) between intersections, dashed lane lines (white)
		for b in N:
			var a:=rc(b)+ROAD/2+2;var e:=rc(b+1)-ROAD/2-2
			Y.flat(c-.12,a,c+.12,e,.02);Y.flat(a,c-.12,e,c+.12,.02)
			var t:=a
			while t<e-3:
				M.flat(c+4.4-.08,t,c+4.4+.08,t+3,.02);M.flat(c-4.4-.08,t,c-4.4+.08,t+3,.02)
				M.flat(t,c+4.4-.08,t+3,c+4.4+.08,.02);M.flat(t,c-4.4-.08,t+3,c-4.4+.08,.02)
				t+=7.0
		# zebra crossings at every intersection side
		for j in N+1:
			var cz:=rc(j)
			for s in [-1,1]:
				var o:float=s*(ROAD/2+1.6)
				for k in range(-8,9,2):
					M.flat(c+k-.45,cz+o-1.4,c+k+.45,cz+o+1.4,.021)
					M.flat(c+o-1.4,cz+k-.45,c+o+1.4,cz+k+.45,.021)

func _block(bx:int,bz:int):
	var d:=district(bx,bz);var cx:=bc(bx);var cz:=bc(bz)
	blocks.append({"bx":bx,"bz":bz,"d":d,"cx":cx,"cz":cz})
	if d=="park": _park(bx,bz,cx,cz);return
	batch("side").flat(cx-HL,cz-HL,cx+HL,cz+HL,.18,3.0)
	var C:=batch("curb")
	C.box(cx-HL,cx+HL,cz-HL,cz-HL+.35,0,.2);C.box(cx-HL,cx+HL,cz+HL-.35,cz+HL,0,.2);C.box(cx-HL,cx-HL+.35,cz-HL,cz+HL,0,.2);C.box(cx+HL-.35,cx+HL,cz-HL,cz+HL,0,.2)
	if d=="tower": return
	if SPECIAL.values().has(d): _special(d,bx,bz,cx,cz);return
	var P:Dictionary=DP[d]
	if d=="shinjuku" and rnd()<.4:
		var hw:=rr(15,23);var h:=rr(110,175);_bbox("office",cx-hw,cx+hw,cz-hw,cz+hw,0,h)
		var top:=h
		if rnd()<.6: top=h+rr(10,25);_bbox("office",cx-hw*.6,cx+hw*.6,cz-hw*.6,cz+hw*.6,h,top)
		_edge(cx-hw,cx+hw,cz-hw,cz+hw,h-.5)
		_board(Vector3(cx,h-5,cz+hw),0,1,minf(8,hw-1));_board(Vector3(cx,h-5,cz-hw),0,-1,minf(8,hw-1))
		_beacon(Vector3(cx,top+1.5,cz))
		return
	var q:=LOT/2
	for pi in 2:
		for pj in 2:
			var sx:=1 if pi else -1;var sz:=1 if pj else -1
			var ox:=cx-LOT/2+pi*q;var oz:=cz-LOT/2+pj*q
			var x0:=ox+(rr(1,5) if sx>0 else rr(0,1.2));var x1:=ox+q-(rr(0,1.2) if sx>0 else rr(1,5))
			var z0:=oz+(rr(1,5) if sz>0 else rr(0,1.2));var z1:=oz+q-(rr(0,1.2) if sz>0 else rr(1,5))
			var h:=rr(P.h[0],P.h[1])
			var is_home:=bx==SN.x and bz==SN.y and pi==1 and pj==0
			var is_deal:=bx==7 and bz==7 and pi==0 and pj==0
			var scr:=d=="shibuya" and (bx==SN.x-1 or bx==SN.x) and (bz==SN.y-1 or bz==SN.y) and pi==(1 if bx==SN.x-1 else 0) and pj==(1 if bz==SN.y-1 else 0)
			if scr: h=maxf(h,36)
			if not lowq and not scr and not is_home and not is_deal and (d=="shibuya" or d=="akiba" or d=="roppongi") and h<46 and rnd()<.62:
				_shop_row(d,P,x0,x1,z0,z1,sx,sz,h);continue
			var st:String="office" if is_deal else ("brick" if is_home else pick(P.st))
			_bbox(st,x0,x1,z0,z1,0,h)
			var top:=h
			if h>45 and rnd()<.5:
				var ix:=(x1-x0)*.2;var iz:=(z1-z0)*.2;top=h+rr(8,20);_bbox(st,x0+ix,x1-ix,z0+iz,z1-iz,h,top)
			elif rnd()<.6:
				var ux:=(x0+x1)/2+rr(-4,4);var uz:=(z0+z1)/2+rr(-4,4);batch("roof").box(ux-2.5,ux+2.5,uz-2,uz+2,h,h+rr(2,4))
			if h>60: _edge(x0,x1,z0,z1,h-.5)
			if top>70: _beacon(Vector3((x0+x1)/2,top+1.2,(z0+z1)/2))
			if is_home:
				places["home"]=Vector2((x0+x1)/2,z0-3);_shop_sign(Vector3((x0+x1)/2,4.2,z0-.12),0,-1,"البيت","#29e7ff")
			elif is_deal:
				places["dealer"]=Vector2(x0-3,(z0+z1)/2);_shop_sign(Vector3(x0-.12,6,(z0+z1)/2),-1,0,"معرض عربيات تاناكا","#ffd23f")
			elif scr:
				_screen(x0,x1,z0,z1,h,sx,sz)
			else:
				_deco(d,x0,x1,z0,z1,h,sx,sz)

func _bbox(st:String,x0:float,x1:float,z0:float,z1:float,y0:float,y1:float):
	var uo:=floorf(rnd()*8)/8.0
	batch(st).box(x0,x1,z0,z1,y0,y1,24.0,56.0,false,uo)
	var R:=batch("roof");R.flat(x0,z0,x1,z1,y1,4.0)
	R.box(x0-.25,x1+.25,z0-.25,z0+.1,y1,y1+.9);R.box(x0-.25,x1+.25,z1-.1,z1+.25,y1,y1+.9);R.box(x0-.25,x0+.1,z0,z1,y1,y1+.9);R.box(x1-.1,x1+.25,z0,z1,y1,y1+.9)
	if y0==0: add_obs(x0,x1,z0,z1,y1+1)

func _edge(x0:float,x1:float,z0:float,z1:float,y:float):
	var E:=batch("edge");var cx:=(x0+x1)/2;var cz:=(z0+z1)/2;var hx:=(x1-x0)/2;var hz:=(z1-z0)/2
	E.panel(Vector3(cx,y,z1+.3),0,1,hx,.12);E.panel(Vector3(cx,y,z0-.3),0,-1,hx,.12);E.panel(Vector3(x1+.3,y,cz),1,0,hz,.12);E.panel(Vector3(x0-.3,y,cz),-1,0,hz,.12)

func _beacon(p:Vector3):
	batch("neon#ff2e88").box(p.x-.4,p.x+.4,p.z-.4,p.z+.4,p.y-.4,p.y+.4)

func _label(p:Vector3,nx:float,nz:float,txt:String,col:String,size:float,vertical:=false):
	if label_count>=max_labels: return
	label_count+=1
	var l:=Label3D.new();l.text=txt;l.font=sign_font;l.font_size=96;l.pixel_size=size/96.0*0.9;l.modulate=Color(col)*2.2;l.modulate.a=1
	l.outline_size=0;l.double_sided=false;l.shaded=false;l.no_depth_test=false
	if vertical: l.text="\n".join(txt.split(""));l.line_spacing=-20
	l.position=p;l.rotation.y=atan2(nx,nz);add_child(l)

func _board(c:Vector3,nx:float,nz:float,hw:float):
	var col:String=pick(NE);var t:String=pick(HT)
	batch("dark").panel(c+Vector3(nx,0,nz)*.12,nx,nz,hw,hw/4)
	batch("neon"+col).panel(c+Vector3(nx,0,nz)*.14+Vector3(0,-hw/4+.12,0),nx,nz,hw,.08)
	batch("neon"+col).panel(c+Vector3(nx,0,nz)*.14+Vector3(0,hw/4-.12,0),nx,nz,hw,.08)
	_label(c+Vector3(nx,0,nz)*.2,nx,nz,t,col,hw/2.2)

func _blade(fx:float,fz:float,nx:float,nz:float,y:float):
	var col:String=pick(NE);var t:String=pick(VT)
	var c:=Vector3(fx+nx*1.35,y,fz+nz*1.35);var rx:=nz;var rz:=-nx
	batch("dark").box(c.x-absf(rx)*.15-absf(nx)*1.2,c.x+absf(rx)*.15+absf(nx)*1.2,c.z-absf(rz)*.15-absf(nz)*1.2,c.z+absf(rz)*.15+absf(nz)*1.2,y-5,y+5)
	batch("neon"+col).box(c.x-absf(rx)*.17-absf(nx)*1.2,c.x+absf(rx)*.17+absf(nx)*1.2,c.z-absf(rz)*.17-absf(nz)*1.2,c.z+absf(rz)*.17+absf(nz)*1.2,y+4.85,y+5)
	_label(c+Vector3(rx,0,rz)*.2,rx,rz,t,col,1.5,true)
	_label(c-Vector3(rx,0,rz)*.2,-rx,-rz,t,col,1.5,true)

func _shop_sign(c:Vector3,nx:float,nz:float,txt:String,col:String):
	batch("dark").panel(c+Vector3(nx,0,nz)*.05,nx,nz,5,1.25)
	batch("neon"+col).panel(c+Vector3(nx,0,nz)*.08+Vector3(0,-1.2,0),nx,nz,5,.06)
	var l:=Label3D.new();l.text=txt;l.font=load("res://fonts/cairo-arabic-900-normal.woff2");l.font_size=96;l.pixel_size=.012;l.modulate=Color(col)*2.0;l.modulate.a=1
	l.shaded=false;l.position=c+Vector3(nx,0,nz)*.12;l.rotation.y=atan2(nx,nz);add_child(l)

func _screen(x0:float,x1:float,z0:float,z1:float,h:float,sx:int,sz:int):
	var wz:=(z1-z0)/2-1;var wx:=(x1-x0)/2-1;var xf:=x1 if sx>0 else x0;var zf:=z1 if sz>0 else z0
	var col:String=pick(NE)
	batch("neon"+col).panel(Vector3(xf+sx*.2,h-wz*.56-3,(z0+z1)/2),sx,0,wz,wz*.56)
	batch("neon#29e7ff").panel(Vector3((x0+x1)/2,h-wx*.56-3,zf+sz*.2),0,sz,wx,wx*.56)
	_label(Vector3(xf+sx*.35,h-wz*.56-3,(z0+z1)/2),sx,0,"TOKYO NEON","#1a0f22",wz*.35)
	_label(Vector3((x0+x1)/2,h-wx*.56-3,zf+sz*.35),0,sz,"渋谷","#1a0f22",wx*.5)

func _deco(d:String,x0:float,x1:float,z0:float,z1:float,h:float,sx:int,sz:int):
	var xf:=x1 if sx>0 else x0;var zf:=z1 if sz>0 else z0;var zc:=z1-1.6 if sz>0 else z0+1.6;var xc:=x1-1.6 if sx>0 else x0+1.6
	var wx:=(x1-x0)/2;var wz:=(z1-z0)/2
	var r:=rnd()
	if r<.2 or r>.84:
		var kind:="konbini" if r<.14 else ("flower" if r<.2 else ("ramen" if r>.9 else "cafe"))
		var hw:=minf(5.5,wx-1);var cx:=(x0+x1)/2
		var col:String={"konbini":"#29e7ff","flower":"#ff6ad5","ramen":"#ff2e2e","cafe":"#ffd23f"}[kind]
		_shop_sign(Vector3(cx,2.9,zf+sz*.12),0,sz,SHOPN[kind],col)
		food.append({"x":cx,"z":zf+sz*3,"kind":kind})
		if kind=="ramen":
			for s in [-1,1]: batch("neon#ff2e2e").box(cx+s*(hw+.6)-.25,cx+s*(hw+.6)+.25,zf+sz*.55-.25,zf+sz*.55+.25,1.9,2.6)
	if rnd()>float(DP[d].sg): return
	var yb:=rr(7,maxf(7.5,minf(h-5,32)))
	if d=="akiba":
		_blade(xf,zc,sx,0,yb);_blade(xc,zf,0,sz,rr(7,maxf(7.5,minf(h-5,32))))
		if rnd()<.7: _board(Vector3(xf,rr(6,h-3),(z0+z1)/2),sx,0,minf(7,wz-1))
	elif d=="shibuya":
		if rnd()<.7: _blade(xf,zc,sx,0,yb)
		if rnd()<.5: _board(Vector3((x0+x1)/2,rr(6,h-3),zf),0,sz,minf(7,wx-1))
		else: _board(Vector3(xf,rr(6,h-3),(z0+z1)/2),sx,0,minf(7,wz-1))
	elif d=="ginza" or d=="shinjuku":
		var hw:=minf(8,wx-1);_board(Vector3((x0+x1)/2,h-hw/4-2,zf),0,sz,hw)
	else:
		if rnd()<.5: _blade(xc,zf,0,sz,yb)
		else: _board(Vector3(xf,rr(6,h-3),(z0+z1)/2),sx,0,minf(7,wz-1))

var props:=[]   # [model, pos, rot_y, width]
func _shop_row(d:String,P:Dictionary,x0:float,x1:float,z0:float,z1:float,sx:int,sz:int,h:float):
	var xf:=x1 if sx>0 else x0;var zf:=z1 if sz>0 else z0;var xin:=x0 if sx>0 else x1;var zin:=z0 if sz>0 else z1
	var res:=d=="roppongi" and rnd()<.6
	var ids:=["res01","res03","res01","oldstore"] if res else ["shop1","shop2","shop3","oldstore","jstore","shop1","shop3"]
	var wmin:=9.5 if res else 6.5;var wmax:=12.0 if res else 9.0
	_row(ids,xf,zin,0,sz,absf(zf-zin)-10.5,sx,0,wmin,wmax)
	_row(ids,xin,zf,sx,0,absf(xf-xin),0,sz,wmin,wmax)
	var ix0:=x0 if sx>0 else x0+11;var ix1:=x1-11 if sx>0 else x1;var iz0:=z0 if sz>0 else z0+11;var iz1:=z1-11 if sz>0 else z1
	if ix1-ix0>6 and iz1-iz0>6:
		var hh:=rr(8,16) if res else rr(16,maxf(18,h));_bbox(pick(P.st),ix0,ix1,iz0,iz1,0,hh)
	# the strip of small shops is solid too
	add_obs(minf(x0,x1),maxf(x0,x1),minf(z0,z1),maxf(z0,z1),8)

func _row(ids:Array,ex:float,ez:float,dx:float,dz:float,length:float,ox:float,oz:float,wmin:float,wmax:float):
	var t:=.8
	while t<length-3:
		var w:=rr(wmin,wmax)
		if t+w>length: break
		props.append([pick(ids),Vector3(ex+dx*(t+w/2)-ox*w*.45,0.18,ez+dz*(t+w/2)-oz*w*.45),atan2(ox,oz),w])
		if rnd()<.22 and t+w+1.4<length:
			props.append(["vend",Vector3(ex+dx*(t+w+.7)+ox*.25,.18,ez+dz*(t+w+.7)+oz*.25),atan2(ox,oz),1.0]);t+=1.4
		t+=w+rr(.1,.8)

# ---------------- special places ----------------
func _park(bx:int,bz:int,cx:float,cz:float):
	batch("grass").flat(cx-HL,cz-HL,cx+HL,cz+HL,.14,6.0)
	# paths
	batch("side").flat(cx-1.8,cz-HL,cx+1.8,cz+HL,.16,3.0);batch("side").flat(cx-HL,cz-1.8,cx+HL,cz+1.8,.16,3.0)
	for i in 9:
		var x:=cx+rr(-HL+4,HL-4);var z:=cz+rr(-HL+4,HL-4)
		if absf(x-cx)<5 or absf(z-cz)<5: continue
		trees.append(["cherry" if rnd()<.6 else "oak",Vector3(x,.14,z),rr(0,TAU),rr(.85,1.25)])
		add_obs(x-.6,x+.6,z-.6,z+.6,6)
	if bx==4 and bz==4:
		places["torii"]=Vector2(cx,cz+12);places["park"]=Vector2(cx,cz)
		_torii(Vector3(cx+HL-6,0,cz+HL-6),1.4,PI/4)
	if bx==5 and bz==5:
		# pond
		batch("water_pool").flat(cx-14,cz-10,cx+8,cz+10,.16,4.0);add_obs(cx-14,cx+8,cz-10,cz+10,0)

func _torii(p:Vector3,s:float,ry:float):
	var g:=Node3D.new();g.position=p;g.rotation.y=ry;add_child(g)
	var red:=mat("#c8241c",.55,0,.15)
	for x in [-2.2,2.2]:
		var c:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=.28*s;cm.bottom_radius=.32*s;cm.height=6*s;c.mesh=cm;c.material_override=red;c.position=Vector3(x*s,3*s,0);g.add_child(c)
	for y in [[5.2,6.6,.35],[6.15,7.4,.45]]:
		var b:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(y[1]*s,y[2]*s,.5*s);b.mesh=bm;b.material_override=red if y[0]<6 else mat("#1c1a22",.7);b.position=Vector3(0,y[0]*s,0);g.add_child(b)

func _special(d:String,bx:int,bz:int,cx:float,cz:float):
	var I:=HL-4
	match d:
		"shrine":
			places["shrine"]=Vector2(cx,cz+16)
			batch("sand").flat(cx-I,cz-I,cx+I,cz+I,.2,4.0)
			_torii(Vector3(cx,0,cz+I-2),1.6,0)
			batch("wood").box(cx-12,cx+12,cz-14,cz-2,.2,6);batch("red").box(cx-12.5,cx+12.5,cz-2.4,cz-1.8,.2,6)
			var roof:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=4;cm.bottom_radius=19;cm.height=6;cm.radial_segments=4;roof.mesh=cm;roof.material_override=mat("#2c3440",.6,.3)
			roof.position=Vector3(cx,9,cz-8);roof.rotation.y=PI/4;roof.scale=Vector3(1,1,.62);add_child(roof)
			add_obs(cx-12.5,cx+12.5,cz-14,cz-1.8,9)
			for s in [-1,1]: batch("neon#ff7a2e").box(cx+s*8-.4,cx+s*8+.4,cz+2-.4,cz+2+.4,1.8,2.8)
			for i in 6: trees.append(["cherry",Vector3(cx+rr(-I+3,I-3),.2,cz+rr(4,I-6)),rr(0,TAU),1.1])
		"stadium":
			places["stadium"]=Vector2(cx,cz+I+2)
			batch("field").flat(cx-22,cz-14,cx+22,cz+14,.22,4.0)
			for s in [-1,1]:
				batch("white").box(cx-I,cx+I,cz+s*I-(3 if s>0 else -3)*0-2,cz+s*I+2,0,14)
			batch("white").box(cx-I,cx-I+4,cz-I,cz+I,0,14);batch("white").box(cx+I-4,cx+I,cz-I,cz+I,0,14)
			add_obs(cx-I,cx+I,cz-I-2,cz-I+2,14);add_obs(cx-I,cx+I,cz+I-2,cz+I+2,14);add_obs(cx-I,cx-I+4,cz-I,cz+I,14);add_obs(cx+I-4,cx+I,cz-I,cz+I,14)
			for p in [[-1,-1],[1,-1],[-1,1],[1,1]]:
				var x:float=cx+p[0]*(I-2);var z:float=cz+p[1]*(I-2)
				batch("metal").box(x-.5,x+.5,z-.5,z+.5,0,30);batch("neon#ffffff").box(x-2.5,x+2.5,z-.6,z+.6,29,32)
			batch("neon#7cff6b").box(cx-14,cx+14,cz+I+2.05,cz+I+2.2,15,17)
		"museum":
			places["museum"]=Vector2(cx,cz+I-4)
			batch("white").box(cx-24,cx+24,cz-24,cz+8,0,16);add_obs(cx-24,cx+24,cz-24,cz+8,16)
			for i in range(-20,21,5): batch("white").box(cx+i-.6,cx+i+.6,cz+9,cz+10.2,0,14)
			batch("white").box(cx-24,cx+24,cz+8,cz+11,14,16)
			batch("roof").flat(cx-24,cz-24,cx+24,cz+11,16.01,4.0)
		"skytree":
			places["skytree"]=Vector2(cx,cz+16)
			var t:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=2;cm.bottom_radius=10;cm.height=260;cm.radial_segments=12;t.mesh=cm;t.material_override=mat("#d8e4f0",.35,.5);t.position=Vector3(cx,130,cz);add_child(t)
			for y in [140,190]:
				var r:=MeshInstance3D.new();var rm:=CylinderMesh.new();rm.top_radius=7;rm.bottom_radius=7;rm.height=8;r.mesh=rm;r.material_override=mat("#30384a",.2,.7);r.position=Vector3(cx,y,cz);add_child(r)
				var ring:=MeshInstance3D.new();var tm:=TorusMesh.new();tm.inner_radius=7;tm.outer_radius=7.4;ring.mesh=tm;ring.material_override=neon("#8ad8ff",3.0);ring.position=Vector3(cx,y+4.2,cz);add_child(ring)
			var top:=MeshInstance3D.new();var tp:=CylinderMesh.new();tp.top_radius=.3;tp.bottom_radius=1.2;tp.height=40;top.mesh=tp;top.material_override=mat("#e8e8f0",.4,.5);top.position=Vector3(cx,280,cz);add_child(top)
			_beacon(Vector3(cx,301,cz));add_obs(cx-10,cx+10,cz-10,cz+10,300)
		"build":
			places["build"]=Vector2(cx,cz)
			batch("sand").flat(cx-I,cz-I,cx+I,cz+I,.2,4.0)
			for i in 4:
				batch("metal").box(cx-14,cx+14,cz-14,cz+14,i*7.0+6.6,i*7.0+7)
			for p in [[-14,-14],[14,-14],[-14,14],[14,14],[0,-14],[0,14],[-14,0],[14,0]]:
				batch("metal").box(cx+p[0]-.4,cx+p[0]+.4,cz+p[1]-.4,cz+p[1]+.4,0,28)
			add_obs(cx-14.5,cx+14.5,cz-14.5,cz+14.5,28)
			batch("yellow").box(cx+18-.8,cx+18+.8,cz-18-.8,cz-18+.8,0,60);batch("yellow").box(cx-20,cx+40,cz-18.5,cz-17.5,58,60)
			add_obs(cx+17,cx+19,cz-19,cz-17,60)
		"gas":
			places["gas"]=Vector2(cx,cz+8)
			batch("white").box(cx-16,cx+16,cz-10,cz+10,7,8.2);batch("neon#ff2e88").box(cx-16.1,cx+16.1,cz-10.1,cz+10.1,7.2,7.8)
			for p in [[-12,-6],[12,-6],[-12,6],[12,6]]: batch("white").box(cx+p[0]-.4,cx+p[0]+.4,cz+p[1]-.4,cz+p[1]+.4,0,7)
			for x in [-6,0,6]:
				batch("dark").box(cx+x-.6,cx+x+.6,cz-.6,cz+.6,0,1.8);add_obs(cx+x-.6,cx+x+.6,cz-.6,cz+.6,2)
			batch("white").box(cx-10,cx+10,cz-HL+4,cz-HL+14,0,5);add_obs(cx-10,cx+10,cz-HL+4,cz-HL+14,5)
			_shop_sign(Vector3(cx,4,cz-HL+14.1),0,1,"بنزينة نيون","#ff2e88")
		"parking":
			places["parking"]=Vector2(cx,cz)
			for y in [0.0,5.0,10.0]:
				batch("roof").box(cx-24,cx+24,cz-24,cz+24,y+4.4,y+5)
			for p in [[-24,-24],[24,-24],[-24,24],[24,24],[0,-24],[0,24],[-24,0],[24,0]]:
				batch("roof").box(cx+p[0]-.5,cx+p[0]+.5,cz+p[1]-.5,cz+p[1]+.5,0,15)
			batch("neon#9fa8ff").box(cx-24.1,cx+24.1,cz-24.1,cz+24.1,14.8,15.2)
			add_obs(cx-24.5,cx-23.5,cz-24,cz+24,15);add_obs(cx+23.5,cx+24.5,cz-24,cz+24,15);add_obs(cx-24,cx+24,cz-24.5,cz-23.5,15)
		"court":
			places["court"]=Vector2(cx,cz)
			batch("court").flat(cx-20,cz-14,cx+4,cz+14,.21,4.0);batch("field").flat(cx+8,cz-14,cx+I,cz+14,.21,4.0)
			batch("white").box(cx-20,cx+4,cz-.05,cz+.05,.2,1.2)
			for i in 5: trees.append(["oak",Vector3(cx+rr(8,I-2),.2,cz+rr(-I+2,I-2)),rr(0,TAU),1.0])

func _landmark_tower():
	var cx:=bc(TOWER.x);var cz:=bc(TOWER.y)
	places["tower"]=Vector2(cx-33.5,cz)
	var red:=mat("#e0451c",.5,.2,.35);var wht:=mat("#f2f0ea",.5,.2,.2)
	var root:=Node3D.new();root.name="Tower";add_child(root)
	# four legs that lean in, cross bars every 12 m, two decks, antenna
	var levels:=[[0.0,22.0],[40.0,14.0],[80.0,9.0],[120.0,6.0],[150.0,4.0],[200.0,2.2],[230.0,1.0]]
	for li in levels.size()-1:
		var a:Array=levels[li];var b:Array=levels[li+1]
		for c in [[1,1],[1,-1],[-1,1],[-1,-1]]:
			var p0:=Vector3(cx+c[0]*a[1],a[0],cz+c[1]*a[1]);var p1:=Vector3(cx+c[0]*b[1],b[0],cz+c[1]*b[1])
			_beam(root,p0,p1,.9 if li<3 else .6,red if li%2==0 else wht)
		for y in range(int(a[0])+10,int(b[0]),12):
			var t:float=(y-a[0])/(b[0]-a[0]);var w:float=lerpf(a[1],b[1],t)
			for s in [[1,0],[-1,0],[0,1],[0,-1]]:
				var o:=Vector3(s[0]*w,0,s[1]*w);var r:=Vector3(s[1]*w,0,-s[0]*w)
				_beam(root,Vector3(cx,y,cz)+o+r,Vector3(cx,y,cz)+o-r,.35,wht if (y/12)%2 else red)
	for dk in [[80.0,12.0,5.0],[150.0,6.0,4.0]]:
		var m:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(dk[1]*2+2,dk[2],dk[1]*2+2);m.mesh=bm;m.material_override=mat("#3a4458",.2,.6);m.position=Vector3(cx,dk[0]+dk[2]/2,cz);root.add_child(m)
		var gl:=MeshInstance3D.new();var gm:=BoxMesh.new();gm.size=Vector3(dk[1]*2+2.2,.6,dk[1]*2+2.2);gl.mesh=gm;gl.material_override=neon("#ffd23f",2.5);gl.position=Vector3(cx,dk[0]+dk[2]*.5,cz);root.add_child(gl)
	_beacon(Vector3(cx,236,cz))
	for c in [[1,1],[1,-1],[-1,1],[-1,-1]]:
		add_obs(cx+c[0]*22-2.5,cx+c[0]*22+2.5,cz+c[1]*22-2.5,cz+c[1]*22+2.5,40)
	# floodlights at the base
	batch("side").flat(cx-HL,cz-HL,cx+HL,cz+HL,.18,3.0)

func _beam(parent:Node3D,a:Vector3,b:Vector3,th:float,m:Material):
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();var L:=a.distance_to(b);bm.size=Vector3(th,L,th);mi.mesh=bm;mi.material_override=m
	parent.add_child(mi);mi.position=(a+b)/2
	var up:=(b-a).normalized();var side:=up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD))<.9 else Vector3.RIGHT).normalized()
	mi.basis=Basis(side,up,side.cross(up)).orthonormalized()

func _beach():
	places["beach"]=Vector2(E2+14,-HALF+110)
	places["ferris"]=Vector2(E2+30,-HALF+70)
	batch("sand").flat(E2,BEACH.z0-10,E2+48,BEACH.z1+10,.05,6.0)
	batch("wood").box(E2+40,PIER.x1,PIER.z-2.6,PIER.z+2.6,.3,.7)
	# ferris wheel
	var f:Vector2=places.ferris;var wheel:=Node3D.new();wheel.name="Ferris";wheel.position=Vector3(f.x,34,f.y);add_child(wheel)
	var rim:=MeshInstance3D.new();var tm:=TorusMesh.new();tm.inner_radius=29;tm.outer_radius=30;tm.rings=64;rim.mesh=tm;rim.material_override=neon("#ff2e88",2.6);rim.rotation.z=PI/2;wheel.add_child(rim)
	var rim2:=rim.duplicate();rim2.material_override=neon("#29e7ff",2.6);(rim2 as MeshInstance3D).scale=Vector3(.6,.6,.6);wheel.add_child(rim2)
	for i in 16:
		var a:=TAU*i/16.0;var sp:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=Vector3(.3,.3,59);sp.mesh=bm;sp.material_override=mat("#e8e8f0",.4,.6);sp.rotation.x=a;wheel.add_child(sp)
		var cab:=MeshInstance3D.new();var cb:=BoxMesh.new();cb.size=Vector3(2.2,2.4,2.2);cab.mesh=cb;cab.material_override=neon(NE[i%NE.size()],1.6)
		cab.position=Vector3(0,sin(a)*29.5,cos(a)*29.5);wheel.add_child(cab)
	for s in [-1,1]:
		_beam(self,Vector3(f.x-3,0,f.y+s*14),Vector3(f.x-3,34,f.y),1.2,mat("#e8e8f0",.4,.6))
		_beam(self,Vector3(f.x+3,0,f.y+s*14),Vector3(f.x+3,34,f.y),1.2,mat("#e8e8f0",.4,.6))
	ferris=wheel
	for i in 8: trees.append(["palm",Vector3(E2+rr(4,40),.05,rr(BEACH.z0+20,BEACH.z1-20)),rr(0,TAU),1.0])
var ferris:Node3D

func _airport():
	places["airport"]=Vector2(120,E2+40)
	batch("runway").flat(AF.x0,AF.z0,AF.x1,AF.z1,.03,16.0)
	var M:=batch("mark")
	var x:=AF.x0+20
	while x<AF.x1-20:
		M.flat(x,AF.rz-.4,x+14,AF.rz+.4,.05);x+=30
	for s in [-1,1]:
		var z:float=AF.rz+s*22
		var xx:=AF.x0+10
		while xx<AF.x1-10:
			batch("neon#29e7ff").box(xx-.3,xx+.3,z-.3,z+.3,.05,.4);xx+=20
	# terminal
	batch("glass").box(200,280,E2+18,E2+58,0,14);batch("roof").flat(200,E2+18,280,E2+58,14.01,4.0);add_obs(200,280,E2+18,E2+58,14)
	_shop_sign(Vector3(240,10,E2+17.8),0,-1,"مطار نيون","#b56bff")
	batch("white").box(-31,-21,E2+19,E2+29,0,30);batch("glass").box(-33,-19,E2+17,E2+31,30,36);add_obs(-31,-21,E2+19,E2+29,36)

func _rail():
	# elevated railway along x = rc(3)
	var R:=batch("roof");var z:=-E2
	R.box(RAILX-4.5,RAILX+4.5,-E2,E2,11.2,12.0)
	while z<E2:
		batch("metal").box(RAILX-.8,RAILX+.8,z-.8,z+.8,0,11.2);add_obs(RAILX-.9,RAILX+.9,z-.9,z+.9,11);z+=22.0
	batch("neon#29e7ff").box(RAILX-4.6,RAILX-4.4,-E2,E2,11.6,11.8);batch("neon#29e7ff").box(RAILX+4.4,RAILX+4.6,-E2,E2,11.6,11.8)

var sea:MeshInstance3D
func _sea_and_mountain():
	sea=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(9000,9000);sea.mesh=pm
	var sm:=StandardMaterial3D.new();sm.albedo_color=Color("#0c1e34");sm.roughness=.08;sm.metallic=.3;sea.material_override=sm;sea.position=Vector3(0,-.6,0);sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(sea)
	var fuji:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=60;cm.bottom_radius=900;cm.height=700;cm.radial_segments=32;fuji.mesh=cm
	var fm:=StandardMaterial3D.new();fm.albedo_color=Color("#3a3a5a");fm.roughness=1.0;fuji.material_override=fm;fuji.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;fuji.position=Vector3(-1500,330,-2600);add_child(fuji)
	var cap:=MeshInstance3D.new();var cc:=CylinderMesh.new();cc.top_radius=60;cc.bottom_radius=250;cc.height=200;cc.radial_segments=32;cap.mesh=cc
	var capm:=StandardMaterial3D.new();capm.albedo_color=Color("#e8ecf4");capm.roughness=.9;cap.material_override=capm;cap.position=Vector3(-1500,582,-2600);add_child(cap)

func _lamps():
	for i in N+1:
		for b in N:
			var a:=rc(b)+ROAD/2+6;var e:=rc(b+1)-ROAD/2-6
			var t:=a
			while t<e:
				lamps.append(Vector3(rc(i)+ROAD/2+.6,7.2,t));lamps.append(Vector3(t,7.2,rc(i)-ROAD/2-.6))
				t+=26.0
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;var pole:=CylinderMesh.new();pole.top_radius=.09;pole.bottom_radius=.13;pole.height=7.4;pole.radial_segments=8;pole.rings=0;mm.mesh=pole
	mm.instance_count=lamps.size()
	var mh:=MultiMesh.new();mh.transform_format=MultiMesh.TRANSFORM_3D;var head:=BoxMesh.new();head.size=Vector3(.5,.18,1.3);mh.mesh=head;mh.instance_count=lamps.size()
	for i in lamps.size():
		var p:Vector3=lamps[i]
		mm.set_instance_transform(i,Transform3D(Basis(),Vector3(p.x,3.7,p.z)))
		mh.set_instance_transform(i,Transform3D(Basis(),p+Vector3(0,.1,0)))
	var a1:=MultiMeshInstance3D.new();a1.multimesh=mm;a1.material_override=mat("#3a3a40",.5,.6);add_child(a1)
	var a2:=MultiMeshInstance3D.new();a2.multimesh=mh;a2.material_override=neon("#ffd9a0",3.5);a2.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(a2)
	lamp_heads=a2.material_override

var lamp_heads:Material

# spawns glb props (shop fronts, trees, vending machines). Call after build_all.
func spawn_props():
	var cache:={}
	var YAW:={"shop1":-PI/2,"shop2":-PI/2,"shop3":-PI/2,"res01":-PI/2,"res03":-PI/2}
	var lim:=props.size() if not lowq else mini(props.size(),60)
	for i in lim:
		var p:Array=props[i];var id:String=p[0]
		if not cache.has(id): cache[id]=load("res://models/%s.glb"%id)
		var n:Node3D=cache[id].instantiate();add_child(n)
		var aabb:=Chars._aabb(n);var w:float=p[3]
		var s:=w/maxf(.1,maxf(aabb.size.x,aabb.size.z)) if id!="vend" else 1.9/maxf(.1,aabb.size.y)
		n.scale=Vector3.ONE*s;n.rotation.y=p[2]+YAW.get(id,0.0)
		n.position=p[1]-Vector3(0,aabb.position.y*s,0)
		vrange_prop(n,id)
	for t in trees:
		var id:String=t[0]
		if not cache.has(id): cache[id]=load("res://models/%s.glb"%id)
		var n:Node3D=cache[id].instantiate();add_child(n)
		var aabb:=Chars._aabb(n);var target:float={"cherry":7.5,"oak":8.0,"palm":9.0}[id]*t[3]
		var s:=target/maxf(.1,aabb.size.y);n.scale=Vector3.ONE*s;n.rotation.y=t[2]
		n.position=t[1]-Vector3(aabb.get_center().x*s,aabb.position.y*s,aabb.get_center().z*s)
		Chars.vrange(n,320.0,true)

# signs: cull far away (big landmark signs keep a longer range)
func vrange_labels():
	for l in find_children("*","Label3D",true,false):
		var lb:=l as Label3D
		var big:=lb.pixel_size*lb.font_size>.9
		lb.visibility_range_end=(520.0 if big else 230.0)*Chars.VR_K;lb.visibility_range_end_margin=10.0

func vrange_prop(n:Node3D,id:String):
	Chars.vrange(n,110.0 if id=="vend" else 340.0,true)

# a random point on a sidewalk of a district
func spot(d:String)->Vector2:
	var cand:=[]
	for b in blocks:
		if b.d==d: cand.append(b)
	if cand.is_empty(): cand=blocks
	var b:Dictionary=cand[randi()%cand.size()]
	var side:=randi()%4;var t:=randf_range(-HL+6,HL-6)
	var o:=HL-1.6
	match side:
		0: return Vector2(b.cx+t,b.cz-o)
		1: return Vector2(b.cx+t,b.cz+o)
		2: return Vector2(b.cx-o,b.cz+t)
		_: return Vector2(b.cx+o,b.cz+t)

func set_night(k:float):
	# k: 0 day .. 1 night. Windows and neon brighten at night.
	for m in window_mats: (m as StandardMaterial3D).emission_energy_multiplier=lerpf(.3,1.25,k)
