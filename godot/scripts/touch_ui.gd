class_name TouchUI
extends Control
# Phone controls v2: shaped, colour-coded buttons with code-drawn icons.
#   on foot : floating stick + jump (diamond) / run (pill) / fire (hexagon) / aim / reload / swap / context action (pill)
#   in a car: steering wheel | arrow pads | floating stick  +  gas & brake pedals, drift (hexagon), nitro (diamond),
#             horn, lights, camera, look-back, radio, exit
#   in a plane: D-pad cross (pitch + roll), pedals, exit
# Data channels stay in Main (tbtn held flags, joy_id/joy_vec stick, look_id/mouse_d camera drag) so the dev tests still work.

const GAS:=Color("#4cd964")
const BRK:=Color("#ff4d4d")
const HBK:=Color("#ff9f1a")
const NIT:=Color("#29b6ff")
const FIR:=Color("#ff5a36")
const JMP:=Color("#f0c419")
const NEU:=Color("#dfe3ea")
const WHEEL_FULL:=1.25     # wheel angle (rad) for full lock
const WHEEL_MAX:=2.1
const BASE:=.76      # default size: smaller than the first version so the game stays visible (Settings slider scales it)

signal relaid
var M:Node
var bs:Array=[]
var tgt:={}
var steer:=0.0
var wheel_rot:=0.0
var wheel_id:=-1
var wheel_last:=0.0
var wc:=Vector2.ZERO
var wr:=88.0
var sz:=1.0
var style:="wheel"
var ctx:="f"
var vs:=Vector2(844,390)
var stick_c:=Vector2.ZERO
var sig:=0
var act_txt:="تفاعل"
var act_ic:="tap"
var aim_on:=false
var _first:=true

# id, shape, w, h, side, x, y, icon, label, contexts, condition, hold-key, colour
const SPEC:=[
	["jump","dia",96,96,"r",66,72,"jump","نط","f","","",JMP],
	["run","pill",104,56,"r",196,52,"run","جري","f","","run",NEU],
	["fire","hex",100,88,"r",72,190,"fire","","f","wp","fire",FIR],
	["aim","rr",78,58,"r",188,158,"aim","","f","wp","",NEU],
	["rel","rr",70,52,"r",292,54,"reload","","f","wp","",NEU],
	["swap","trap",70,52,"r",282,128,"swap","","f","hasw","",NEU],
	["act","pill",172,62,"r",196,272,"","","f","act","",NEU],
	["actc","pill",150,60,"l",290,205,"","","c","act","",NEU],
	["gas","pedal",80,138,"r",54,86,"up","بنزين","cp","","gas",GAS],
	["brk","pedal",72,104,"r",146,68,"stop","فرامل","cp","","brake",BRK],
	["hb","hex",76,68,"r",238,46,"hb","درفت","c","","hb",HBK],
	["nit","dia",76,76,"r",240,122,"nitro","","c","nitro","nitro",NIT],
	["exit","oct",58,58,"r",40,204,"exit","","cp","","",NEU],
	["horn","skew",62,50,"r",108,204,"horn","","c","","",NEU],
	["lite","pent",54,56,"r",176,204,"lights","","c","","",NEU],
	["cam","trap",58,48,"r",244,204,"cam","","c","","",NEU],
	["back","rr",58,48,"r",40,262,"back","","c","","back",NEU],
	["radio","skew",62,50,"r",108,262,"radio","","c","","",NEU],
	["sl","arl",104,100,"l",72,62,"left","","c","ar","sl",NEU],
	["sr","arr",104,100,"l",190,62,"right","","c","ar","sr",NEU],
	["pu","aru",64,58,"l",120,184,"up","","p","","up",NEU],
	["pd","ard",64,58,"l",120,56,"down","","p","","down",NEU],
	["pl","arl",58,64,"l",52,120,"left","","p","","sl",NEU],
	["pr","arr",58,64,"l",188,120,"right","","p","","sr",NEU],
]

func setup(m:Node):
	M=m;set_anchors_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_IGNORE
	reload_settings()
	get_viewport().size_changed.connect(relayout)

