extends Node
# headless test: races, drift challenge, speed cameras, chapter 5, garage handling parts
var M
var bad:=0
func frames(k:int):
	for i in k: await get_tree().process_frame
func ok(c:bool,what:String):
	print(("PASS " if c else "FAIL ")+what)
	if not c: bad+=1
func park(p:Vector2,spd:=0.0):
	var c:Vehicle=M.player.car
	c.position=Vector3(p.x,0,p.y);c.speed=spd;c.vx=sin(c.h)*spd;c.vz=cos(c.h)*spd
	M.player.position=c.position

func _ready():
	G.minute=12*60;G.story=99;G.ch2=99;G.ch4=99;G.ch5=0;G.money=500000;G.hp=100;G.ver=99;G.daily="x";G.reset_v3();G.races={}
	G.story=M_story()
	G.owned=["kiri","hazer"];G.settings.car="hazer"
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(10)
	G.story=M.missions.story_list().size();G.ch2=M.missions.ch2_list().size();G.ch4=M.missions.ch4_list().size();G.ch5=0
	M._spawn_my_car();M.player.enter(M.my_car);await frames(5)
	M.cars=M.cars.filter(func(v): return v==M.my_car or v.ai.is_empty() or true)
	for v in M.cars:
		if v!=M.my_car: v.position=Vector3(2000,0,2000)
	# ---- speed camera
	var cam:Dictionary=M.races.cams[0];var m0:int=G.money
	park(Vector2(cam.pos.x-30,cam.pos.z),0.0);await frames(2)
	park(Vector2(cam.pos.x,cam.pos.z),40.0);M.races.update(.016,M.player.position,M.player.car)
	ok(G.money>m0 and int(G.stat.cams)==1,"speed camera paid ¥%d"%(G.money-m0))
	m0=G.money;M.races.update(.016,M.player.position,M.player.car)
	ok(G.money==m0,"camera cooldown")
	# ---- race
	park(Vector2(-4.5,0),0.0);M.races.start_race(Races.RACES[0]);await frames(2)
	ok(M.races.active() and M.races.ev.kind=="race","race started, %d pts, len %.0f"%[M.races.ev.pts.size(),M.races.ev.len])
	var pts:Array=M.races.ev.pts
	for k in pts.size():
		var p:Vector2=pts[k];park(p,10.0);await frames(2)
	ok(not M.races.active(),"race finished")
	ok(G.races.has("s"),"race medal saved: %s"%str(G.races.get("s")))
	# race too slow -> fail
	M.races.start_race(Races.RACES[0]);M.races.ev.t=9999.0;await frames(3)
	ok(not M.races.active(),"race times out")
	# ---- drift challenge
	M.races.start_drift(Races.DRIFTS[0]);ok(M.races.active(),"drift challenge started")
	M.races.on_bank(6000);ok(M.races.drift_score()==6000,"drift bank counts")
	M.races.ev.t=.01;await frames(3)
	ok(not M.races.active() and int(G.races.get("d1",-1))==1,"drift silver (medal %s)"%str(G.races.get("d1")))
	# ---- menus
	M.races.open_menu();await frames(3);M._close_panel();await frames(2)
	M.extras.open_news();await frames(3);M._close_panel();await frames(2)
	M.extras.open_phone();await frames(3);M._close_panel();await frames(2)
	park(M.extras.garage_p,0.0);await frames(2)
	M.extras.open_garage();await frames(3)
	ok(M.panel_box!=null,"garage panel open");M._close_panel();await frames(2)
	var k:String="hazer";var T:Dictionary=M.extras.tune_of(k);T.tyre=3;T.brk=3;T.susp=3;T.eng=3;T.nitro=true;M.my_car.apply_tune(T)
	ok(G.tune[k].has("tyre"),"tune has handling parts")
	# ---- chapter 5
	var L:Array=M.missions.ch5_list()
	ok(L.size()==5,"chapter 5 has 5 missions")
	for i in L.size():
		var def:Dictionary=L[i];def["ch5"]=i
		M.missions.start(def,false);await frames(2)
		var kind:String=M.missions.cur.kind
		match kind:
			"seq","race":
				for pt in M.missions.cur.pts:
					park(pt.p,8.0);await frames(2)
					if not M.missions.active(): break
			"drift":
				M.missions.on_bank(3000);await frames(3)
			"chase":
				var tc:Vehicle=M.missions.chase_car
				park(Vector2(tc.position.x-3,tc.position.z),0.0);tc.ai={};tc.speed=0.0
				for f in 40:
					tc.speed=0.0;park(Vector2(tc.position.x-3,tc.position.z),0.0)
					M.missions.update(.1,M.player.position,true,M.player.car)
					if not M.missions.active(): break
		ok(not M.missions.active() and G.ch5==i+1,"ch5 mission %d (%s) done -> G.ch5=%d"%[i+1,kind,G.ch5])
		if M.in_dialog: M._dlg_end() if M.has_method("_dlg_end") else null
		await frames(3)
		while M.in_dialog: M._dlg_next();await frames(1)
	ok(G.owned.has("caferacer"),"gift caferacer")
	M.extras._check();await frames(2)
	ok(G.ach.has("ch5") and G.ach.has("race1"),"achievements ch5 + race1: "+str(G.ach))
	print("RACES SUMMARY bad=",bad);get_tree().quit()

func M_story()->int: return 99
