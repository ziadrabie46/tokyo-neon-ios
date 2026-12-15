extends Node
# screenshots of the touch UI in every context. run with TN_TOUCH=1 TN_CSSH=390 at 844x390
var M
var n:=0
func frames(k:int):
	for i in k: await get_tree().process_frame
func shot(nm:String):
	await frames(4)
	get_viewport().get_texture().get_image().save_png("/tmp/tu_%02d_%s.png"%[n,nm]);n+=1;print("shot ",nm)
func tap(pos:Vector2,idx:=1):
	var e:=InputEventScreenTouch.new();e.index=idx;e.position=pos;e.pressed=true;M.touch_ui.handle(e)
func lift(idx:=1):
	var e:=InputEventScreenTouch.new();e.index=idx;e.pressed=false;M.touch_ui.handle(e)
func drag(pos:Vector2,idx:=1):
	var e:=InputEventScreenDrag.new();e.index=idx;e.position=pos;M.touch_ui.handle(e)
func btn(id:String)->Dictionary:
	for B in M.touch_ui.bs:
		if B.id==id: return B
	return {}

func _ready():
	G.minute=12*60;G.story=11;G.ch2=10;G.ch4=0;G.money=900000;G.hp=100;G.ver=99;G.daily="x";G.reset_v3()
	G.owned=["kiri","hazer"];G.settings.car="hazer";G.tune["hazer"]={"nitro":true}
	M=load("res://main.tscn").instantiate();add_child(M)
	while M.menu==null: await get_tree().process_frame
	M._play();await frames(20)
	print("touch=",M.touch," ui=",M.touch_ui!=null," vs=",get_viewport().get_visible_rect().size)
	await shot("foot")
	M.weapons.give("pistol");M.weapons.give("smg");await frames(10)
	M.IN.jump_p=false
	await shot("foot_gun")
	var f:=btn("fire");tap(f.c,3);await frames(3);await shot("fire_pressed")
	print("fire held=",M.tbtn.get("fire"));lift(3);await frames(2)
	print("fire released=",M.tbtn.get("fire"))
	var a:=btn("aim");tap(a.c,4);lift(4);await frames(3)
	print("aim_toggle=",M.aim_toggle);await shot("aim_on")
	tap(a.c,4);lift(4)
	# car, wheel
	M._spawn_my_car();M.player.enter(M.my_car);await frames(10)
	print("ctx=",M.touch_ui.ctx)
	await shot("car_wheel")
	var wc:Vector2=M.touch_ui.wc
	tap(wc+Vector2(0,-70),5);await frames(1)
	drag(wc+Vector2(70,0),5);await frames(2)
	print("steer(right turn)=",M.touch_ui.steer," IN.steer=",M.IN.steer)
	await shot("car_wheel_right")
	lift(5);await frames(30)
	print("steer after release=",M.touch_ui.steer)
	var g:=btn("gas");tap(g.c,6);await frames(30);print("gas=",M.IN.gas," speed=",M.player.car.speed);await shot("car_gas")
	var h:=btn("hb");drag(h.c,6);await frames(3);print("hb=",M.tbtn.get("hb")," gas=",M.tbtn.get("gas"));await shot("car_hb");lift(6)
	G.settings.tsteer="arrows";M.touch_ui.reload_settings();await frames(4)
	var sr:=btn("sr");tap(sr.c,7);await frames(20);print("arrows steer=",M.touch_ui.steer);await shot("car_arrows");lift(7)
	G.settings.tsteer="stick";M.touch_ui.reload_settings();await frames(4)
	tap(Vector2(150,300),8);drag(Vector2(190,280),8);await frames(3);print("stick joy_id=",M.joy_id," vec=",M.joy_vec);await shot("car_stick");lift(8)
	G.settings.tsteer="wheel";G.settings.tsize=125;M.touch_ui.reload_settings();await frames(4);await shot("car_big")
	G.settings.tsize=100;M.touch_ui.reload_settings()
	# plane
	M.player.exit_car();await frames(4)
	var pl:Vehicle=Vehicle.new();M.world.add_child(pl);pl.setup("plane",M.city);M.cars.append(pl)
	pl.position=M.player.position+Vector3(0,0,0);M.player.enter(pl);await frames(10)
	print("ctx=",M.touch_ui.ctx);await shot("plane")
	var pu:=btn("pu");tap(pu.c,9);await frames(3);print("pitch=",M.IN.pitch);lift(9)
	print("TOUCH TEST DONE");get_tree().quit()
