class_name Peds extends Node3D
# Pedestrians walking around the sidewalk ring of the blocks near the player.

var city:City
var list:=[]
var count:=30

func setup(c:City,n:int):
	city=c;count=n
	for i in n:
		var id:String=Chars.PEDS[i%Chars.PEDS.size()]
		var m:=Chars.make(id,Chars.HEIGHT.get(id,1.75)*randf_range(.94,1.05));add_child(m);Chars.vrange(m,90.0)
		var ap:=Chars.animate(m)
		var p:={"m":m,"ap":ap,"b":null,"t":0.0,"dir":1.0,"spd":randf_range(1.1,1.5),"down":0.0,"off":randf_range(-1.6,-.6),"idle":0.0,"fear":0.0}
		list.append(p)

func _place(p:Dictionary,near:Vector3):
	# pick a block near `near`
	var best:=[]
	for b in city.blocks:
		var d:=Vector2(b.cx-near.x,b.cz-near.z).length()
		if d<200 and b.d!="park": best.append(b)
	if best.is_empty(): best=city.blocks
	p.b=best[randi()%best.size()];p.t=randf()*4.0;p.dir=1.0 if randf()<.5 else -1.0;p.down=0.0
	(p.m as Node3D).rotation=Vector3.ZERO;(p.m as Node3D).visible=true
	(p.ap as AnimationPlayer).play("walk");(p.ap as AnimationPlayer).seek(randf()*1.0,true)

# position on the ring around a block: t in [0,4) goes around the 4 sides
func _ring(b:Dictionary,t:float,off:float)->Array:
	var o:float=City.HL+off;var s:=int(floor(fposmod(t,4.0)));var f:=fposmod(t,1.0)*2.0-1.0
	var x:float;var z:float;var dx:=0.0;var dz:=0.0
	match s:
		0: x=b.cx+f*o;z=b.cz-o;dx=1
		1: x=b.cx+o;z=b.cz+f*o;dz=1
		2: x=b.cx-f*o;z=b.cz+o;dx=-1
		_: x=b.cx-o;z=b.cz-f*o;dz=-1
	return [Vector3(x,.18,z),Vector2(dx,dz)]

func update(dt:float,pl:Vector3,cars:Array)->int:
	var hits:=0
	for p in list:
		var m:Node3D=p.m
		if p.b==null or Vector2(m.position.x-pl.x,m.position.z-pl.z).length()>230: _place(p,pl);continue
		if p.down>0:
			p.down-=dt
			if p.down<=0: _place(p,pl)
			continue
		var b:Dictionary=p.b
		var len:float=City.HL*2
		var flee:=false
		for c in cars:
			var v:Vehicle=c
			if absf(v.speed)<5: continue
			var d:=Vector2(v.position.x-m.position.x,v.position.z-m.position.z).length()
			if d<1.5:
				# knocked over
				p.down=6.0;m.rotation.x=-PI/2*.95;m.position.y=.3;(p.ap as AnimationPlayer).pause();hits+=1;break
			if d<9: flee=true
		if p.down>0: continue
		if p.fear>0: p.fear-=dt;flee=true;p.idle=0.0
		var spd:float=p.spd*(2.6 if flee else 1.0)
		if p.idle>0:
			p.idle-=dt;(p.ap as AnimationPlayer).play("idle",.3);continue
		if randf()<dt*.01: p.idle=randf_range(2,6)
		p.t+=p.dir*spd*dt/len
		var r:=_ring(b,p.t,p.off)
		m.position=r[0];var dv:Vector2=r[1]*p.dir
		m.rotation.y=lerp_angle(m.rotation.y,atan2(dv.x,dv.y),minf(1,dt*8))
		var ap:AnimationPlayer=p.ap
		if flee: ap.play("run",.2);ap.speed_scale=1.2
		else: ap.play("walk",.3);ap.speed_scale=spd/1.3
		m.visible=Vector2(m.position.x-pl.x,m.position.z-pl.z).length()<140
	return hits

# shot / punched: falls over and stays down a while, then a new person spawns elsewhere
func kill(p:Dictionary,d:Vector3):
	if p.down>0: return
	var m:Node3D=p.m
	p.down=12.0;m.rotation=Vector3(-PI/2*.95,atan2(-d.x,-d.z),0);m.position+=Vector3(d.x,0,d.z)*.4;m.position.y=.22;(p.ap as AnimationPlayer).pause()

# gunfire: everyone near runs away (direction picked by the ring walk)
func panic(at:Vector3,r:float):
	for p in list:
		var m:Node3D=p.m
		if p.down>0: continue
		var v:=m.position-at;v.y=0
		if v.length()<r:
			p.fear=randf_range(5,9)
			# run away from the shot along the ring
			var dv:Array=_ring(p.b,p.t,p.off) if p.b!=null else [Vector3.ZERO,Vector2.ZERO]
			var dd:Vector2=dv[1]
			p.dir=1.0 if dd.dot(Vector2(v.x,v.z))>=0 else -1.0

func near_count(at:Vector3,r:float)->int:
	var n:=0
	for p in list:
		if p.down<=0 and (p.m as Node3D).visible and ((p.m as Node3D).position-at).length()<r: n+=1
	return n
