extends Node
# dev: plays the whole campaign from a new game: story (11), chapter 2+3 (wedding), chapter 4.
# For every mission: walk to the friend, start the talk, skip it (real screen tap / skip button alternately),
# then do the objective like a player would (drive to points, catch the thief, fight, lose the cops).
# Prints one PASS/FAIL line per mission and a summary. Run headless:  godot --headless --path . res://dev/t_play.tscn
var M
var log_lines:=[]
var tap_skip:=true
func frames(k:int):
	for i in k: await get_tree().process_frame
func ok(c:bool,what:String):
	var s:=("PASS " if c else "FAIL ")+what;print(s);log_lines.append(s)

func _ready():
	Engine.time_scale=3.0
	G.money=5000;G.story=0;G.ch2=0;G.ch4=0;G.ch5=0;G.wm=0;G.wk=0;G.owned=["kiri"];G.wp={"own":{},"sl":["",""],"cur":0};G.hp=100;G.minute=19*60;G.day=0
	G.char_id=OS.get_environment("CH") if OS.get_environment("CH")!="" else "zigoon";G.ver=3;G.daily=Time.get_date_string_from_system();G.reset_v3()
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(5);M._close_panel()
	var n_story:int=M.missions.story_list().size();var n_ch2:int=M.missions.ch2_list().size();var n_ch4:int=M.missions.ch4_list().size();var n_ch5:int=M.missions.ch5_list().size()
	print("campaign: story %d, ch2/3 %d, ch4 %d, ch5 %d"%[n_story,n_ch2,n_ch4,n_ch5])
	var guard:=0
	while (G.story<n_story or G.ch2<n_ch2 or G.ch4<n_ch4 or G.ch5<n_ch5) and guard<55:
		guard+=1
		await _one_mission()
	ok(G.story==n_story,"story finished %d/%d"%[G.story,n_story])
	ok(G.ch2==n_ch2,"chapter 2+3 finished %d/%d"%[G.ch2,n_ch2])
	ok(G.ch4==n_ch4,"chapter 4 finished %d/%d"%[G.ch4,n_ch4])
	ok(G.ch5==n_ch5,"chapter 5 finished %d/%d"%[G.ch5,n_ch5])
	await frames(30)
	ok(not M.friend.get_node("Star").visible,"no more story star on the friend")
	print("money ",G.money," owned ",G.owned)
	var f:=0
	for l in log_lines: if l.begins_with("FAIL"): f+=1
	print("SUMMARY %d checks, %d failed"%[log_lines.size(),f])
	get_tree().quit()

func _title()->String:
	if G.story<M.missions.story_list().size(): return "story %d %s"%[G.story,M.missions.story_list()[G.story].t]
	if G.ch2<M.missions.ch2_list().size(): return "ch2 %d %s"%[G.ch2,M.missions.ch2_list()[G.ch2].t]
	if G.ch4<M.missions.ch4_list().size(): return "ch4 %d %s"%[G.ch4,M.missions.ch4_list()[G.ch4].t]
	return "ch5 %d %s"%[G.ch5,M.missions.ch5_list()[G.ch5].t]

func _skip():
	# skip the talk: a real tap on the skip button on even missions, the button signal otherwise
	if not M.in_dialog: return
	if tap_skip:
		var c:Vector2=M.skip_b.get_global_rect().get_center()
		var e:=InputEventScreenTouch.new();e.index=0;e.position=c;e.pressed=true;Input.parse_input_event(e);await frames(2)
		var e2:=InputEventScreenTouch.new();e2.index=0;e2.position=c;e2.pressed=false;Input.parse_input_event(e2);await frames(2)
		var m:=InputEventMouseButton.new();m.button_index=MOUSE_BUTTON_LEFT;m.position=c;m.global_position=c;m.pressed=true;Input.parse_input_event(m);await frames(1)
		var m2:=m.duplicate();m2.pressed=false;Input.parse_input_event(m2);await frames(2)
	var t:=0
	while M.in_dialog and t<5:
		M.skip_b.pressed.emit();await frames(2);t+=1

func _in_car():
	if M.player.car: return
	if M.my_car==null or not is_instance_valid(M.my_car): M._spawn_my_car()
	M.my_car.position=M.player.position+Vector3(2.5,0,0);M.player.position=M.my_car.position;M._act_car();await frames(2)

func _on_foot():
	if M.player.car:
		M.player.car.speed=0;M._act_car();await frames(2)
		if M.player.car:   # blocked exit (both sides solid): drop out by hand
			M.player.exit_car()

func _move(p:Vector3):
	var c:Vehicle=M.player.car
	if c:
		c.position=Vector3(p.x,p.y if c.m.type=="plane" else c.position.y,p.z);c.speed=0.0
		if c.m.type=="plane": c.pitch=0.0;c.roll=0.0;c.alt=p.y;c.thr_set=0.0
	M.player.position=p if not c else c.position

