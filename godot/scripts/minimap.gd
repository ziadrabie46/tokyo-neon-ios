class_name MapDraw
# Radar and full map drawn like the web version (drawBase / ICON / drawMap in Game/index.html):
# water, roads, pavements, district tints, rail, beach, round POI icons, markers clamped to the edge, player arrow.

const TINT:={"museum":"#5a5240","skytree":"#2a3a52","shrine":"#6a2a22","stadium":"#2f7a34","build":"#6a5434","gas":"#4a2a44","parking":"#3a3a4a","court":"#3a6a3a",
	"shinjuku":"#2a3352","akiba":"#3a2a4a","shibuya":"#4a2a3c","ginza":"#4a4430","roppongi":"#2e3a30","park":"#2f6b3a","tower":"#5a2a1a"}
const ICOL:={"bank":"#c9a227","guns":"#b8322a","home":"#3a9a4a","konbini":"#2a7ad0","ramen":"#d0482a","flower":"#d04a8a","cafe":"#7a4a2a","museum":"#8a7a5a",
	"shrine":"#c0302a","stadium":"#3a8a3a","gas":"#b02a3a","parking":"#2a5ab0","court":"#d07a2a","ferris":"#c0388a","airport":"#7a4ac0","dealer":"#2a8aa0",
	"tower":"#d05a2a","skytree":"#3a7ab0","park":"#3a8a4a","story":"#e0a800","job":"#2a8ad0","pin":"#d0306a","hospital":"#d8d8d8",
	"taxi":"#e0b000","prop":"#2e9a7a","prop_own":"#3a9a4a","garage":"#5a4ad0","cat":"#d8a800","deliv":"#d0482a"}
const LEGEND:=[["home","البيت"],["story","القصة"],["job","المهمة"],["guns","محل السلاح"],["dealer","معرض العربيات"],["hospital","المستشفى"],
	["konbini","كونبيني"],["ramen","رامن"],["cafe","كافيه"],["flower","ورد"],["airport","المطار"],["garage","ورشة نيون"],["prop","عقار للبيع"],["prop_own","عقارك"],["taxi","زبون / طلب"],["pin","علامتك"]]

# draw the world part; T maps world (x,z) -> canvas point; k = pixels per metre
static func base(c:CanvasItem,T:Callable,k:float,W:float,H:float,city:City):
	c.draw_rect(Rect2(0,0,W,H),Color("#0d1f3a"))
	var R:=func(x0:float,z0:float,x1:float,z1:float,col:Color):
		var a:Vector2=T.call(x0,z0);var b:Vector2=T.call(x1,z1)
		if b.x<0 or b.y<0 or a.x>W or a.y>H: return
		c.draw_rect(Rect2(a,b-a),col)
	var E2:=City.E2;var HL:=City.HL;var SD:=City.SIDE
	R.call(-E2,-E2,E2,E2,Color("#5b5a68"))
	R.call(City.AF.x0,City.AF.z0,City.AF.x1,City.AF.z1,Color("#4a4956"))
	R.call(-320,City.AF.rz-15,320,City.AF.rz+15,Color("#2e2e36"))
	for b in city.blocks: R.call(b.cx-HL,b.cz-HL,b.cx+HL,b.cz+HL,Color("#6e6d7a"))
	for b in city.blocks: R.call(b.cx-HL+SD,b.cz-HL+SD,b.cx+HL-SD,b.cz+HL-SD,Color(TINT.get(b.d,"#333333")))
	if k>1.1:
		# dashed lane lines on the avenues
		for i in City.N+1:
			var v:=-City.HALF+i*City.PITCH
			_dash(c,T.call(v,-E2),T.call(v,E2),k);_dash(c,T.call(-E2,v),T.call(E2,v),k)
	R.call(City.BEACH.x0,City.BEACH.z0,City.BEACH.x1,City.BEACH.z1,Color("#c9b386"))
	R.call(City.BEACH.x1,City.BEACH.z0,City.BEACH.x1+40,City.BEACH.z1,Color("#7a6a52"))
	R.call(City.BEACH.x0+20,City.PIER.z-2.6,City.PIER.x1,City.PIER.z+2.6,Color("#8a6a48"))
	R.call(City.RAILX-3,-E2,City.RAILX+3,E2,Color("#8a8a96"))
	var pc:Vector2=T.call(-City.HALF+5.5*City.PITCH,-City.HALF+5.5*City.PITCH);c.draw_circle(pc,14*k,Color("#24508a"))

