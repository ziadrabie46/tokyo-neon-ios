class_name UI
# Small helpers to build the Arabic UI in code (Cairo font, neon style).

static var font_r:Font
static var font_b:Font
static var font_k:Font

static func fonts():
	if font_r: return
	var lat5:FontFile=load("res://fonts/cairo-latin-500-normal.woff2");var lat7:FontFile=load("res://fonts/cairo-latin-700-normal.woff2");var lat9:FontFile=load("res://fonts/cairo-latin-900-normal.woff2")
	var a5:FontFile=load("res://fonts/cairo-arabic-500-normal.woff2");var a7:FontFile=load("res://fonts/cairo-arabic-700-normal.woff2");var a9:FontFile=load("res://fonts/cairo-arabic-900-normal.woff2")
	font_r=_fv(a5,lat5);font_b=_fv(a7,lat7);font_k=_fv(a9,lat9)

static func _fv(a:FontFile,l:FontFile)->Font:
	var f:=FontVariation.new();f.base_font=a;f.fallbacks=[l,SystemFont.new()];return f

static func theme()->Theme:
	fonts()
	var t:=Theme.new();t.default_font=font_b;t.default_font_size=22
	var sb:=StyleBoxFlat.new();sb.bg_color=Color(.06,.04,.1,.88);sb.border_color=Color("#ff2e88");sb.set_border_width_all(2);sb.set_corner_radius_all(14);sb.content_margin_left=22;sb.content_margin_right=22;sb.content_margin_top=10;sb.content_margin_bottom=10
	var sh:=sb.duplicate() as StyleBoxFlat;sh.bg_color=Color(.3,.06,.2,.95);sh.border_color=Color("#ffd23f")
	var sp:=sb.duplicate() as StyleBoxFlat;sp.bg_color=Color(.5,.1,.3,1)
	var sd:=sb.duplicate() as StyleBoxFlat;sd.bg_color=Color(.1,.1,.12,.7);sd.border_color=Color(.3,.3,.35)
	t.set_stylebox("normal","Button",sb);t.set_stylebox("hover","Button",sh);t.set_stylebox("pressed","Button",sp);t.set_stylebox("focus","Button",sh);t.set_stylebox("disabled","Button",sd)
	t.set_color("font_color","Button",Color("#f2eefc"));t.set_color("font_hover_color","Button",Color("#ffd23f"));t.set_color("font_disabled_color","Button",Color(.6,.6,.65))
	var pn:=StyleBoxFlat.new();pn.bg_color=Color(.04,.03,.08,.9);pn.border_color=Color("#3a2856");pn.set_border_width_all(2);pn.set_corner_radius_all(18);pn.content_margin_left=24;pn.content_margin_right=24;pn.content_margin_top=18;pn.content_margin_bottom=18
	t.set_stylebox("panel","PanelContainer",pn);t.set_stylebox("panel","Panel",pn)
	t.set_color("font_color","Label",Color("#f2eefc"));t.set_color("font_outline_color","Label",Color(0,0,0,.85));t.set_constant("outline_size","Label",6)
	return t

static func label(txt:String,size:=22,col:=Color("#f2eefc"),bold:=1)->Label:
	fonts()
	var l:=Label.new();l.text=txt;l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",col)
	l.add_theme_font_override("font",[font_r,font_b,font_k][bold]);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.text_direction=Control.TEXT_DIRECTION_RTL
	return l

static func button(txt:String,cb:Callable,size:=24)->Button:
	var b:=Button.new();b.text=txt;b.add_theme_font_size_override("font_size",size);b.pressed.connect(cb);b.text_direction=Control.TEXT_DIRECTION_RTL;b.focus_mode=Control.FOCUS_NONE
	return b

static func money(v:int)->String:
	var s:=str(absi(v));var o:=""
	while s.length()>3: o=","+s.substr(s.length()-3)+o;s=s.substr(0,s.length()-3)
	return ("-" if v<0 else "")+s+o
