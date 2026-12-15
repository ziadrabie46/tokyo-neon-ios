extends Node
# dev: pure driving-physics test (fixed 1/60 s, no rendering needed): gears, braking, understeer vs power-oversteer, handbrake drift, drift score.
var city:City
func mk(k:String)->Vehicle:
	var v:=Vehicle.new();add_child(v);v.setup(k,city);v.player_driven=true;v.position=Vector3(0,0,0);v.h=0;return v
func run(v:Vehicle,thr:float,st:float,hb:bool,secs:float):
	for i in int(secs*60): v.drive(thr,st,hb,1.0/60.0,0.0)
func line(tag:String,v:Vehicle):
	print("%-14s v=%5.1f gear=%d rpm=%.2f ang=%5.1f loose=%.2f drifting=%s pts=%d x%.1f hdg=%.0f"%[tag,v.speed,v.gear,v.rpm,rad_to_deg(v.slip_ang),v.loose,v.drifting,int(v.drift_pts),v.drift_mult,rad_to_deg(v.h)])
func _ready():
	city=City.new();add_child(city)
	var bad:=0
	for k in ["kiri","phoenix","hazer","truck","caferacer"]:
		var v:=mk(k)
		var g_seen:={}
		for i in 60*14:
			v.drive(1.0,0.0,false,1.0/60.0,0.0);g_seen[v.gear]=true
			if i==60*3: line(k+" 3s",v)
		line(k+" 14s",v)
		var top:float=float(v.m.max)
		if v.speed<top*.72: print("FAIL top speed ",k,v.speed,top);bad+=1
		if k!="caferacer" and g_seen.size()<4: print("FAIL gears ",k,g_seen.keys());bad+=1
		var x0:=v.position.z
		run(v,-1.0,0.0,false,6.0);line(k+" brake6s",v)
		if v.speed>.5: print("INFO still moving after 6s braking")
		# braking distance
		v.queue_free()
	# cornering at 25 m/s, full steer, with and without power: peak slide angle + whether the car holds together
	for k in ["kiri","phoenix","hazer"]:
		for thr in [0.0,1.0]:
			var v:=mk(k);v.vz=25.0;v.speed=25.0;var pk:=0.0
			for i in 90:
				v.drive(thr,1.0,false,1.0/60.0,0.0);pk=maxf(pk,absf(rad_to_deg(v.slip_ang)))
			line("%s thr%.0f turn"%[k,thr],v);print("   peak slide ",snappedf(pk,.1),"deg")
			if k=="phoenix" and thr==1.0 and pk<12: print("FAIL phoenix should slide under power in a tight turn");bad+=1
			if k=="kiri" and pk>20: print("FAIL kiri should push wide, not slide");bad+=1
			if thr==0.0 and pk>12: print("FAIL coasting turn should grip ",k);bad+=1
		# lift + straighten: the assist must catch the slide
		var r:=mk(k);r.vz=25.0;r.speed=25.0
		run(r,1.0,1.0,false,1.0);run(r,1.0,0.0,false,3.0);line(k+" recover",r)
		if absf(rad_to_deg(r.slip_ang))>6: print("FAIL slide not recovering ",k);bad+=1
	# handbrake drift: points build and get banked
	var d:=mk("phoenix");d.vz=28.0;d.speed=28.0;d.h=0.0
	var peak_pts:=0.0;var peak_ang:=0.0
	for i in 42: d.drive(1.0,1.0,true,1.0/60.0,0.0)
	for i in 108:
		d.drive(.8,.5,false,1.0/60.0,0.0);peak_pts=maxf(peak_pts,d.drift_pts);peak_ang=maxf(peak_ang,absf(rad_to_deg(d.slip_ang)))
	line("hb drift live",d)
	for i in 240: d.drive(.2,0.0,false,1.0/60.0,0.0);peak_pts=maxf(peak_pts,d.drift_pts)
	line("hb after",d)
	print("drift peak angle ",snappedf(peak_ang,.1)," pts ",int(peak_pts)," banked ",int(d.last_drift))
	if peak_pts<80 and d.last_drift<80: print("FAIL drift should score");bad+=1
	# bike never slides
	var b:=mk("caferacer");b.vz=20;b.speed=20;run(b,1.0,1.0,true,1.0);if b.loose!=0: print("FAIL bike loose");bad+=1
	# NaN guard
	for k in Vehicle.CFG.keys():
		if Vehicle.CFG[k].type!="car": continue
		var v:=mk(k);run(v,1.0,1.0,true,4.0);run(v,-1.0,-1.0,false,4.0)
		if is_nan(v.position.x) or is_nan(v.h) or absf(v.speed)>200: print("FAIL nan/runaway ",k);bad+=1
		v.queue_free()
	print("PHYS SUMMARY bad=",bad)
	get_tree().quit()
