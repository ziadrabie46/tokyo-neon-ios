class_name UI
# Helpers to build the Arabic UI in code. The look follows the web version (Game/index.html, "v7 HUD" + "v8 menus"):
# neutral dark cards, flat menu buttons with a gold right edge, white text with a dark shadow, Cairo font.

const GOLD:=Color("#f0c419")
const GREEN:=Color("#6fbf57")
const CARD:=Color("#141518")
const ROW:=Color("#1a1b1f")
const HOVER:=Color("#24252a")
const GRAY:=Color("#8a8c92")
const SUB:=Color("#9a9ca2")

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

static func box(bg:Color,radius:=4,ml:=16,mt:=8,border:=Color(0,0,0,0),bw:=0)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=bg;s.set_corner_radius_all(radius)
	s.content_margin_left=ml;s.content_margin_right=ml;s.content_margin_top=mt;s.content_margin_bottom=mt
	if bw>0: s.border_color=border;s.set_border_width_all(bw)
	return s

# flat button with a 3px gold edge on the right when hovered / selected
static func _mbox(bg:Color,edge:Color)->StyleBoxFlat:
	var s:=box(bg,4,16,8);s.border_width_right=3;s.border_color=edge;return s

static func theme()->Theme:
	fonts()
	var t:=Theme.new();t.default_font=font_b;t.default_font_size=16
	t.set_stylebox("normal","Button",_mbox(ROW,Color(0,0,0,0)))
	t.set_stylebox("hover","Button",_mbox(HOVER,GOLD))
	t.set_stylebox("focus","Button",StyleBoxEmpty.new())
	t.set_stylebox("pressed","Button",_mbox(Color("#2e2f35"),GOLD))
	t.set_stylebox("disabled","Button",_mbox(Color("#16171a"),Color(0,0,0,0)))
	t.set_color("font_color","Button",Color.WHITE);t.set_color("font_hover_color","Button",Color.WHITE);t.set_color("font_pressed_color","Button",Color.WHITE)
	t.set_color("font_disabled_color","Button",Color("#6a6c72"));t.set_color("font_focus_color","Button",Color.WHITE)
	var card:=box(CARD,6,22,18,Color(1,1,1,.08),1)
	t.set_stylebox("panel","PanelContainer",card);t.set_stylebox("panel","Panel",card)
	t.set_color("font_color","Label",Color.WHITE)
	# sliders in gold
	var grab:=box(GOLD,8,0,0);grab.content_margin_top=6;grab.content_margin_bottom=6
	t.set_stylebox("slider","HSlider",box(Color(1,1,1,.14),3,0,3))
	t.set_stylebox("grabber_area","HSlider",box(GOLD,3,0,3));t.set_stylebox("grabber_area_highlight","HSlider",box(GOLD,3,0,3))
	var sb:=box(Color(1,1,1,.12),3,0,0);t.set_stylebox("scroll","VScrollBar",sb)
	t.set_stylebox("grabber","VScrollBar",box(Color(1,1,1,.3),3,0,0));t.set_stylebox("grabber_highlight","VScrollBar",box(Color(1,1,1,.45),3,0,0))
	return t

# white text with the web HUD's dark shadow ("0 0 3px #000, 0 2px 2px #000")
static func shade(l:Control,outline:=4):
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,.85));l.add_theme_constant_override("shadow_offset_x",0);l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_color_override("font_outline_color",Color(0,0,0,.7));l.add_theme_constant_override("outline_size",outline)

static func label(txt:String,size:=16,col:=Color.WHITE,bold:=1)->Label:
	fonts()
	var l:=Label.new();l.text=txt;l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",col)
	l.add_theme_font_override("font",[font_r,font_b,font_k][bold]);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.text_direction=Control.TEXT_DIRECTION_RTL
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

static func button(txt:String,cb:Callable,size:=16)->Button:
	var b:=Button.new();b.text=txt;b.add_theme_font_size_override("font_size",size);b.pressed.connect(cb);b.text_direction=Control.TEXT_DIRECTION_RTL;b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_override("font",font_k if font_k else null)
	return b

# small pill button (web ".btn"): light grey, or gold when `gold`
static func pill(txt:String,cb:Callable,gold:=false)->Button:
	var b:=button(txt,cb,14);b.custom_minimum_size=Vector2(0,34)
	var n:=box(GOLD if gold else Color("#e8e8e8"),4,14,4);var h:=box((GOLD if gold else Color("#e8e8e8")).lightened(.15),4,14,4);var d:=box(Color("#2a2b30"),4,14,4)
	b.add_theme_stylebox_override("normal",n);b.add_theme_stylebox_override("hover",h);b.add_theme_stylebox_override("pressed",n);b.add_theme_stylebox_override("disabled",d)
	for k in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: b.add_theme_color_override(k,Color("#111"))
	b.add_theme_color_override("font_disabled_color",Color("#6a6c72"))
	return b

