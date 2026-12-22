class_name SkyCycle extends Node3D
# Day/night cycle, weather and the post-processing look (glow, fog, tonemap).

var env:Environment
var sun:DirectionalLight3D
var moon:DirectionalLight3D
var skym:ProceduralSkyMaterial
var we:WorldEnvironment
var rain:GPUParticles3D
var rain_amt:=0.0
var weather:="clear"
var wx_t:=0.0
var city:City
var lamp_lights:=[]
signal thunder
var flash:=0.0          # lightning flash 0..1 (decays fast)
var bolt_t:=6.0         # seconds to the next strike in a storm
var bolt_n:=0           # strikes left in the current burst (flicker)
var thunder_t:=-1.0     # delay between the flash and the rumble

const WX:={"clear":{"name":"صافي","cloud":.12,"rain":0.0,"fog":0.0},"cloudy":{"name":"غيوم","cloud":.7,"rain":0.0,"fog":.0005},"rain":{"name":"مطر","cloud":.9,"rain":1.0,"fog":.0012},"storm":{"name":"عاصفة","cloud":1.0,"rain":1.0,"fog":.0024}}

func setup(quality:String,c:City):
	city=c
	we=WorldEnvironment.new();env=Environment.new();we.environment=env;add_child(we)
	var sky:=Sky.new();skym=ProceduralSkyMaterial.new();sky.sky_material=skym;env.sky=sky;env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_sky_contribution=.45;env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_AGX;env.tonemap_exposure=1.05;env.tonemap_white=8.0
	env.adjustment_enabled=true;env.adjustment_contrast=1.07;env.adjustment_saturation=1.14;env.adjustment_brightness=1.0
	env.glow_enabled=true;env.glow_intensity=.9;env.glow_strength=1.05;env.glow_bloom=.06;env.glow_hdr_threshold=1.05;env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0,0.0);env.set_glow_level(1,1.0);env.set_glow_level(2,1.0);env.set_glow_level(3,.8);env.set_glow_level(4,.5);env.set_glow_level(5,.3)
	env.fog_enabled=true;env.fog_mode=Environment.FOG_MODE_EXPONENTIAL;env.fog_density=.0018;env.fog_sky_affect=.35;env.fog_aerial_perspective=.4
	env.adjustment_enabled=true;env.adjustment_saturation=1.12;env.adjustment_contrast=1.06
	if quality=="high":
		env.ssao_enabled=true;env.ssao_radius=1.4;env.ssao_intensity=1.6
		env.ssr_enabled=true;env.ssr_max_steps=48;env.ssr_fade_in=.15;env.ssr_fade_out=2.0
		env.ssil_enabled=false
	sun=DirectionalLight3D.new();sun.shadow_enabled=quality!="low";sun.directional_shadow_max_distance=160.0 if quality=="high" else 90.0
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality=="high" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur=1.2;add_child(sun)
	moon=DirectionalLight3D.new();moon.light_color=Color("#7a8cff");moon.light_energy=.25;moon.rotation_degrees=Vector3(-50,140,0);add_child(moon)
	# pool of real lights following the camera (street lamps)
	var n:int={"high":10,"mid":5,"low":2}.get(quality,4)
	for i in n:
		var l:=OmniLight3D.new();l.light_color=Color("#ffb870");l.light_energy=2.2;l.omni_range=22.0;l.omni_attenuation=1.3;l.shadow_enabled=false;add_child(l);lamp_lights.append(l)
	_rain(quality)

func _rain(quality:String):
	rain=GPUParticles3D.new();rain.amount={"high":5000,"mid":2500,"low":900}.get(quality,2500);rain.lifetime=.9;rain.visibility_aabb=AABB(Vector3(-40,-20,-40),Vector3(80,40,80))
	var pm:=ParticleProcessMaterial.new();pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX;pm.emission_box_extents=Vector3(35,1,35)
	pm.direction=Vector3(0.08,-1,0);pm.spread=2.0;pm.initial_velocity_min=34;pm.initial_velocity_max=40;pm.gravity=Vector3(0,-9.8,0)
	rain.process_material=pm
	var qm:=QuadMesh.new();qm.size=Vector2(.03,.9)
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(.75,.82,1,.35);m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.billboard_mode=BaseMaterial3D.BILLBOARD_FIXED_Y;m.billboard_keep_scale=true
	qm.material=m;rain.draw_pass_1=qm;rain.emitting=false;add_child(rain)

var inside:=false
func set_inside(v:bool):
	inside=v

func set_weather(k:String):
	weather=k
	if k=="storm": bolt_t=minf(bolt_t,3.0)