func reload_settings():
	sz=clampf(float(G.settings.get("tsize",100))/100.0,.7,1.5)*BASE
	style=str(G.settings.get("tsteer","wheel"))
	modulate.a=clampf(float(G.settings.get("topa",75))/100.0,.3,1.0)
	relayout()

func relayout():
	M._calc_safe();vs=get_viewport().get_visible_rect().size
	if M: _release_all()
	bs.clear()
	for r in SPEC:
		var w:float=float(r[2])*sz;var h:float=float(r[3])*sz;var x:float=float(r[5])*sz;var y:float=float(r[6])*sz
		var c:=Vector2(vs.x-float(M.safe_r)-x if str(r[4])=="r" else float(M.safe_l)+x,vs.y-y)
		var B:={"id":r[0],"s":r[1],"w":w,"h":h,"c":c,"ic":r[7],"t":r[8],"ctx":r[9],"cond":r[10],"hold":r[11],"col":r[12],"on":false,"idx":-1,"vis":false,"side":r[4]}
		B.pts=_poly(str(r[1]),w,h)
		if str(r[1]) in ["rr","pill","pedal"]:
			var sb:=StyleBoxFlat.new();sb.set_border_width_all(2)
			var rad:=h*.5 if r[1]=="pill" else (w*.26 if r[1]=="pedal" else minf(w,h)*.24)
			sb.set_corner_radius_all(int(rad));sb.shadow_size=3;sb.shadow_color=Color(0,0,0,.28);sb.shadow_offset=Vector2(0,2)
			sb.anti_aliasing=true;B.sb=sb
		bs.append(B)
	# keep clear of the HUD: right side below the money/clock block, left side below the minimap
	for side in ["r","l"]:
		var lim:=96.0 if side=="r" else 158.0;var top:=vs.y
		for B in bs:
			if str(B.side)==side and not str(B.id).begins_with("act"): top=minf(top,B.c.y-float(B.h)*.5)
		if top<lim:
			var k:=(vs.y-lim)/(vs.y-top)
			for B in bs:
				if str(B.side)==side and not str(B.id).begins_with("act"): B.c=Vector2(B.c.x,vs.y-(vs.y-B.c.y)*k)
	wr=minf(88.0*sz,(vs.y-196.0-24.0*sz)*.5);wc=Vector2(float(M.safe_l)+wr+30.0*sz,vs.y-wr-24.0*sz)
	sig=0;queue_redraw();relaid.emit()

func _poly(s:String,w:float,h:float)->PackedVector2Array:
	var a:=w*.5;var b:=h*.5
	match s:
		"hex": return PackedVector2Array([Vector2(-a,0),Vector2(-a*.5,-b),Vector2(a*.5,-b),Vector2(a,0),Vector2(a*.5,b),Vector2(-a*.5,b)])
		"dia": return PackedVector2Array([Vector2(0,-b),Vector2(a,0),Vector2(0,b),Vector2(-a,0)])
		"oct":
			var k:=minf(a,b)*.42
			return PackedVector2Array([Vector2(-a+k,-b),Vector2(a-k,-b),Vector2(a,-b+k),Vector2(a,b-k),Vector2(a-k,b),Vector2(-a+k,b),Vector2(-a,b-k),Vector2(-a,-b+k)])
		"trap": return PackedVector2Array([Vector2(-a*.78,-b),Vector2(a*.78,-b),Vector2(a,b),Vector2(-a,b)])
		"skew": return PackedVector2Array([Vector2(-a+a*.34,-b),Vector2(a,-b),Vector2(a-a*.34,b),Vector2(-a,b)])
		"pent": return PackedVector2Array([Vector2(-a,-b),Vector2(a,-b),Vector2(a,b*.25),Vector2(0,b),Vector2(-a,b*.25)])
		"arl": return PackedVector2Array([Vector2(-a,0),Vector2(-a*.15,-b),Vector2(a,-b),Vector2(a,b),Vector2(-a*.15,b)])
		"arr": return PackedVector2Array([Vector2(a,0),Vector2(a*.15,-b),Vector2(-a,-b),Vector2(-a,b),Vector2(a*.15,b)])
		"aru": return PackedVector2Array([Vector2(0,-b),Vector2(a,-b*.15),Vector2(a,b),Vector2(-a,b),Vector2(-a,-b*.15)])
		"ard": return PackedVector2Array([Vector2(0,b),Vector2(a,b*.15),Vector2(a,-b),Vector2(-a,-b),Vector2(-a,b*.15)])
	return PackedVector2Array()

