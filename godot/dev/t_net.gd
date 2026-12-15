extends Node
# headless two-process online test (run with dev/t_net.sh): TN_ROLE=host|join against a local relay.
var M
var bad:=0
var role:=""
var last_status:=""
func frames(k:int):
	for i in k: await get_tree().process_frame
func ok(c:bool,what:String):
	print(("PASS " if c else "FAIL ")+role+": "+what)
	if not c: bad+=1
func until(cond:Callable,secs:float)->bool:
	var t0:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t0<secs*1000.0:
		if cond.call(): return true
		await get_tree().process_frame
		autoplay()
	return cond.call()
var cp_t:=0.0
func autoplay():
	var O:Online=M.online
	if not O.active or O.ph!="run" or not O.in_act: return
	if str(O.A.get("eng",""))!="race": return
	var now:=Time.get_ticks_msec()/1000.0
	if now-cp_t<.32: return
	cp_t=now
	var rt:Array=O.A.p.rt;var cnt:=rt.size()-1
	var pg:=int((O.S.get("ex",{}).get("pg",{}) as Dictionary).get(str(O.my_id),0))
	var total:=int(O.S.get("ex",{}).get("total",cnt))
	if pg>=total: return
	var n:Vector2i=rt[(pg%cnt)+1]
	var c:Vehicle=M.player.car
	if c==null: return
	c.position=Vector3(City.rc(n.x),0,City.rc(n.y));c.speed=12.0;c.vx=sin(c.h)*12.0;c.vz=cos(c.h)*12.0;M.player.position=c.position

func _ready():
	role=OS.get_environment("TN_ROLE")
	G.minute=12*60;G.story=99;G.ch2=99;G.ch4=99;G.ch5=99;G.money=50000;G.hp=100;G.ver=99;G.daily="x";G.reset_v3()
	G.owned=["kiri"];G.settings.car="kiri";G.settings["relay"]=OS.get_environment("TN_RELAY")
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(10)
	M.online.status.connect(func(t,_g): last_status=t)
	var O:Online=M.online
	if role=="host": await run_host(O)
	else: await run_join(O)
	print("NET SUMMARY %s bad=%d"%[role,bad])
	get_tree().quit(1 if bad>0 else 0)

func run_host(O:Online):
	O.host_server("TstSrv","pw",8,"Hosty")
	ok(await until(func(): return O.active and O.is_host,15),"server created (%s)"%last_status)
	ok(O.net.in_room and O.my_id==1,"host id 1")
	ok(await until(func(): return O.net.players.size()>=2,90),"a player joined")
	var cid:=0
	for id in O.net.players: if int(id)!=O.my_id: cid=int(id)
	ok(await until(func(): return O.peers.has(cid),15),"peer avatar created for the joiner")
	ok(await until(func(): return str(O.info.get(cid,{}).get("m",""))!="",15),"joiner's look received")
	# ---- race
	var race:Dictionary=OCat.by_cat("race")[0]
	ok(O.start_activity(str(race.id),[]),"start race '%s'"%race.n)
	ok(await until(func(): return O.ph=="count" and O.in_act,10),"countdown started, in_act")
	await frames(3)
	ok(O.frozen,"frozen during the countdown")
	ok(await until(func(): return O.ph=="run",15),"race running")
	var m0:int=G.money
	ok(await until(func(): return O.ph=="end",180),"race ended")
	ok(O.last_res.has("rk") and (O.last_res.rk as Array).size()==2,"results for both players")
	ok(G.money>m0,"reward paid ¥%d"%(G.money-m0))
	ok(await until(func(): return O.ph=="idle",40),"back to idle")
	# ---- gunfight
	var dm:Dictionary=OCat.by_cat("dm")[0]
	ok(O.start_activity(str(dm.id),[]),"start dm '%s'"%dm.n)
	ok(await until(func(): return O.ph=="run",20),"dm running")
	await frames(30)
	ok(not M.weapons.dead and G.wp.own.size()>0,"loadout given")
	var pr:Dictionary=O.peers[cid]
	var tp:Vector3=pr.pos
	var me:Vector3=tp+Vector3(8,0,0)
	if M.player.car: M.player.car.position=me;M.player.position=me
	else: M.player.position=me
	await frames(20)
	var o:=Vector3(M.player.position.x,1.5,M.player.position.z)
	var tgt:Vector3=(O.peers[cid].pos as Vector3)+Vector3(0,1.0,0)
	var d:=(tgt-o).normalized()
	var h=O.trace(o,d,300.0,0.0,1e9)
	ok(h!=null and str(h.kind)=="rp" and int(h.o)==cid,"raycast finds the remote player: %s"%str(h))
	if h!=null:
		var hp0:=O.H
		for i in 16:
			if int(hp0.pl[cid].deaths)>=1: break
			O.hit_remote(h,60.0,"pistol");await frames(8)
	var hp:=O.H
	ok(await until(func(): return int(hp.pl[cid].deaths)>=1,15),"victim reported death to the referee")
	ok(int(hp.pl[O.my_id].kills)>=1,"killer credited")
	O.stop_activity()
	ok(await until(func(): return O.ph=="idle",10),"activity stopped")
	# ---- chat
	ok(await until(func(): return O.chat_log.size()>0,40),"chat from the joiner received")
	O.send_chat("hello from host")
	await get_tree().create_timer(3.0).timeout
	print("host bytes in/out ",O.net.bytes_in," ",O.net.bytes_out)
	O.leave("test over",true)
	await frames(5)
	ok(not O.active,"left cleanly; world restored")

func run_join(O:Online):
	await get_tree().create_timer(2.0).timeout
	var t0:=Time.get_ticks_msec()
	# wrong password first (the server may not exist yet: retry on 'nf')
	var tried_bad:=false
	while Time.get_ticks_msec()-t0<90000:
		O.join_server("TstSrv","wrong","Clienty");last_status=""
		await until(func(): return last_status!="" or O.active,6)
		if last_status.contains("كلمة السر"): tried_bad=true;break
		if O.active: break
		await get_tree().create_timer(1.5).timeout
	ok(tried_bad,"wrong password refused (%s)"%last_status)
	O.net.close();await frames(5)
	O.join_server("TstSrv","pw","Clienty")
	ok(await until(func(): return O.active and not O.is_host,15),"joined with the right password (%s)"%last_status)
	ok(O.net.host_id==1 and O.my_id>1,"ids: me %d host %d"%[O.my_id,O.net.host_id])
	ok(await until(func(): return O.peers.has(1),15),"host avatar visible")
	ok(await until(func(): return O.ph=="count",120),"saw the race start")
	ok(O.in_act,"I take part")
	ok(await until(func(): return O.ph=="run",15),"race running")
	ok(await until(func(): return O.ph=="end",180),"race ended")
	ok(await until(func(): return O.ph=="idle",40),"back to idle")
	ok(await until(func(): return O.ph=="run" and str(O.A.get("eng",""))=="dm",60),"dm running")
	ok(await until(func(): return M.weapons.dead or G.hp<100.0,30),"I got shot")
	ok(await until(func(): return not M.weapons.dead,20),"respawned")
	O.send_chat("hello from join")
	ok(await until(func(): return O.chat_log.size()>=1,20),"my chat shown")
	ok(await until(func(): return not O.active,60),"server closed -> back to menu (%s)"%last_status)
