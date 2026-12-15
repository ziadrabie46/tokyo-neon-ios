class_name Player extends Node3D
# The player on foot (walk/run/jump), entering and driving vehicles, and the follow camera.

var city:City
var model:Node3D
var ap:AnimationPlayer
var cam:Camera3D
var car:Vehicle=null
var vel:=Vector3.ZERO
var yaw:=0.0          # facing on foot
var cam_yaw:=PI       # camera orbit angles
var cam_pitch:=-.18
var cam_dist:=5.2
var cam_free_t:=0.0
var on_ground:=true
var anim:=""
var stamina:=1.0
var shake:=0.0
var model_id:="businessman"
var grav_k:=1.0       # online modifiers
var jump_k:=1.0
var spd_k:=1.0
var seat=null          # {x,z,h,y,ex,ez} while sitting
var aim:=false         # over-the-shoulder aim camera
var indoor:Callable    # room collision while inside a shop (set by main)
signal crashed(imp:float)
const RUN:=7.4
const WALK:=2.6

func setup(c:City,camera:Camera3D,mid:String):
	city=c;cam=camera;set_model(mid)

func set_model(mid:String):
	if model: model.queue_free()
	model_id=mid
	model=Chars.make(mid);add_child(model);ap=Chars.animate(model);anim="";_play("idle")

func _play(n:String,blend:=.2,spd:=1.0):
	if not ap or not ap.has_animation(n): return
	if anim!=n: ap.play(n,blend);anim=n
	ap.speed_scale=spd

func update(dt:float,IN:Dictionary):
	# camera input
	cam_yaw-=float(IN.cx)*.005;cam_pitch=clampf(cam_pitch-float(IN.cy)*.004,-1.1,.35)
	if absf(IN.cx)+absf(IN.cy)>0: cam_free_t=1.6
	cam_free_t-=dt
	if car: _drive(dt,IN)
	elif seat!=null: _sit(dt,IN)
	else: _walk(dt,IN)
	_camera(dt)

func _solid(x:float,z:float,r:float)->bool:
	if indoor.is_valid(): return indoor.call(x,z,r)
	return city.solid(x,z,r)

func sit(s:Dictionary):
	seat=s;vel=Vector3.ZERO;position=Vector3(s.x,s.y,s.z);yaw=s.h;model.rotation.y=yaw;_play("sit",.3)

func stand():
	if seat==null: return
	position=Vector3(seat.ex,city.ground_y(seat.ex,seat.ez) if not indoor.is_valid() else 0.0,seat.ez);seat=null;_play("idle",.3)

func _sit(_dt:float,IN:Dictionary):
	position=Vector3(seat.x,seat.y,seat.z);model.rotation.y=seat.h;_play("sit",.3)
	if Vector2(IN.mx,IN.my).length()>.5 or IN.jump_p: stand()

func _walk(dt:float,IN:Dictionary):
	var mv:=Vector2(IN.mx,IN.my)
	if mv.length()>1: mv=mv.normalized()
	# move relative to the camera
	var f:=Vector3(-sin(cam_yaw),0,-cos(cam_yaw));var r:=Vector3(-f.z,0,f.x)
	var wish:=(r*mv.x+f*mv.y)
	var running:bool=IN.run and mv.length()>.2 and stamina>.05 and not aim
	var spd:=(RUN if running else WALK*(.6+.4*mv.length()))*mv.length()*spd_k
	if running: stamina=maxf(0,stamina-dt*.08)
	else: stamina=minf(1,stamina+dt*.12)
	var tv:=wish.normalized()*spd if wish.length()>.05 else Vector3.ZERO
	var acc:=(24.0 if tv.length()>.1 else 34.0) if on_ground else 6.0
	vel.x=move_toward(vel.x,tv.x,dt*acc);vel.z=move_toward(vel.z,tv.z,dt*acc)
	if IN.jump_p and on_ground: vel.y=5.2*jump_k;on_ground=false;_play("jump",.1,1.3)
	vel.y-=18.0*dt*grav_k
	var nx:=position.x+vel.x*dt;var nz:=position.z+vel.z*dt
	if not _solid(nx,nz,.35): position.x=nx;position.z=nz
	elif not _solid(nx,position.z,.35): position.x=nx
	elif not _solid(position.x,nz,.35): position.z=nz
	var gy:=city.ground_y(position.x,position.z) if not indoor.is_valid() else 0.0
	position.y+=vel.y*dt
	if position.y<=gy: position.y=gy;vel.y=0;on_ground=true
	var hs:=Vector2(vel.x,vel.z).length()
	if aim: yaw=lerp_angle(yaw,cam_yaw+PI,minf(1,dt*18))
	elif hs>.3: yaw=lerp_angle(yaw,atan2(vel.x,vel.z),minf(1,dt*12))
	model.rotation.y=yaw
	if not on_ground: pass
	elif hs>4.5: _play("run",.2,hs/6.5)
	elif hs>.4: _play("walk",.2,hs/1.6)
	else: _play("idle",.3)

func enter(v:Vehicle):
	car=v;v.player_driven=true;v.ai={};v.parked=false;model.visible=false
	if v.m.type!="plane": v.set_headlights(G.is_night())
	cam_dist=v.L*1.4+3.0 if v.L<8 else v.L*1.15+3.5

func exit_car()->bool:
	if not car: return false
	var v:=car
	var side:=Vector3(cos(v.h),0,-sin(v.h))
	for s in [1.0,-1.0]:
		var p:Vector3=v.position+side*s*(v.W*.5+.9)
		if not _solid(p.x,p.z,.35):
			position=Vector3(p.x,city.ground_y(p.x,p.z),p.z);yaw=v.h;model.visible=true;v.player_driven=false;v.parked=true;car=null;cam_dist=5.2;vel=Vector3.ZERO;return true
	return false