# ------------------------------------------------------------------ state
func _ctx_now()->String:
	var p=M.player
	if p.car==null: return "f"
	return "p" if p.car.m.type=="plane" else "c"

func _vis(B:Dictionary)->bool:
	if not (str(B.ctx).contains(ctx)): return false
	match str(B.cond):
		"wp": return M.weapons.cur_w()!=""
		"hasw": return not G.wp.own.is_empty()
		"act": return M.near_action!="" and not M.in_dialog and (ctx=="f" or M.near_action=="garage")
		"nitro": return ctx=="c" and bool(M.player.car.tune.get("nitro",false))
		"ar": return style=="arrows"
	return true

func tick(dt:float):
	if M.paused or M.in_dialog or M.bigmap:
		_release_all()
	var nc:=_ctx_now()
	if nc!=ctx:
		ctx=nc;_release_all(false);aim_on=false;M.aim_toggle=false
	if M.weapons.cur_w()=="" and aim_on: aim_on=false;M.aim_toggle=false
	_act_label()
	var vb:=0;var ob:=0;var i:=0
	for B in bs:
		var v:=_vis(B)
		if not v and B.on: _release(B);_drop_tgt(B)
		B.vis=v
		if v: vb|=(1<<i)
		if B.on: ob|=(1<<i)
		i+=1
	# steering value for the wheel / arrow pads
	if ctx=="c" and style=="wheel":
		if wheel_id<0: wheel_rot=move_toward(wheel_rot,0.0,(5.0+absf(wheel_rot)*5.0)*dt)
		steer=clampf(wheel_rot/WHEEL_FULL,-1.0,1.0)
	elif (ctx=="c" and style=="arrows") or ctx=="p":
		var t:=(1.0 if M.tbtn.get("sr",false) else 0.0)-(1.0 if M.tbtn.get("sl",false) else 0.0)
		var rate:=3.2
		if t==0.0: rate=6.5
		elif signf(t)!=signf(steer) and steer!=0.0: rate=9.0
		steer=move_toward(steer,t,rate*dt)
	else:
		steer=move_toward(steer,0.0,12.0*dt);wheel_rot=0.0
	var h:=hash([ctx,vb,ob,aim_on,act_txt,int(steer*40.0),int(wheel_rot*40.0),M.joy_id,int(M.joy_vec.x*30.0),int(M.joy_vec.y*30.0),wheel_id])
	if h!=sig or _first:
		sig=h;_first=false;queue_redraw()

func steer_on()->bool:
	return (ctx=="c" and style!="stick") or ctx=="p"

func _act_label():
	var t:="تفاعل";var ic:="tap"
	match M.near_action:
		"car": t="اركب";ic="car"
		"talk","ch2","ch4","ch5": t="اتكلم";ic="talk"
		"door": t="ادخل";ic="door"
		"dealer": t="المعرض";ic="car"
		"garage": t="الورشة";ic="wrench"
		"spot": t="تفاعل";ic="tap"
	var na:String=M.near_action
	if na.begins_with("food:"): t="كُل";ic="food"
	elif na.begins_with("prop:"): t="عقار";ic="house"
	act_txt=t;act_ic=ic

# ------------------------------------------------------------------ input
func handle(e:InputEvent)->bool:
	if M.paused or M.bigmap:
		if e is InputEventScreenTouch and not e.pressed: _up(e.index)
		return false
	if e is InputEventScreenTouch:
		if e.pressed: return _down(e.index,e.position)
		_up(e.index);return true
	if e is InputEventScreenDrag:
		_drag(e.index,e.position,e.relative);return true
	return false

