extends Node
var M
func _ready():
	G.minute=20*60;G.story=1
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	for i in 10: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/rtl_menu.png")
	M._play()
	for i in 30: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/rtl_hud.png");print("rtl ",M.root_ui.is_layout_rtl()," ",TranslationServer.get_locale())
	get_tree().quit()