func _one_mission():
	var title:=_title();var t0:=Time.get_ticks_msec()
	await _on_foot()
	if M.interiors.inside!=null: M.interiors.leave(true)
	M._place_friend();await frames(2)
	M.player.position=M.friend.position+Vector3(1.6,0,0);await frames(4)
	var na:String=M.near_action
	if na not in ["talk","ch2","ch4","ch5"]:
		ok(false,title+": friend not interactable (near_action='%s')"%na);G.story+=0;await frames(5)
		# fall back: start it directly so the run can go on
		return await _force(title)
	M._action();await frames(4)
	if not M.in_dialog: ok(false,title+": no dialog");return
	await _skip();tap_skip=not tap_skip
	await frames(3)
	if not M.missions.active():
		ok(false,title+": mission did not start after skip (in_dialog=%s)"%M.in_dialog);return
	var kind:String=M.missions.cur.kind
	var before:=[G.story,G.ch2,G.ch4,G.ch5]
	var res:=await _solve()
	var after:=[G.story,G.ch2,G.ch4,G.ch5]
	# end-of-mission talk (if any): skip it too
	await frames(4)
	if M.in_dialog: await _skip()
	ok(res=="" and after!=before,"%s [%s] %s  (%.1fs)"%[title,kind,"done" if res=="" else res,(Time.get_ticks_msec()-t0)/1000.0])

func _force(title:String):
	var def:Dictionary
	if G.story<M.missions.story_list().size(): def=M.missions.story_list()[G.story];M.missions.start(def)
	elif G.ch2<M.missions.ch2_list().size(): def=M.missions.ch2_list()[G.ch2];def["ch2"]=G.ch2;M.missions.start(def,false)
	elif G.ch4<M.missions.ch4_list().size(): def=M.missions.ch4_list()[G.ch4];def["ch4"]=G.ch4;M.missions.start(def,false)
	else: def=M.missions.ch5_list()[G.ch5];def["ch5"]=G.ch5;M.missions.start(def,false)
	var r:=await _solve()
	await frames(4)
	if M.in_dialog: await _skip()
	ok(r=="",title+" (forced) "+r)

var fail_msg:=""
func _solve()->String:
	fail_msg=""
	var cb:=func(a,b): if str(a)=="المهمة فشلت": fail_msg=str(b)
	M.missions.message.connect(cb)
	var W=M.weapons;var MS=M.missions
	var f:=0;var last_i:=-1
	while MS.active() and f<4000 and fail_msg=="":
		f+=1;G.hp=100.0
		if M.in_dialog: await _skip()
		var cur:Dictionary=MS.cur;var k:String=cur.kind
		match k:
			"seq","race","flight":
				var pts:Array=cur.pts
				if int(cur.i)<pts.size():
					var pt:Dictionary=pts[cur.i]
					if k=="race" or k=="flight": await _in_car()
					var p:Vector2=pt.p;var tg:=Vector3(p.x,0,p.y)
					if k=="flight" and pt.has("p3"): tg=pt.p3
					_move(tg)
			"drift":
				await _in_car()
				if M.player.car: M.missions.on_bank(int(cur.need)+10)
			"chase":
				await _in_car()
				var cc:Vehicle=MS.chase_car
				if cc and is_instance_valid(cc):
					var fw:=Vector3(sin(cc.h),0,cos(cc.h))
					_move(cc.position-fw*4.0+Vector3(fw.z,0,-fw.x)*2.6)
			"collect":
				var tgt=null
				for it in MS.items:
					if (it as Node3D).visible: tgt=(it as Node3D).position;break
				if tgt==null and cur.has("after"): var a:Vector2=cur.after.p;tgt=Vector3(a.x,0,a.y)
				if tgt!=null: _move(Vector3(tgt.x,0,tgt.z))
			"combat":
				var at:Vector2=cur.at
				if M.player.car and not cur.st: _move(Vector3(at.x,0,at.y))
				else:
					if not cur.st: M.player.position=Vector3(at.x,0,at.y)
					elif f%6==0:
						for e in W.enemies:
							if not e.dead: W._dmg_en(e,999.0,Vector3.FORWARD);break
			"escape":
				await _in_car()
				# drive far from every police car (opposite side of the city)
				var far:=Vector3(-M.player.position.x*.0+(-City.HALF+40 if M.player.position.x>0 else City.HALF-40),0,City.rc(0)+City.ROAD*0.25)
				if f%20==1: _move(far)
			"range":
				for r in W.get("targets") if W.get("targets") else []: W._hit_target(r)
		await frames(1)
	M.missions.message.disconnect(cb)
	if fail_msg!="": return "FAILED: "+fail_msg
	if MS.active():
		var kk:=str(MS.cur.get("kind",""));var ii:=str(MS.cur.get("i",""))
		MS.fail("test timeout");return "TIMEOUT kind=%s i=%s"%[kk,ii]
	if false: return "TIMEOUT kind=%s i=%s"%[MS.cur.get("kind",""),str(MS.cur.get("i",""))]
	return ""