func _hit(B:Dictionary,p:Vector2)->bool:
	var d:Vector2=p-B.c;var pad:=10.0
	var a:float=float(B.w)*.5+pad;var b:float=float(B.h)*.5+pad
	if B.s=="dia": return absf(d.x)/a+absf(d.y)/b<=1.08
	return absf(d.x)<=a and absf(d.y)<=b

func _buzz():
	if bool(G.settings.get("haptic",true)): Input.vibrate_handheld(12)

func _down(idx:int,pos:Vector2)->bool:
	var n:=bs.size()
	for k in range(n-1,-1,-1):
		var B:Dictionary=bs[k]
		if B.vis and not B.on and _hit(B,pos):
			_press(B,idx);tgt[idx]={"k":"btn","b":B};return true
	if ctx=="c" and style=="wheel" and wheel_id<0 and (pos-wc).length()<wr*1.3:
		wheel_id=idx;wheel_last=(pos-wc).angle();tgt[idx]={"k":"wheel"};_buzz();return true
	var stick_ok:=ctx=="f" or (ctx=="c" and style=="stick")
	if stick_ok and pos.x<vs.x*.44 and pos.y>vs.y*.28 and M.joy_id<0:
		M.joy_id=idx;M.joy_center=pos;M.joy_vec=Vector2.ZERO;stick_c=pos;tgt[idx]={"k":"stick"};return true
	if M.look_id<0:
		M.look_id=idx;M.look_last=pos;tgt[idx]={"k":"look"}
	return true

func _up(idx:int):
	if not tgt.has(idx):
		if idx==M.joy_id: M.joy_id=-1;M.joy_vec=Vector2.ZERO
		if idx==M.look_id: M.look_id=-1
		return
	var T:Dictionary=tgt[idx]
	match T.k:
		"btn": if T.b!=null: _release(T.b)
		"wheel": wheel_id=-1
		"stick": M.joy_id=-1;M.joy_vec=Vector2.ZERO
		"look": M.look_id=-1
	tgt.erase(idx)

func _drag(idx:int,pos:Vector2,_rel:Vector2):
	if not tgt.has(idx): return
	var T:Dictionary=tgt[idx]
	match T.k:
		"btn":
			var B=T.b
			if B!=null and str(B.hold)!="" and not _hit(B,pos):
				_release(B);T.b=null
			if T.b==null:
				for k in range(bs.size()-1,-1,-1):
					var N:Dictionary=bs[k]
					if N.vis and not N.on and str(N.hold)!="" and _hit(N,pos): _press(N,idx);T.b=N;break
		"wheel":
			var a:=(pos-wc).angle()
			wheel_rot=clampf(wheel_rot+angle_difference(wheel_last,a),-WHEEL_MAX,WHEEL_MAX);wheel_last=a
		"stick":
			var d:Vector2=(pos-M.joy_center)/56.0
			if d.length()>1.0: d=d.normalized()
			M.joy_vec=d
		"look":
			# web: .006 rad per CSS px (player turns .005 per unit)
			M.mouse_d+=(pos-M.look_last)*1.2*float(G.settings.get("sens",100))/100.0;M.look_last=pos

func _press(B:Dictionary,idx:int):
	B.on=true;B.idx=idx;_buzz();queue_redraw()
	if str(B.hold)!="": M.tbtn[str(B.hold)]=true
	else: _tap(str(B.id))

func _release(B:Dictionary):
	B.on=false;B.idx=-1;queue_redraw()
	if str(B.hold)!="": M.tbtn[str(B.hold)]=false

func _drop_tgt(B:Dictionary):
	for k in tgt.keys():
		if is_same(tgt[k].get("b"),B): tgt[k].b=null

func _release_all(sticks:=true):
	for B in bs:
		if B.on: _release(B)
	if sticks:
		if tgt.size()>0 or wheel_id>=0 or M.joy_id>=0 or M.look_id>=0:
			tgt.clear();wheel_id=-1;M.joy_id=-1;M.joy_vec=Vector2.ZERO;M.look_id=-1
	else:
		wheel_id=-1
		for k in tgt.keys():
			if tgt[k].k=="btn" or tgt[k].k=="wheel": tgt.erase(k)
	for k in ["gas","brake","hb","nitro","back","up","down","sl","sr","run","fire"]: M.tbtn[k]=false