func _drive(dt:float,IN:Dictionary):
	var wet:float=IN.get("wet",0.0)
	var imp:=car.drive(float(IN.gas)-float(IN.brake),float(-IN.steer),IN.hb,dt,wet)
	if imp>8: shake=minf(1,imp*.03);crashed.emit(imp)
	position=car.position;yaw=car.h

var look_ahead:=Vector3.ZERO
var cam_lock:=false   # dev/cinematics: leave the camera alone
var cam_mode:=0       # driving camera: 0 chase, 1 far chase, 2 hood
var look_back:=false  # hold to look behind
const CAM_NAMES:=["كاميرا قريبة","كاميرا بعيدة","كاميرا الكبوت"]
func _camera(dt:float):
	if cam_lock: return
	var target:Vector3;var dist:=cam_dist;var h:=1.7
	if car and cam_mode==2 and car.m.type!="plane" and not look_back:
		# hood camera: sits on the bonnet, looks where the car travels (a little into the slide)
		var fwv:=Vector3(sin(car.h),0,cos(car.h))
		var vyaw:=atan2(car.vx,car.vz) if Vector2(car.vx,car.vz).length()>4 else car.h
		cam_yaw=lerp_angle(cam_yaw,lerp_angle(car.h,vyaw,.35)+PI,minf(1,dt*8))
		cam_pitch=lerpf(cam_pitch,-.05,minf(1,dt*3))
		var hp:=car.position+fwv*car.L*.12+Vector3(0,.95+car.L*.05,0)
		var hdir:=Vector3(sin(cam_yaw)*cos(cam_pitch),-sin(cam_pitch),cos(cam_yaw)*cos(cam_pitch))
		cam.fov=lerpf(cam.fov,74.0+minf(16.0,absf(car.speed)*.28)+(10.0 if car.boosting else 0.0),minf(1,dt*3))
		if shake>0: hp+=Vector3(randf()-.5,randf()-.5,randf()-.5)*shake*.25;shake=maxf(0,shake-dt*2.5)
		cam.global_position=hp;cam.look_at(hp-hdir*8.0,Vector3.UP);return
	if car:
		# look a little ahead of the car at speed so corners open up
		var fw:=Vector3(sin(car.h),0,cos(car.h))
		look_ahead=look_ahead.lerp(fw*clampf(car.speed*.09,-1.5,3.5),minf(1,dt*3))
		target=car.position+Vector3(0,1.2,0)+look_ahead;h=1.9+car.L*.08
		# swing behind the car when not looking around
		if cam_free_t<=0:
			var want:=car.h+PI
			if look_back: want=car.h
			elif car.m.type!="plane" and Vector2(car.vx,car.vz).length()>5.0 and (car.drifting or absf(car.slip_ang)>.12):
				want=lerp_angle(car.h+PI,atan2(car.vx,car.vz)+PI,.5)       # the camera follows the slide
			cam_yaw=lerp_angle(cam_yaw,want,minf(1,dt*(2.6 if absf(car.speed)>3 else .6)*(3.0 if look_back else 1.0)))
			cam_pitch=lerpf(cam_pitch,-.16,minf(1,dt*2))
		dist=cam_dist*(1.28 if cam_mode==1 else 1.0)+minf(3.0,absf(car.speed)*.05)
		cam.fov=lerpf(cam.fov,66.0+minf(16.0,absf(car.speed)*.3)+(12.0 if car.boosting else 0.0),minf(1,dt*3))
	else:
		target=position+Vector3(0,1.55,0);cam.fov=lerpf(cam.fov,64.0 if not aim else 52.0,minf(1,dt*6))
		if aim:
			var rr:=Vector3(cos(cam_yaw),0,-sin(cam_yaw));target+=rr*-.55+Vector3(0,.1,0);dist=2.3
		elif indoor.is_valid(): dist=minf(dist,3.6)
		if seat!=null: target=position+Vector3(0,1.1,0)
		if not aim and cam_free_t<=0 and Vector2(vel.x,vel.z).length()>1:
			cam_yaw=lerp_angle(cam_yaw,yaw+PI,minf(1,dt*.9))
	var dir:=Vector3(sin(cam_yaw)*cos(cam_pitch),-sin(cam_pitch),cos(cam_yaw)*cos(cam_pitch))
	# pull the camera in front of walls (walk the ray against building footprints)
	var d:=dist;var k:=0.6
	while k<dist:
		var p:=target+dir*k
		if p.y<.4: d=k;break
		if _hit(p) or (indoor.is_valid() and (indoor.call(p.x,p.z,.25) or p.y>2.9)): d=maxf(.8,k-.4);break
		k+=.5
	var pos:=target+dir*d
	if pos.y<.5: pos.y=.5
	if shake>0:
		pos+=Vector3(randf()-.5,randf()-.5,randf()-.5)*shake*.4;shake=maxf(0,shake-dt*2.5)
	cam.global_position=cam.global_position.lerp(pos,minf(1,dt*14)) if cam.global_position.distance_to(pos)<20 else pos
	cam.look_at(target,Vector3.UP)

func _hit(p:Vector3)->bool:
	var bx:=int(floor((p.x+City.HALF)/City.PITCH));var bz:=int(floor((p.z+City.HALF)/City.PITCH))
	var L=city.obs.get("%d,%d"%[bx,bz])
	if L==null: return false
	for o in L:
		if p.x>o[0] and p.x<o[1] and p.z>o[2] and p.z<o[3]: return true
	return false
