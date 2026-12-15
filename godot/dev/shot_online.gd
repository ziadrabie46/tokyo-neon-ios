extends Node
# screenshots of the online mode UI + world (needs a local relay: dev/shot_online.sh).  env TAG=<name>
var M
var n:=0
var tag:=""
func frames(k:int):
	for i in k: await get_tree().process_frame
func shot(nm:String):
	await frames(6)
	get_viewport().get_texture().get_image().save_png("/tmp/on_%s_%02d_%s.png"%[tag,n,nm]);n+=1
func snap(id:int,x:float,z:float,h:float,car:String,w:="",hp:=100):
	var d:={"k":"s","p":[x,0.0,z],"h":h,"v":[0,0],"hp":hp,"sp":0.0,"st":0.0,"f":0}
	if car!="": d["c"]=car
	else: d["a"]=0;d["w"]=w
	M.online._snap_in(id,d)
func _ready():
	tag=OS.get_environment("TAG")
	G.minute=18*60+30;G.story=99;G.ch2=99;G.ch4=99;G.ch5=99;G.money=420000;G.hp=100;G.ver=99;G.daily="x";G.reset_v3()
	G.owned=["kiri","hazer"];G.settings.car="hazer";G.settings["relay"]=OS.get_environment("TN_RELAY")
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	await frames(20)
	await shot("main_menu")
	var O:Online=M.online;var U:OnlineUI=O.ui
	U.open_menu();await shot("online_menu")
	U.open_host();U.f_name.text="نادي السرعة";U.f_pass.text="1234";await shot("host_form")
	U.v_name="";U.v_pass="";U.open_join()
	U._rooms([{"name":"نادي السرعة","locked":true,"players":3,"max":8,"host":"زيجون","info":{"a":"دورة شيبويا"}},{"name":"Drift Kings","locked":false,"players":5,"max":12,"host":"Ken","info":{}}])
	await shot("join_form")
	U.open_info();await shot("info")
	if OS.get_environment("ONLY_FORMS")=="1":
		print("SHOTS DONE");get_tree().quit();return
	M._close_panel()
	# host a real server on the local relay
	O.host_server("نادي السرعة","1234",8,"زيجون")
	var t0:=Time.get_ticks_msec()
	while not O.active and Time.get_ticks_msec()-t0<15000: await get_tree().process_frame
	print("active ",O.active," ",U.st.text if U.st else "")
	await frames(30)
	# fake players around the hub
	var p:Vector3=M.player.position
	O.net.players[2]={"nick":"لوجيه"};O.nicks[2]="لوجيه";O.net.players[3]={"nick":"كين"};O.nicks[3]="كين";O.net.players[4]={"nick":"كريم"};O.nicks[4]="كريم"
	O.H.add_player(2,"لوجيه");O.H.add_player(3,"كين");O.H.add_player(4,"كريم")
	O.info[2]={"m":"sophia","c":"hazer","tn":{}};O.info[3]={"m":"jpman","c":"kiri","tn":{}};O.info[4]={"m":"father","c":"hazer","tn":{}}
	var fw:=Vector3(sin(M.player.yaw),0,cos(M.player.yaw))
	var sd:=Vector3(fw.z,0,-fw.x)
	var a:=p+fw*6+sd*2.5;var b:=p+fw*10-sd*3;var c:=p+fw*14+sd*1
	snap(2,a.x,a.z,M.player.yaw+PI,"","pistol");snap(3,b.x,b.z,M.player.yaw+PI,"hazer");snap(4,c.x,c.z,M.player.yaw+PI+.4,"")
	await frames(40);await shot("world_hub")
	O.ui.open_hub("players");await shot("hub_players")
	O.ui.tab="acts";O.ui.open_hub();await shot("hub_acts")
	O.ui.sel_mods=["moon","nitro","x2"];O.ui.cat="dm";O.ui.open_hub();await shot("hub_acts_dm_mods")
	O.ui.open_hub("chat");O._chat(2,"يلا نبدأ سباق؟");O._chat(O.my_id,"ماشي");O.ui.open_hub("chat");await shot("hub_chat")
	O.ui.open_hub("more");await shot("hub_more")
	M._close_panel()
	# race HUD
	var race:Dictionary=OCat.get_act("race_shibuya") if not OCat.get_act("race_shibuya").is_empty() else OCat.by_cat("race")[0]
	O.start_activity(str(race.id),["x2"]);await frames(30)
	snap(2,M.player.position.x+4,M.player.position.z+3,M.player.yaw,"hazer");snap(3,M.player.position.x-4,M.player.position.z+3,M.player.yaw,"kiri")
	await frames(20);await shot("race_count")
	await get_tree().create_timer(5.5).timeout
	await frames(10);await shot("race_run")
	# results card
	O._end_in({"k":"end","rk":[[1,3200,"41.2 ث"],[2,3000,"44.9 ث"],[3,2500,"2/9"]],"rw":{"1":3200,"2":2100},"why":"all","a":str(race.id),"w":1,"names":{"1":"زيجون","2":"لوجيه","3":"كين"}})
	await shot("results")
	M._close_panel()
	O.leave("test",true)
	print("SHOTS DONE")
	get_tree().quit()