func _tap(id:String):
	match id:
		"jump": M.IN.jump_p=true
		"act","actc": M._touch_act()
		"aim": aim_on=not aim_on;M.aim_toggle=aim_on
		"rel": M.weapons.reload()
		"swap": M.weapons.cycle()
		"exit": M._act_car()
		"horn": M._horn()
		"lite": M._lights()
		"cam": M._cycle_cam()
		"radio": M.extras.radio_next()

# ------------------------------------------------------------------ drawing
func _draw():
	if M==null: return
	if ctx=="c" and style=="wheel": _draw_wheel()
	if ctx=="f" or (ctx=="c" and style=="stick"): _draw_stick()
	for B in bs:
		if B.vis: _draw_btn(B)

func _draw_btn(B:Dictionary):
	var c:Vector2=B.c;var w:float=B.w;var h:float=B.h;var col:Color=B.col
	var id:String=B.id
	var on:bool=B.on or (id=="aim" and aim_on)
	var white:bool=id.begins_with("act")
	var fill:=Color(col.r*.20,col.g*.20,col.b*.20,.40);var edge:=Color(col.r,col.g,col.b,.70);var ink:=Color.WHITE
	if white: fill=Color(1,1,1,.93);edge=Color.WHITE;ink=Color("#101114")
	if on: fill=Color(col.r*.45+.55,col.g*.45+.55,col.b*.45+.55,.94);edge=Color.WHITE;ink=Color("#101114")
	var s:String=B.s
	if B.has("sb"):
		var sb:StyleBoxFlat=B.sb;sb.bg_color=fill;sb.border_color=edge
		draw_style_box(sb,Rect2(c-Vector2(w,h)*.5,Vector2(w,h)))
		if s=="pedal":
			var rc:=Color(1,1,1,.55 if on else .16)
			for k in 3: draw_line(c+Vector2(-w*.30,h*(.03+.095*k)),c+Vector2(w*.30,h*(.03+.095*k)),rc,3.0)
	else:
		var pts:PackedVector2Array=B.pts
		var P:=PackedVector2Array();var Sh:=PackedVector2Array();var Ib:=PackedVector2Array()
		for p in pts: P.append(c+p);Sh.append(c+p+Vector2(0,3));Ib.append(c+p*.82)
		draw_colored_polygon(Sh,Color(0,0,0,.26))
		draw_colored_polygon(P,fill)
		Ib.append(Ib[0]);draw_polyline(Ib,Color(1,1,1,.30 if on else .11),1.5,true)
		P.append(P[0]);draw_polyline(P,edge,2.4,true)
	var lab:String=B.t
	var isz:=minf(w,h)*.30
	if white:
		var ix:=c.x+w*.5-30.0*sz
		_icon(act_ic,Vector2(ix,c.y),minf(h*.30,20.0),ink)
		_text(act_txt,Vector2(c.x-14.0*sz,c.y),maxi(15,int(22*sz)),ink)
		return
	if s=="pedal":
		_icon(str(B.ic),c+Vector2(0,-h*.24),w*.21,ink)
		_text(lab,c+Vector2(0,h*.38),maxi(11,int(13*sz+1)),ink)
		return
	if lab!="" and h>=60:
		_icon(str(B.ic),c+Vector2(0,-h*.10),isz*.92,ink)
		_text(lab,c+Vector2(0,h*.30),maxi(11,int(12*sz+1)),ink)
	else:
		_icon(str(B.ic),c,isz,ink)

