extends "res://dev/t_play.gd"
# dev: street stories (phone -> "مهمات الشارع"): panel opens, each of the 3 missions starts from the panel and completes,
# the gift + achievement land, the lantern activity can be repeated, and the save keeps G.wk.
func _ready():
	Engine.time_scale=3.0
	G.money=5000;G.story=0;G.ch2=0;G.ch4=0;G.ch5=0;G.wm=0;G.wk=0;G.owned=["kiri"];G.wp={"own":{},"sl":["",""],"cur":0};G.hp=100;G.minute=19*60;G.day=0
	G.char_id="zigoon";G.ver=3;G.daily=Time.get_date_string_from_system();G.reset_v3()
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(5);M._close_panel()
	var L:Array=M.missions.wk_list()
	ok(L.size()==6,"6 street missions (%d)"%L.size())
	# the phone tile exists
	M.open_wk();await frames(3)
	ok(M.panel_box!=null,"panel opens")
	M._close_panel();await frames(2)
	var money0:=G.money
	for i in L.size():
		var d:Dictionary=L[i]
		G.money=5000
		# locked until the previous one is done
		ok(i<=G.wk,"mission %d unlocked in order"%i)
		await _on_foot()
		d["wk"]=i;M.missions.start(d,false);await frames(3)
		ok(M.missions.active(),"%s started"%str(d.t))
		var r:=await _solve()
		await frames(4)
		if M.in_dialog: await _skip()
		ok(r=="" and G.wk==i+1,"%s done (wk=%d) %s"%[str(d.t),G.wk,r])
		ok(G.money>5000,"%s paid (%d)"%[str(d.t),G.money])
	ok("lightbody" in G.owned,"gift lightbody owned")
	ok("armored" in G.owned,"gift armored owned")
	var w:=0
	while not ("wk" in G.ach) and w<900: w+=1;await frames(1)
	ok("wk" in G.ach,"achievement wk unlocked (after %d frames)"%w)
	# lantern hunt twice
	for k in 2:
		var m0:=G.money
		M.missions.start(M.missions.lantern_def(),false);await frames(3)
		ok(M.missions.active(),"lantern %d started"%k)
		var r2:=await _solve();await frames(3)
		ok(r2=="" and G.money>m0 and G.wk==6,"lantern %d done +%d"%[k,G.money-m0])
	# panel with everything unlocked + save/load keeps wk
	M.open_wk();await frames(3);M._close_panel()
	G.save_game();G.wk=0;G.load_game()
	ok(G.wk==6,"wk saved/loaded (%d)"%G.wk)
	# hidden lanterns: 24, each collectible by walking up to it, milestones pay, final one gifts the plane
	var E=M.extras
	ok(E.lans.size()==24,"24 hidden lanterns (%d)"%E.lans.size())
	var near:Array=E.near_lans(Vector3(E.lans[0].p.x,0,E.lans[0].p.y),10.0)
	ok(near.size()>=1,"near_lans sees a lantern")
	await _on_foot()
	var m1:=G.money
	for k in 24:
		var c:Dictionary=E.lans[k]
		M.player.position=Vector3(c.p.x,0,c.p.y);await frames(3)
		if k==0: ok(G.lan.size()==1,"first lantern picked up by walking (%d)"%G.lan.size());ok(G.money>=m1+1500,"first lantern pays")
	ok(G.lan.size()==24,"all 24 lanterns found (%d)"%G.lan.size())
	ok("plane" in G.owned,"plane gifted for the last lantern")
	w=0
	while not ("lan24" in G.ach) and w<900: w+=1;await frames(1)
	ok("lan24" in G.ach and "lan6" in G.ach,"lantern achievements")
	G.save_game();G.lan=[];G.load_game()
	ok(G.lan.size()==24,"lanterns saved/loaded (%d)"%G.lan.size())
	# storm: weather is selectable, strikes flash + thunder, rain at full
	var heard:=[0]
	M.sky.thunder.connect(func(): heard[0]+=1)
	M.sky.set_weather("storm");M.sky.rain_amt=1.0;M.sky.strike()
	var fl:float=M.sky.flash
	await frames(40)
	ok(fl>=.99 and M.sky.weather=="storm","storm lightning flash %.2f"%fl)
	await frames(200)
	ok(heard[0]>=1,"thunder after the flash (%d)"%heard[0])
	ok(M.sky.WX.storm.name=="عاصفة","storm weather has a name")
	M.sky.set_weather("clear")
	var f:=0
	for l in log_lines: if l.begins_with("FAIL"): f+=1
	print("SUMMARY %d checks, %d failed"%[log_lines.size(),f])
	get_tree().quit()