# menu button (web ".mb"): big title on the right, small grey note on the left
static func mb(title:String,note:String,cb:Callable,pri:=false)->Button:
	fonts()
	var b:=Button.new();b.custom_minimum_size=Vector2(0,50);b.focus_mode=Control.FOCUS_NONE;b.pressed.connect(cb)
	var clear:=_mbox(Color(1,1,1,.1) if pri else Color(0,0,0,0),GOLD if pri else Color(0,0,0,0))
	b.add_theme_stylebox_override("normal",clear);b.add_theme_stylebox_override("hover",_mbox(Color(1,1,1,.08),GOLD));b.add_theme_stylebox_override("pressed",_mbox(Color(1,1,1,.14),GOLD))
	var hb:=HBoxContainer.new();hb.set_anchors_preset(Control.PRESET_FULL_RECT);hb.offset_left=16;hb.offset_right=-16;hb.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(hb)
	var n:=label(note,13,Color("#c8c9cc") if pri else GRAY,1);n.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;n.size_flags_horizontal=Control.SIZE_EXPAND_FILL;n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;hb.add_child(n)
	var t:=label(title,20,Color.WHITE,2);t.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;t.size_flags_vertical=Control.SIZE_FILL;hb.add_child(t)
	b.set_meta("title",t);b.set_meta("note",n)
	return b

# shop row (web ".car"): name + note on the right, price in green, a button on the left
static func row(title:String,note:String,price:String,btn_txt:String,cb:Callable,enabled:=true,icon:Texture2D=null,gold:=true)->PanelContainer:
	var p:=PanelContainer.new();p.add_theme_stylebox_override("panel",box(ROW,6,12,8))
	var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",12);p.add_child(hb)
	if btn_txt!="":
		var b:=pill(btn_txt,cb,gold);b.disabled=not enabled;b.size_flags_vertical=Control.SIZE_SHRINK_CENTER;hb.add_child(b)
	if price!="":
		var pr:=label(price,16,GREEN,2);pr.text_direction=Control.TEXT_DIRECTION_LTR;pr.size_flags_vertical=Control.SIZE_SHRINK_CENTER;hb.add_child(pr)
	var v:=VBoxContainer.new();v.size_flags_horizontal=Control.SIZE_EXPAND_FILL;v.add_theme_constant_override("separation",0);hb.add_child(v)
	var t:=label(title,16,Color.WHITE,2);t.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;v.add_child(t)
	if note!="":
		var n:=label(note,13,Color("#b8b0d4"),1);n.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;v.add_child(n)
	if icon:
		var ic:=TextureRect.new();ic.texture=icon;ic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;ic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;ic.custom_minimum_size=Vector2(96,44);hb.add_child(ic)
	return p

# segmented choice (web ".seg"): gold when selected
static func seg(opts:Array,cur:String,cb:Callable)->HBoxContainer:
	var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",6);hb.alignment=BoxContainer.ALIGNMENT_BEGIN
	for o in opts:
		var on:bool=str(o[0])==cur
		var b:=button(str(o[1]),func(): cb.call(o[0]),14);b.custom_minimum_size=Vector2(0,36)
		var s:=box(GOLD if on else Color("#24252a"),4,12,4,Color(1,1,1,.1),0 if on else 1)
		b.add_theme_stylebox_override("normal",s);b.add_theme_stylebox_override("hover",box(GOLD if on else Color("#2e2f35"),4,12,4));b.add_theme_stylebox_override("pressed",s)
		var fc:=Color("#111") if on else Color.WHITE
		for k in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(k,fc)
		hb.add_child(b)
	return hb

static func money(v:int)->String:
	var s:=str(absi(v));var o:=""
	while s.length()>3: o=","+s.substr(s.length()-3)+o;s=s.substr(0,s.length()-3)
	return ("-" if v<0 else "")+s+o

# five-point star polygon (Cairo has no ★ glyph and the web build has no system fonts)
static func star_pts(c:Vector2,r:float)->PackedVector2Array:
	var p:=PackedVector2Array()
	for i in 10:
		var a:=-PI/2+i*PI/5;var rr:=r if i%2==0 else r*.45
		p.append(c+Vector2(cos(a),sin(a))*rr)
	return p