static func _dash(c:CanvasItem,a:Vector2,b:Vector2,k:float):
	var d:=b-a;var L:=d.length();if L<1: return
	var u:=d/L;var on:=5.0*minf(2.0,k/1.5);var off:=7.0*minf(2.0,k/1.5);var t:=0.0
	while t<L:
		c.draw_line(a+u*t,a+u*minf(L,t+on),Color(.94,.9,.67,.5),1.2);t+=on+off

# round icon with a white symbol, s = radius in pixels
static func icon(c:CanvasItem,p:Vector2,t:String,s:float,col=null):
	var bg:Color=col if col is Color else Color(ICOL.get(t,"#2a8ad0"))
	c.draw_circle(p,s,bg);c.draw_arc(p,s,0,TAU,24,Color(0,0,0,.75),2.0,true)
	c.draw_set_transform(p,0,Vector2(s/10.0,s/10.0))
	var w:=Color.WHITE;var lw:=1.8
	match t:
		"guns": c.draw_rect(Rect2(-6.5,-4.5,12,3.4),w);c.draw_rect(Rect2(-6.5,-1.5,4.2,6.5),w);c.draw_rect(Rect2(3.5,-6,2,1.6),w)
		"home": c.draw_polyline(PackedVector2Array([Vector2(-6,0),Vector2(0,-6),Vector2(6,0)]),w,lw);c.draw_rect(Rect2(-4,0,8,6),w)
		"konbini": c.draw_rect(Rect2(-5,-2,10,8),w);c.draw_arc(Vector2(0,-2),3,PI,TAU,12,w,lw)
		"ramen": c.draw_colored_polygon(_arc_poly(Vector2.ZERO,6,0,PI),w);c.draw_line(Vector2(-2,-7),Vector2(1,-1),w,lw);c.draw_line(Vector2(2,-7),Vector2(4,-1),w,lw)
		"flower":
			for i in 5:
				var a:=i/5.0*TAU;c.draw_circle(Vector2(cos(a)*3.4,sin(a)*3.4-1),2.4,w)
			c.draw_circle(Vector2(0,-1),1.8,Color("#f0c419"))
		"cafe": c.draw_rect(Rect2(-5,-2,8,7),w);c.draw_arc(Vector2(4,1.5),2.5,-1.5,1.5,10,w,lw);c.draw_line(Vector2(-3,-4),Vector2(-3,-7),w,lw);c.draw_line(Vector2(0,-4),Vector2(0,-7),w,lw)
		"museum","bank":
			c.draw_colored_polygon(PackedVector2Array([Vector2(-7,-2),Vector2(0,-7),Vector2(7,-2)]),w)
			for i in [-5.0,-1.5,2.0]: c.draw_rect(Rect2(i,-1,2.4,6),w)
			c.draw_rect(Rect2(-7,5,14,2),w)
		"shrine": c.draw_rect(Rect2(-7,-6,14,2),w);c.draw_rect(Rect2(-6,-3,12,1.6),w);c.draw_rect(Rect2(-4.5,-6,2,13),w);c.draw_rect(Rect2(2.5,-6,2,13),w)
		"stadium": c.draw_arc(Vector2.ZERO,6,0,TAU,20,w,lw);c.draw_colored_polygon(_ngon(Vector2.ZERO,2.6,5,-PI/2),w)
		"gas": c.draw_rect(Rect2(-5,-6,7,12),w);c.draw_rect(Rect2(-4,-4.5,5,3.5),bg);c.draw_polyline(PackedVector2Array([Vector2(2,-4),Vector2(5,-1),Vector2(5,4)]),w,lw)
		"parking": c.draw_line(Vector2(-2,-5),Vector2(-2,6),w,2.6);c.draw_arc(Vector2(.5,-2),3,-PI/2,PI/2,12,w,2.4);c.draw_line(Vector2(-2,-5),Vector2(.5,-5),w,2.4);c.draw_line(Vector2(-2,1),Vector2(.5,1),w,2.4)
		"court": c.draw_arc(Vector2.ZERO,6,0,TAU,20,w,lw);c.draw_line(Vector2(-6,0),Vector2(6,0),w,lw);c.draw_line(Vector2(0,-6),Vector2(0,6),w,lw)
		"ferris":
			c.draw_arc(Vector2(0,-1),5.5,0,TAU,20,w,lw)
			for i in 4:
				var a:=i/4.0*PI;c.draw_line(Vector2(cos(a)*5.5,sin(a)*5.5-1),Vector2(-cos(a)*5.5,-sin(a)*5.5-1),w,1.2)
			c.draw_polyline(PackedVector2Array([Vector2(-4,7),Vector2(0,-1),Vector2(4,7)]),w,lw)
		"airport": c.draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(1.5,-2),Vector2(7,1),Vector2(7,2.5),Vector2(1.5,1),Vector2(1,5),Vector2(3,7),Vector2(-3,7),Vector2(-1,5),Vector2(-1.5,1),Vector2(-7,2.5),Vector2(-7,1),Vector2(-1.5,-2)]),w)
		"dealer": c.draw_colored_polygon(PackedVector2Array([Vector2(-7,3),Vector2(-7,0),Vector2(-4,-1),Vector2(-2,-4),Vector2(3,-4),Vector2(5,-1),Vector2(7,0),Vector2(7,3)]),w);c.draw_circle(Vector2(-3.5,3.5),1.6,bg);c.draw_circle(Vector2(3.5,3.5),1.6,bg)
		"tower": c.draw_polyline(PackedVector2Array([Vector2(-5,7),Vector2(0,-7),Vector2(5,7)]),w,lw);c.draw_line(Vector2(-3,2),Vector2(3,2),w,lw)
		"skytree": c.draw_polyline(PackedVector2Array([Vector2(-4,7),Vector2(0,-7),Vector2(4,7)]),w,lw);c.draw_rect(Rect2(-2.5,-2,5,2),w)
		"park": c.draw_circle(Vector2(0,-2),4.5,w);c.draw_rect(Rect2(-1,1,2,6),w)
		"story": c.draw_colored_polygon(UI.star_pts(Vector2(0,.5),7.5),w)
		"hospital": c.draw_rect(Rect2(-1.8,-6,3.6,12),Color("#d0302a"));c.draw_rect(Rect2(-6,-1.8,12,3.6),Color("#d0302a"))
		"pin","job": c.draw_circle(Vector2(0,-.5),3,w)
		"taxi": c.draw_rect(Rect2(-6,-1,12,5),w);c.draw_rect(Rect2(-3.5,-4,7,3),w);c.draw_rect(Rect2(-1.5,-6.5,3,2),w);c.draw_circle(Vector2(-3.5,4.5),1.5,Color(.2,.2,.2));c.draw_circle(Vector2(3.5,4.5),1.5,Color(.2,.2,.2))
		"deliv": c.draw_rect(Rect2(-5,-5,10,10),w,false,lw);c.draw_line(Vector2(-5,-1),Vector2(5,-1),w,lw);c.draw_line(Vector2(0,-5),Vector2(0,-1),w,lw)
		"prop","prop_own": c.draw_colored_polygon(PackedVector2Array([Vector2(-6,0),Vector2(0,-6),Vector2(6,0)]),w);c.draw_rect(Rect2(-4.5,0,9,6),w);c.draw_rect(Rect2(-1.2,2,2.4,4),bg)
		"garage": c.draw_line(Vector2(-5,5),Vector2(2,-2),w,2.6);c.draw_arc(Vector2(3.5,-3.5),3,0,TAU,12,w,2.2);c.draw_rect(Rect2(2.5,-6.5,2,3),bg)
		"cat": c.draw_circle(Vector2(0,1.5),4.5,w);c.draw_colored_polygon(PackedVector2Array([Vector2(-4.5,-1),Vector2(-3.5,-6.5),Vector2(-1,-2.5)]),w);c.draw_colored_polygon(PackedVector2Array([Vector2(4.5,-1),Vector2(3.5,-6.5),Vector2(1,-2.5)]),w);c.draw_circle(Vector2(-1.6,1),.8,bg);c.draw_circle(Vector2(1.6,1),.8,bg)
		_: c.draw_circle(Vector2.ZERO,3,w)
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

static func _arc_poly(o:Vector2,r:float,a0:float,a1:float)->PackedVector2Array:
	var p:=PackedVector2Array()
	for i in 13: var a:=lerpf(a0,a1,i/12.0);p.append(o+Vector2(cos(a),sin(a))*r)
	return p

static func _ngon(o:Vector2,r:float,n:int,a0:float)->PackedVector2Array:
	var p:=PackedVector2Array()
	for i in n: var a:=a0+i*TAU/n;p.append(o+Vector2(cos(a),sin(a))*r)
	return p

static func arrow(c:CanvasItem,p:Vector2,f:Vector2,s:=1.0):
	var r:=Vector2(-f.y,f.x)
	var pts:=PackedVector2Array([p+f*14*s,p-f*11*s+r*10*s,p-f*6*s,p-f*11*s-r*10*s])
	c.draw_polyline(pts+PackedVector2Array([pts[0]]),Color.BLACK,3.0,true);c.draw_colored_polygon(pts,Color.WHITE)