func _text(t:String,c:Vector2,fs:int,col:Color):
	var f:=UI.font_k
	var w:=f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	draw_string(f,c+Vector2(-w*.5,fs*.34),t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func _draw_wheel():
	var c:=wc;var R:=wr;var held:=wheel_id>=0
	draw_circle(c,R*1.02,Color(0,0,0,.20))
	draw_arc(c,R*.88,0,TAU,64,Color(0,0,0,.55),R*.22,true)
	draw_arc(c,R*.88,0,TAU,64,Color(.9,.92,.96,.95 if held else .72),R*.13,true)
	for a in [PI,0.0,PI*.5]:
		var d:=Vector2.from_angle(a+wheel_rot)
		draw_line(c+d*R*.18,c+d*R*.80,Color(0,0,0,.5),R*.15,true)
		draw_line(c+d*R*.18,c+d*R*.80,Color(.9,.92,.96,.95 if held else .72),R*.09,true)
	draw_circle(c,R*.23,Color(0,0,0,.55));draw_circle(c,R*.18,Color(.9,.92,.96,.95 if held else .72))
	var m:=Vector2.from_angle(-PI*.5+wheel_rot)
	draw_line(c+m*R*.74,c+m*R*1.0,Color("#f0c419"),R*.09,true)

func _oct(c:Vector2,r:float)->PackedVector2Array:
	var P:=PackedVector2Array()
	for k in 8: P.append(c+Vector2.from_angle(PI/8+k*PI/4)*r)
	return P

func _draw_stick():
	var on:bool=M.joy_id>=0
	var c:Vector2=stick_c if on else Vector2(float(M.safe_l)+110*sz,vs.y-120*sz)
	var R:=64.0*sz
	var P:=_oct(c,R);P.append(P[0])
	draw_colored_polygon(_oct(c,R),Color(0,0,0,.14 if not on else .22))
	draw_polyline(P,Color(1,1,1,.36 if not on else .6),2.0,true)
	for k in 4:
		var d:=Vector2.from_angle(k*PI*.5);var n:=Vector2(-d.y,d.x)
		var t:=c+d*R*.78
		draw_colored_polygon(PackedVector2Array([t+d*7,t-d*6+n*8,t-d*6-n*8]),Color(1,1,1,.4 if not on else .65))
	var kp:Vector2=c+(M.joy_vec*48.0*sz if on else Vector2.ZERO)
	draw_colored_polygon(_oct(kp,27*sz),Color(1,1,1,.78 if on else .5))
	var K:=_oct(kp,27*sz);K.append(K[0]);draw_polyline(K,Color(0,0,0,.25),1.5,true)

# ------------------------------------------------------------------ icons (unit box -1..1 scaled by s)
func _pl(c:Vector2,s:float,pts:Array,col:Color,lw:float,closed:=false,fill:=false):
	var P:=PackedVector2Array()
	for p in pts: P.append(c+(p as Vector2)*s)
	if fill: draw_colored_polygon(P,col);return
	if closed: P.append(P[0])
	draw_polyline(P,col,lw,true)

func _icon(id:String,c:Vector2,s:float,col:Color):
	var lw:=maxf(2.0,s*.16)
	match id:
		"fire":
			_pl(c,s,[Vector2(-1,-.5),Vector2(.95,-.5),Vector2(.95,-.05),Vector2(.1,-.05),Vector2(.1,.2),Vector2(-.18,.2),Vector2(-.5,.95),Vector2(-.95,.95),Vector2(-.7,-.05),Vector2(-1,-.05)],col,lw,true,true)
			draw_line(c+Vector2(1.1,-.3)*s,c+Vector2(1.5,-.45)*s,col,lw);draw_line(c+Vector2(1.1,-.15)*s,c+Vector2(1.55,-.15)*s,col,lw)
		"aim":
			draw_arc(c,s*.68,0,TAU,28,col,lw,true)
			for k in 4:
				var d:=Vector2.from_angle(k*PI*.5);draw_line(c+d*s*.4,c+d*s*1.05,col,lw)
			draw_circle(c,s*.1,col)
		"reload":
			draw_arc(c,s*.7,-.6,4.2,24,col,lw,true)
			var e:=c+Vector2.from_angle(4.2)*s*.7
			_pl(e,s,[Vector2(-.15,-.55),Vector2(.1,.15),Vector2(.6,-.35)],col,lw*.9)
		"jump":
			_pl(c,s,[Vector2(-.8,-.05),Vector2(0,-.75),Vector2(.8,-.05)],col,lw*1.3);_pl(c,s,[Vector2(-.8,.65),Vector2(0,-.05),Vector2(.8,.65)],col,lw*1.3)
		"run":
			draw_circle(c+Vector2(.25,-.82)*s,s*.2,col)
			_pl(c,s,[Vector2(.15,-.5),Vector2(-.05,.12)],col,lw*1.2)
			_pl(c,s,[Vector2(-.55,-.28),Vector2(.1,-.4),Vector2(.7,-.12)],col,lw)
			_pl(c,s,[Vector2(-.05,.12),Vector2(.45,.45),Vector2(.4,.95)],col,lw)
			_pl(c,s,[Vector2(-.05,.12),Vector2(-.5,.5),Vector2(-.95,.4)],col,lw)
		"swap":
			_pl(c,s,[Vector2(-.9,-.38),Vector2(.8,-.38)],col,lw);_pl(c,s,[Vector2(.4,-.8),Vector2(.85,-.38),Vector2(.4,0)],col,lw)
			_pl(c,s,[Vector2(.9,.38),Vector2(-.8,.38)],col,lw);_pl(c,s,[Vector2(-.4,0),Vector2(-.85,.38),Vector2(-.4,.8)],col,lw)
		"up": _pl(c,s,[Vector2(-.75,.3),Vector2(0,-.45),Vector2(.75,.3)],col,lw*1.4);_pl(c,s,[Vector2(-.75,.95),Vector2(0,.2),Vector2(.75,.95)],col,lw*1.4)
		"down": _pl(c,s,[Vector2(-.7,-.35),Vector2(0,.35),Vector2(.7,-.35)],col,lw*1.5)
		"left": _pl(c,s,[Vector2(.35,-.75),Vector2(-.4,0),Vector2(.35,.75)],col,lw*1.6)
		"right": _pl(c,s,[Vector2(-.35,-.75),Vector2(.4,0),Vector2(-.35,.75)],col,lw*1.6)
		"stop": _pl(c,s,[Vector2(-.6,-.6),Vector2(.6,-.6),Vector2(.6,.6),Vector2(-.6,.6)],col,lw,true,true)
		"hb":
			draw_arc(c,s*.34,0,TAU,20,col,lw,true)
			draw_line(c+Vector2(0,-.18)*s,c+Vector2(0,.05)*s,col,lw);draw_circle(c+Vector2(0,.19)*s,lw*.55,col)
			draw_arc(c,s*.82,-.85,.85,12,col,lw,true);draw_arc(c,s*.82,PI-.85,PI+.85,12,col,lw,true)
		"nitro":
			_pl(c,s,[Vector2(.25,-1),Vector2(-.7,.2),Vector2(-.08,.2),Vector2(-.3,1),Vector2(.7,-.25),Vector2(.06,-.25)],col,lw,true,true)
		"horn":
			_pl(c,s,[Vector2(-.95,-.3),Vector2(-.45,-.3),Vector2(.15,-.8),Vector2(.15,.8),Vector2(-.45,.3),Vector2(-.95,.3)],col,lw,true,true)
			draw_arc(c+Vector2(.15,0)*s,s*.5,-.8,.8,10,col,lw,true);draw_arc(c+Vector2(.15,0)*s,s*.9,-.8,.8,10,col,lw,true)
		"lights":
			draw_arc(c+Vector2(-.35,0)*s,s*.62,-PI*.5,PI*.5,14,col,lw,true);draw_line(c+Vector2(-.35,-.62)*s,c+Vector2(-.35,.62)*s,col,lw)
			for k in 3:
				var y:=(k-1)*.55;draw_line(c+Vector2(.5,y)*s,c+Vector2(1.05,y*1.35)*s,col,lw)
		"cam":
			_pl(c,s,[Vector2(-.95,-.45),Vector2(-.45,-.45),Vector2(-.3,-.8),Vector2(.3,-.8),Vector2(.45,-.45),Vector2(.95,-.45),Vector2(.95,.75),Vector2(-.95,.75)],col,lw,true)
			draw_arc(c+Vector2(0,.15)*s,s*.36,0,TAU,16,col,lw,true)
		"back":
			draw_line(c+Vector2(-.5,.85)*s,c+Vector2(-.5,-.05)*s,col,lw);draw_arc(c+Vector2(0,-.05)*s,s*.5,PI,TAU,12,col,lw,true)
			draw_line(c+Vector2(.5,-.05)*s,c+Vector2(.5,.3)*s,col,lw);_pl(c,s,[Vector2(.15,.25),Vector2(.5,.85),Vector2(.85,.25)],col,lw,true,true)
		"radio":
			_pl(c,s,[Vector2(-.95,-.4),Vector2(.95,-.4),Vector2(.95,.8),Vector2(-.95,.8)],col,lw,true)
			draw_line(c+Vector2(.45,-.4)*s,c+Vector2(.85,-1)*s,col,lw);draw_arc(c+Vector2(-.4,.2)*s,s*.28,0,TAU,12,col,lw,true)
			for k in 3: draw_line(c+Vector2(.1,-.05+k*.25)*s,c+Vector2(.7,-.05+k*.25)*s,col,lw*.8)
		"exit":
			_pl(c,s,[Vector2(-.2,-.9),Vector2(-.9,-.9),Vector2(-.9,.9),Vector2(-.2,.9)],col,lw)
			draw_line(c+Vector2(-.3,0)*s,c+Vector2(.9,0)*s,col,lw);_pl(c,s,[Vector2(.45,-.42),Vector2(.95,0),Vector2(.45,.42)],col,lw)
		"talk":
			_pl(c,s,[Vector2(-.9,-.7),Vector2(.9,-.7),Vector2(.9,.3),Vector2(.1,.3),Vector2(-.4,.85),Vector2(-.35,.3),Vector2(-.9,.3)],col,lw,true)
			for k in 3: draw_circle(c+Vector2(-.4+k*.4,-.2)*s,s*.1,col)
		"door":
			_pl(c,s,[Vector2(-.55,-.9),Vector2(.55,-.9),Vector2(.55,.9),Vector2(-.55,.9)],col,lw,true);draw_circle(c+Vector2(.25,.05)*s,s*.1,col)
		"car":
			_pl(c,s,[Vector2(-1,.35),Vector2(-.9,-.1),Vector2(-.4,-.15),Vector2(-.15,-.6),Vector2(.5,-.6),Vector2(.8,-.1),Vector2(1,.05),Vector2(1,.35)],col,lw,true)
			draw_circle(c+Vector2(-.5,.4)*s,s*.22,col);draw_circle(c+Vector2(.55,.4)*s,s*.22,col)
		"wrench":
			draw_line(c+Vector2(-.8,.8)*s,c+Vector2(.25,-.25)*s,col,lw*1.4);draw_arc(c+Vector2(.5,-.5)*s,s*.4,.7,TAU-.1,14,col,lw,true)
		"food":
			draw_arc(c+Vector2(0,-.1)*s,s*.8,0,PI,14,col,lw,true);draw_line(c+Vector2(-.8,-.1)*s,c+Vector2(.8,-.1)*s,col,lw)
			draw_line(c+Vector2(-.3,-.55)*s,c+Vector2(-.3,-.95)*s,col,lw*.8);draw_line(c+Vector2(.3,-.55)*s,c+Vector2(.3,-.95)*s,col,lw*.8)
		"house":
			_pl(c,s,[Vector2(-.85,-.1),Vector2(0,-.85),Vector2(.85,-.1),Vector2(.65,-.1),Vector2(.65,.8),Vector2(-.65,.8),Vector2(-.65,-.1)],col,lw,true)
		"tap":
			draw_circle(c+Vector2(0,.05)*s,s*.2,col);draw_arc(c+Vector2(0,.05)*s,s*.55,0,TAU,18,col,lw*.9,true);draw_arc(c+Vector2(0,.05)*s,s*.95,-.5,PI*.5,14,Color(col.r,col.g,col.b,.5),lw*.8,true)
