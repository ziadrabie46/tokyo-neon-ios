extends Node
# UI screenshots: menu, HUD on foot / in car, dialog cut-scene, panels, pause (run with TN_TOUCH=1 for phone layout)
var M
var tag:=""
func shot(nm:String):
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/ui_%s%s.png"%[tag,nm]);print("shot ",nm)
func frames(k:int):
	for i in k: await get_tree().process_frame
func _ready():
	tag="t_" if OS.get_environment("TN_TOUCH")=="1" else "d_"
	G.minute=20*60;G.story=1;G.money=48250;G.wp={"own":{},"sl":["",""],"cur":0}
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	await frames(20);await shot("menu")
	M._play();await frames(30)
	M.near_action="talk";await shot("hud")
	M.wpt=Vector2(200,-150);M._toggle_map();await frames(6);await shot("bigmap");M._bm_zoom(.5);await frames(4);await shot("bigmap2");M._toggle_map()
	M.missions.stars=2;M.weapons.give("pistol");M.weapons.give("rifle");G.wp.cur=1;G.arm=60;G.hp=70;await frames(10);await shot("hud_wp")
	# dialog with the friend
	var f=M.friend;M.player.position=f.position+Vector3(2,0,0);await frames(4)
	M.dialog(["أهلاً يا {p}! أخيراً وصلت طوكيو","p:أيوه! المدينة دي تجنن","تعالى أوريك المدينة… بس الأول محتاجين نجيب الطرد"],null);await frames(30);await shot("dlg1")
	M._dlg_next();await frames(30);await shot("dlg2")
	M.dlg_i=99;M._dlg_next();await frames(20)
	M.open_gunshop();await frames(10);await shot("gunshop")
	M._close_panel();M._open_chars();await frames(20);await shot("chars")
	M._close_panel();M._open_settings();await frames(6);await shot("settings")
	M._close_panel();M.paused=false;M._toggle_pause();await frames(6);await shot("pause")
	M._toggle_pause();await frames(4)
	M._act_car() if false else null
	var c=M.my_car;M.player.position=c.position+Vector3(1,0,0);M.player.enter(c);c.speed=22.0;await frames(20);await shot("car")
	get_tree().quit()