# one lightning strike: a double flicker, then thunder a moment later (sound travels slower than light)
func strike():
	flash=1.0;bolt_n=1;thunder_t=randf_range(.5,2.0)

func update(dt:float,cam:Camera3D):
	var h:=G.minute/60.0
	# sun path: rises 6:00, sets 18:30
	var t:=(h-6.0)/12.5
	var el:=sin(clampf(t,0,1)*PI)*68.0
	var day:=clampf(sin(clampf(t,-.08,1.08)*PI)*1.6+.05,0,1)
	if t<0 or t>1: el=-10
	sun.rotation_degrees=Vector3(-maxf(el,4),lerpf(-70,110,clampf(t,0,1)),0)
	var w:Dictionary=WX[weather]
	rain_amt=move_toward(rain_amt,w.rain,dt*.2)
	var cloud:float=w.cloud
	sun.light_energy=lerpf(0,1.6,day)*(1.0-cloud*.55)
	sun.light_color=Color("#ffd9a8").lerp(Color("#fff4e8"),clampf(el/40.0,0,1))
	moon.light_energy=lerpf(.3,0,day)
	if inside: sun.light_energy=0;moon.light_energy=0
	var night:=1.0-day
	# sky colours
	var dusk:=clampf(1.0-absf(el-6)/14.0,0,1)*day
	skym.sky_top_color=Color("#1e4fa0").lerp(Color("#0a0618"),night).lerp(Color("#3a3a48"),cloud*.6*day)
	skym.sky_horizon_color=Color("#9cc4ea").lerp(Color("#2a1640"),night).lerp(Color("#ff8a5a"),dusk*.7).lerp(Color("#6a6a78"),cloud*.5*day)
	skym.ground_horizon_color=skym.sky_horizon_color;skym.ground_bottom_color=Color("#1a1420")
	skym.sun_angle_max=30;skym.sky_energy_multiplier=lerpf(.35,1.0,day)
	env.ambient_light_color=Color("#4a4470").lerp(Color("#9ab0d8"),day).lerp(Color("#ffb08a"),dusk*.3)
	env.ambient_light_energy=lerpf(.62,1.05,day)
	env.fog_light_color=Color("#8aa0c0").lerp(Color("#2a1640"),night).lerp(Color("#ff9a6a"),dusk*.4)
	env.fog_density=.0012+float(w.fog)+rain_amt*.0025+night*.0008
	# storm: lightning flashes light the whole city for a blink, thunder follows
	if weather=="storm" and not inside:
		bolt_t-=dt
		if bolt_t<=0.0: strike();bolt_t=randf_range(5.0,12.0)
	if flash>0.0:
		var f0:=flash;flash=maxf(0.0,flash-dt*3.6)
		if bolt_n>0 and f0>.45 and flash<=.45: flash=.9;bolt_n-=1   # the second flicker
	if thunder_t>=0.0:
		thunder_t-=dt
		if thunder_t<0.0: thunder.emit()
	skym.sky_energy_multiplier+=flash*3.0
	env.ambient_light_energy+=flash*2.2
	env.glow_intensity=lerpf(.45,1.0,night)
	env.tonemap_exposure=lerpf(1.35,1.15,day)+flash*.9
	if city: city.set_night(night)
	rain.amount_ratio=1.0 if weather=="storm" else .55
	rain.emitting=rain_amt>.1 and not inside
	if inside: env.ambient_light_color=Color("#c8c0b8");env.ambient_light_energy=.55;env.fog_density=0.0
	if cam:
		rain.global_position=cam.global_position+Vector3(0,14,0)-cam.global_basis.z*12
		# street lamp lights near the camera at night
		var on:=night>.3
		if on:
			var cp:=cam.global_position
			var best:=[]
			for p in city.lamps:
				var d:float=(p.x-cp.x)*(p.x-cp.x)+(p.z-cp.z)*(p.z-cp.z)
				if d<4900: best.append([d,p])
			best.sort_custom(func(a,b): return a[0]<b[0])
			for i in lamp_lights.size():
				var l:OmniLight3D=lamp_lights[i]
				if i<best.size(): l.visible=true;l.global_position=best[i][1]-Vector3(0,.4,0)
				else: l.visible=false
		else:
			for l in lamp_lights: l.visible=false
	# wet roads when it rains
	for k in ["road","side"]:
		var n:=city.get_node_or_null(k) as MeshInstance3D
		if n: (n.material_override as StandardMaterial3D).roughness=lerpf(lerpf(.8,.5,night),.18,rain_amt)
