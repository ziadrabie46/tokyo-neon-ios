extends Node
# Renders the subtitle cards of a promo video as transparent PNGs (Arabic shaping needs the game's fonts, not ffmpeg).
#   TR_SCRIPT=<script.json with "lines">  TR_CAPS=<out dir>   ->  cap1.png … capN.png, top.png, foot.png
func _ready():
	UI.fonts()
	var js:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("TR_SCRIPT")))
	var out:=OS.get_environment("TR_CAPS")
	DirAccess.make_dir_recursive_absolute(out)
	var lines:Array=js.lines
	for i in lines.size(): await _card(str(lines[i]),"%s/cap%d.png"%[out,i+1],50,940,Color.WHITE,Color(0,0,0,.66))
	await _card(str(js.get("top","تحديث الأونلاين")),"%s/top.png"%out,66,800,Color("#ffd23f"),Color(.9,.1,.5,.82))
	await _card("ziadgg.itch.io/tokyoneon","%s/foot.png"%out,46,800,Color("#29e7ff"),Color(0,0,0,.6))
	get_tree().quit()

func _card(txt:String,path:String,size:int,w:int,col:Color,bg:Color):
	var vp:=SubViewport.new();vp.transparent_bg=true;vp.size=Vector2i(w+40,700);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var pc:=PanelContainer.new();var sb:=StyleBoxFlat.new();sb.bg_color=bg;sb.set_corner_radius_all(26)
	sb.content_margin_left=30;sb.content_margin_right=30;sb.content_margin_top=18;sb.content_margin_bottom=22
	pc.add_theme_stylebox_override("panel",sb);pc.position=Vector2(20,20);pc.custom_minimum_size=Vector2(w,0)
	var l:=Label.new();l.text=txt;l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font",UI.font_b);l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",col);l.add_theme_constant_override("outline_size",8);l.add_theme_color_override("font_outline_color",Color(0,0,0,.9))
	pc.add_child(l);vp.add_child(pc)
	for i in 4: await get_tree().process_frame
	var img:=vp.get_texture().get_image()
	var r:=Rect2i(Vector2i(pc.position),Vector2i(pc.size))
	img.get_region(r.intersection(Rect2i(Vector2i.ZERO,img.get_size()))).save_png(path)
	vp.queue_free()
