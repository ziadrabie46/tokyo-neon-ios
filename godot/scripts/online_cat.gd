class_name OCat
# Online activity catalog (132 ready-made activities built from 16 engines) and the 27 game modifiers ("مودات").
# An activity = {id, cat, eng, n, d, min, t (time limit, s), p (engine params), mods (default modifiers)}.

const CATS:={"race":"سباقات","gates":"رادار وسرعة","drift":"درفت","chase":"مطاردة","tag":"قطة وفار","hide":"استغماية","dm":"ضرب نار","team":"فرق","gun":"سلاح بالدور","surv":"آخر واحد","koth":"ملك التلة","ctf":"الأعلام","collect":"غنايم","derby":"تصادم","deliv":"توصيل","free":"فسحة"}
const CAT_ORDER:=["race","gates","drift","chase","tag","hide","dm","team","gun","surv","koth","ctf","collect","derby","deliv","free"]

const MODS:=[
	{"id":"moon","n":"جاذبية القمر","d":"بتنط عالي وبتعوم في الهوا"},
	{"id":"jump","n":"قفزة خارقة","d":"نطّتك ضعف المعتاد"},
	{"id":"fast","n":"سرعة خارقة","d":"الجري والعربيات أسرع"},
	{"id":"nitro","n":"نيترو مفتوح","d":"النيترو مبيخلصش"},
	{"id":"ohk","n":"ضربة واحدة","d":"أي إصابة بتموّت"},
	{"id":"tank","n":"دبابة","d":"الضرر عليك بيقل للتلت"},
	{"id":"giant","n":"عمالقة","d":"كل اللاعبين كبار"},
	{"id":"mini","n":"أقزام","d":"كل اللاعبين صغيرين"},
	{"id":"ice","n":"أرض زلقة","d":"العربيات بتنزلق كأنها على تلج"},
	{"id":"ram","n":"تصادم عنيف","d":"خبطة العربيات بتوجع ٣ أضعاف"},
	{"id":"night","n":"ليل دايمًا","d":"الساعة فاضلة على ١١ بالليل"},
	{"id":"rain","n":"مطر","d":"جو ممطر والأرض مبلولة"},
	{"id":"ghost","n":"أشباح","d":"اللاعبين شبه شفافين"},
	{"id":"regen","n":"تجديد صحة","d":"صحتك بترجع بسرعة"},
	{"id":"pist","n":"مسدسات بس","d":"كل واحد معاه مسدسين"},
	{"id":"smg","n":"رشاشات بس","d":"رشاش صغير للكل"},
	{"id":"shot","n":"شوتجن بس","d":"شوتجن للكل"},
	{"id":"melee","n":"سلاح أبيض بس","d":"مضرب وسكينة بس"},
	{"id":"ammo","n":"ذخيرة لا نهائية","d":"مفيش تعبئة"},
	{"id":"hs","n":"هيدشوت بس","d":"الضرب في الجسم بيوجع قليل"},
	{"id":"fragile","n":"عربيات هشة","d":"العربيات بتتكسر بسهولة"},
	{"id":"armor","n":"عربيات مصفحة","d":"العربيات بتستحمل"},
	{"id":"x2","n":"نقط مضاعفة","d":"كل النقط والجوايز ×٢"},
	{"id":"short","n":"وقت قصير","d":"الوقت نص المعتاد"},
	{"id":"radar","n":"رادار","d":"أسماء الكل باينة من ورا الحيطان"},
	{"id":"invert","n":"دركسيون معكوس","d":"اللف في العربية معكوس!"},
	{"id":"storm","n":"عاصفة برق","d":"مطر تقيل وبرق ورعد فوق المدينة"},
]

static var _all:Array=[]
static var _by:Dictionary={}

static func mod_name(id:String)->String:
	for m in MODS:
		if str(m.id)==id: return str(m.n)
	return id

static func get_act(id:String)->Dictionary:
	all()
	return _by.get(id,{})

static func by_cat(c:String)->Array:
	var out:=[]
	for a in all():
		if str(a.cat)==c: out.append(a)
	return out

# ---------------------------------------------------------------- routes (grid nodes i,j of the 10x10 city; every hop follows a road)
static func rect_loop(i0:int,j0:int,i1:int,j1:int,step:=1)->Array:
	var pts:=[]
	for i in range(i0,i1): pts.append(Vector2i(i,j0))
	for j in range(j0,j1): pts.append(Vector2i(i1,j))
	for i in range(i1,i0,-1): pts.append(Vector2i(i,j1))
	for j in range(j1,j0,-1): pts.append(Vector2i(i0,j))
	# start in the middle of the first edge, thin out long perimeters
	var k:=int((i1-i0)/2)
	var r:=[]
	for q in pts.size(): r.append(pts[(q+k)%pts.size()])
	r.append(r[0])
	if step>1:   # fewer checkpoints on long edges, but never skip a corner
		var t:=[r[0]]
		for q in range(1,r.size()-1):
			var d0:Vector2i=r[q]-r[q-1];var d1:Vector2i=r[q+1]-r[q]
			if q%step==0 or d0!=d1: t.append(r[q])
		t.append(r[r.size()-1])
		r=t
	return r

static func line(a:Vector2i,b:Vector2i)->Array:
	var pts:=[a];var p:=a
	while p!=b:
		if p.x!=b.x: p.x+=signi(b.x-p.x)
		else: p.y+=signi(b.y-p.y)
		pts.append(p)
	return pts

static func stairs(a:Vector2i,b:Vector2i)->Array:
	var pts:=[a];var p:=a;var xs:=true
	while p!=b:
		if xs and p.x!=b.x: p.x+=signi(b.x-p.x)
		elif p.y!=b.y: p.y+=signi(b.y-p.y)
		elif p.x!=b.x: p.x+=signi(b.x-p.x)
		xs=not xs;pts.append(p)
	return pts

static func walk(i:int,j:int,hops:int,seed_:int)->Array:
	var s:=seed_;var pts:=[Vector2i(i,j)];var back:=-1
	for h in hops:
		var ds:=Vehicle.dirs_at(i,j,back)
		s=(s*1103515245+12345)&0x7fffffff
		var d:int=ds[(s>>8)%ds.size()]
		i+=Vehicle.DV[d].x;j+=Vehicle.DV[d].y;back=(d+2)%4;pts.append(Vector2i(i,j))
	return pts

static func to_world(r:Array)->Array:
	var o:=[]
	for q in r: o.append([City.rc(q.x),City.rc(q.y)])
	return o

static func nodes_len(r:Array)->float:
	return float(maxi(0,r.size()-1))*City.PITCH

# ---------------------------------------------------------------- catalog
static func _N(i:int,j:int,r:float)->Dictionary: return {"x":City.rc(i),"z":City.rc(j),"r":r}   # arena centred on an intersection

static func _add(cat:String,eng:String,id:String,n:String,d:String,t:int,p:Dictionary,mods:=[],mn:=1):
	var a:={"id":id,"cat":cat,"eng":eng,"n":n,"d":d,"t":t,"p":p,"mods":mods,"min":mn}
	_all.append(a);_by[id]=a

static func all()->Array:
	if not _all.is_empty(): return _all
	var N:=City.N
	# ---------- races: named circuits and sprints
	var LOOPS:=[["shibuya","دورة شيبويا",rect_loop(1,6,4,9),3],["shinjuku","دورة شينجوكو",rect_loop(0,0,4,4),2],["akiba","دورة أكيهابارا",rect_loop(6,0,10,3),2],
		["ginza","دورة غينزا",rect_loop(6,6,10,10),2],["roppongi","حلقة روبونغي",rect_loop(3,3,7,7),2]]
	var SPR:=[["corniche","كورنيش أودايبا",line(Vector2i(10,0),Vector2i(10,N))],["airport","طريق المطار",line(Vector2i(0,N),Vector2i(N,N))],
		["diag","الدايجونال الكبيرة",stairs(Vector2i(0,0),Vector2i(N,N))],["cross","الصليب",line(Vector2i(5,0),Vector2i(5,N))],["zed","سباق الـ Z",line(Vector2i(0,0),Vector2i(N,0))+line(Vector2i(N,0),Vector2i(0,N)).slice(1)]]
	for L in LOOPS:
		_add("race","race","race_"+L[0],str(L[1]),"%d لفات · سيارتك الخاصة"%int(L[3]),360,{"rt":L[2],"laps":L[3],"car":""},[],1)
	for L in LOOPS:
		_add("race","race","race_h_"+L[0],"سباق الهيزر · "+str(L[1]),"الكل في هيزر تيربو · 2 لفة",360,{"rt":L[2],"laps":2,"car":"hazer"},[],1)
	for S in SPR:
		_add("race","race","race_"+S[0],str(S[1]),"سباق طويل نقطة لنقطة",300,{"rt":S[2],"laps":1,"car":""},[],1)
	for S in SPR:
		_add("race","race","race_p_"+S[0],"فينكس · "+str(S[1]),"الكل في عربية العضلات فينكس",300,{"rt":S[2],"laps":1,"car":"phoenix"},[],1)
	_add("race","race","race_marathon","لفة المدينة الكبيرة","ماراثون حوالين المدينة كلها",600,{"rt":rect_loop(0,0,10,10,2),"laps":1,"car":""},[],1)
	_add("race","race","race_bike_shibuya","سباق الموتوسيكلات · شيبويا","الكل على كافيه ريسر",300,{"rt":LOOPS[0][2],"laps":3,"car":"caferacer"},[],1)
	_add("race","race","race_bike_corniche","موتوسيكلات على الكورنيش","سرعة نقية على الموتوسيكل",240,{"rt":SPR[0][2],"laps":1,"car":"caferacer"},[],1)
	_add("race","race","race_bike_shinjuku","موتوسيكلات شينجوكو","3 لفات بين الأبراج",360,{"rt":LOOPS[1][2],"laps":3,"car":"caferacer"},[],1)
	_add("race","race","race_scooter_akiba","سباق السكوتر · أكيهابارا","سكوتر صغير ومنافسة كبيرة",360,{"rt":LOOPS[2][2],"laps":2,"car":"scooter"},[],1)
	_add("race","race","race_scooter_ginza","سباق السكوتر · غينزا","الكل على سكوتر",360,{"rt":LOOPS[3][2],"laps":2,"car":"scooter"},[],1)
	_add("race","race","race_taxi","ديربي التاكسي","سباق تاكسيات في روبونغي",360,{"rt":LOOPS[4][2],"laps":2,"car":"taxi"},[],1)
	_add("race","race","race_taxi2","تاكسي الكورنيش","التاكسيات على الكورنيش",300,{"rt":SPR[0][2],"laps":1,"car":"taxi"},[],1)
	_add("race","race","race_truck","سباق الشاحنات","شاحنات تقيلة وسباق مجنون",420,{"rt":LOOPS[0][2],"laps":2,"car":"truck"},[],1)
	_add("race","race","race_truck2","شاحنات المطار","شاحنات على طريق المطار",360,{"rt":SPR[1][2],"laps":1,"car":"truck"},[],1)
	_add("race","race","race_bus","سباق الأتوبيسات","أتوبيس المدينة في سباق!",480,{"rt":LOOPS[1][2],"laps":1,"car":"bus"},["fast"],1)
	for q in 4:
		var rt:=walk(2+q*2,2+q*2,14,777+q*131)
		_add("race","race","race_alley%d"%(q+1),"أزقة المدينة #%d"%(q+1),"مسار عشوائي ثابت بين الشوارع",300,{"rt":rt,"laps":1,"car":""},[],1)
	# ---------- gates (radar run: sum of your speed at every gate)
	var GT:=[["corniche","رادار الكورنيش",SPR[0][2],""],["airport","رادار المطار",SPR[1][2],""],["diag","رادار الدايجونال",SPR[2][2],"hazer"],["cross","رادار الصليب",SPR[3][2],"phoenix"],["zed","رادار الـ Z",SPR[4][2],"hazer"],["ginza","رادار غينزا",LOOPS[3][2],""]]
	for g in GT:
		_add("gates","gates","gate_"+g[0],str(g[1]),"عدّي بوابات الرادار بأعلى سرعة · مجموع السرعات",150,{"rt":g[2],"car":g[3]},[],1)
	# ---------- drift
	var DR:=[["warm","تسخين الدرفت",90,"",[]],["king","ملك الدرفت",120,"",[]],["marathon","ماراثون الدرفت",180,"",[]],["phoenix","درفت الفينكس",120,"phoenix",[]],["hazer","درفت الهيزر",120,"hazer",[]],
		["garage","درفت الجراج",120,"",["ice"]],["ice","درفت على التلج",120,"",["ice","night"]],["nitro","درفت بالنيترو",120,"",["nitro","fast"]]]
	var DA:=[_N(5,5,90),_N(3,8,90),_N(7,2,90),_N(5,8,90),_N(8,7,90),_N(5,9,90),_N(2,2,90),_N(7,7,90)]
	for q in DR.size():
		var d:Array=DR[q]
		_add("drift","drift","drift_"+d[0],str(d[1]),"اجمع أكبر نقط درفت في %d ثانية"%int(d[2]),int(d[2]),{"car":d[3],"arena":DA[q]},d[4],1)
	# ---------- chase (cops & robbers): robbers must reach the goal, cops must catch them
	var CH:=[["corniche","هروب للكورنيش",_N(10,5,40),"police","hazer"],["airport","هروب للمطار",_N(5,10,40),"police","hazer"],["skytree","هروب لسكاي تري",_N(9,4,40),"police","phoenix"],
		["stadium","هروب للملعب",_N(1,4,40),"police","hazer"],["bikes","مطاردة موتوسيكلات",_N(8,8,40),"caferacer","caferacer"],["trucks","مطاردة الشاحنات",_N(5,0,40),"truck","truck"],
		["taxi","شرطة ضد تاكسي",_N(0,5,40),"police","taxi"],["foot","مطاردة على الرجلين",_N(3,8,25),"","" ]]
	for c in CH:
		var foot:=str(c[0])=="foot"
		_add("chase","chase","chase_"+c[0],str(c[1]),"شرطة وحرامية: الحرامية لازم يوصلوا للهدف والشرطة تمسكهم",240,{"goal":c[2],"cops":c[3],"rob":c[4],"foot":foot,"arena":_N(5,5,120)},[],2)
	# ---------- tag (hot potato): the "it" player passes the curse by touching
	var TG:=[["cross","القطة والفار · الكروسينج",_N(2,8,70),"",true,[]],["cars","القطة والفار بالعربيات",_N(5,5,120),"kiri",false,[]],["bikes","القطة بالموتوسيكلات",_N(5,5,120),"caferacer",false,[]],
		["moon","القطة على القمر",_N(2,8,70),"",true,["moon","jump"]],["giants","القطة والعمالقة",_N(8,7,70),"",true,["giant"]],["potato","البطاطس الساخنة",_N(5,2,70),"",true,["fast"]]]
	for q in TG:
		_add("tag","tag","tag_"+q[0],str(q[1]),"اللي معاه القطة بيجري وراكم · نقط للي مش هو",120,{"arena":q[2],"car":q[3],"foot":q[4],"hot":str(q[0])=="potato"},q[5],2)
	# ---------- hide & seek
	var HS:=[["shibuya","استغماية شيبويا",_N(2,8,95)],["akiba","استغماية أكيهابارا",_N(8,1,95)],["park","استغماية الحديقة",_N(5,5,70)],["ginza","استغماية غينزا",_N(8,8,95)],["shinjuku","استغماية شينجوكو",_N(1,2,95)],["roppongi","استغماية روبونغي",_N(5,7,95)]]
	for q in HS:
		_add("hide","hide","hide_"+q[0],str(q[1]),"استخبّى %d ثانية والباحثين بيدوّروا"%45,200,{"arena":q[2],"foot":true},[],2)
	# ---------- shooting: free for all
	var LD:={"pist":["pistol"],"smg":["smg"],"shot":["shotgun"],"rifle":["rifle"],"mix":["pistol","smg"],"knife":["knife","bat"],"deagle":["deagle"]}
	var DM:=[["cross","عراك الكروسينج","pist",_N(2,8,55)],["garage","عراك الجراج","smg",_N(5,8,55)],["stadium","عراك الملعب","rifle",_N(1,4,60)],["court","عراك الملاعب","shot",_N(8,8,55)],["build","عراك موقع البناء","mix",_N(2,2,55)],
		["shrine","عراك المعبد","knife",_N(8,1,55)],["skytree","عراك سكاي تري","deagle",_N(9,4,55)],["gas","عراك البنزينة","smg",_N(7,5,55)],["museum","عراك المتحف","pist",_N(0,6,55)],["tower","عراك البرج","rifle",_N(6,4,60)],
		["park","عراك الحديقة","shot",_N(5,5,60)],["akiba","عراك أكيهابارا","mix",_N(8,1,60)]]
	for q in DM:
		_add("dm","dm","dm_"+q[0],str(q[1]),"كل واحد لنفسه · أول واحد يوصل 15 قتلة",300,{"arena":q[3],"foot":true,"loadout":LD[q[2]],"kills":15,"rs":3.0},[],2)
	var TD:=[["cross","فريقين · الكروسينج","pist",_N(2,8,60)],["garage","فريقين · الجراج","smg",_N(5,8,60)],["stadium","فريقين · الملعب","rifle",_N(1,4,65)],["build","فريقين · موقع البناء","mix",_N(2,2,60)],["court","فريقين · الملاعب","shot",_N(8,8,60)],["park","فريقين · الحديقة","mix",_N(5,5,65)]]
	for q in TD:
		_add("team","tdm","tdm_"+q[0],str(q[1]),"فريق أزرق ضد أحمر · أول فريق يوصل 25 قتلة",360,{"arena":q[3],"foot":true,"loadout":LD[q[2]],"kills":25,"rs":3.0,"teams":true},[],2)
	# ---------- gun game (every kill upgrades your weapon)
	var GG:=[["cross","سلاح بالدور · الكروسينج",_N(2,8,60)],["stadium","سلاح بالدور · الملعب",_N(1,4,65)],["garage","سلاح بالدور · الجراج",_N(5,8,60)],["akiba","سلاح بالدور · أكيهابارا",_N(8,1,60)]]
	for q in GG:
		_add("gun","gun","gun_"+q[0],str(q[1]),"كل قتلة بتغيّر سلاحك · آخر سلاح هو السكينة",420,{"arena":q[2],"foot":true,"ladder":["pistol","smg","shotgun","rifle","deagle","bat","knife"],"rs":2.5},[],2)
	# ---------- survive (shrinking zone)
	var SV:=[["center","آخر واحد · وسط المدينة",_N(5,5,230)],["park","آخر واحد · الحديقة",_N(5,5,150)],["ginza","آخر واحد · غينزا",_N(8,8,190)],["akiba","آخر واحد · أكيهابارا",_N(8,1,190)]]
	for q in SV:
		_add("surv","surv","surv_"+q[0],str(q[1]),"الدايرة بتضيق · آخر واحد واقف بيكسب",300,{"arena":q[2],"foot":true,"loadout":["pistol","shotgun"],"rs":-1.0},[],2)
	# ---------- king of the hill
	var KH:=[["cross","ملك التلة · الكروسينج",_N(2,8,0),true],["tower","ملك التلة · البرج",_N(6,4,0),true],["stadium","ملك التلة · الملعب",_N(1,4,0),true],["skytree","ملك التلة · سكاي تري",_N(9,4,0),false],["garage","ملك التلة بالعربيات",_N(5,8,0),false],["park","ملك التلة · الحديقة",_N(5,5,0),true]]
	for q in KH:
		_add("koth","koth","koth_"+q[0],str(q[1]),"ادخل الدايرة واستنى · اللي لوحده جواها بيكسب نقط",240,{"hill":q[2],"foot":q[3],"arena":{"x":q[2].x,"z":q[2].z,"r":130.0},"hr":14.0,"loadout":["pistol"] if q[3] else [],"rs":3.0,"win":100},[],1)
	# ---------- capture the flag
	var CF:=[["stadium","الأعلام · الملعب",_N(1,4,70),true],["garage","الأعلام · الجراج",_N(5,8,70),true],["shibuya","الأعلام · شيبويا بالعربيات",_N(2,7,90),false],["ginza","الأعلام · غينزا بالعربيات",_N(8,7,90),false]]
	for q in CF:
		_add("ctf","ctf","ctf_"+q[0],str(q[1]),"هات علم الفريق التاني لقاعدتك",420,{"arena":q[2],"foot":q[3],"loadout":["pistol","smg"] if q[3] else [],"rs":3.0,"caps":3,"teams":true},[],2)
	# ---------- collect
	var CO:=[["shibuya","جمع الكنوز · شيبويا",_N(2,8,100),true,""],["akiba","جمع الكنوز · أكيهابارا",_N(8,1,100),true,""],["ginza","جمع الكنوز · غينزا",_N(8,8,100),true,""],["shinjuku","جمع الكنوز · شينجوكو",_N(1,2,100),true,""],
		["park","جمع الكنوز · الحديقة",_N(5,5,70),true,""],["city","جمع الكنوز بالعربيات",_N(5,5,220),false,"hazer"]]
	for q in CO:
		_add("collect","collect","collect_"+q[0],str(q[1]),"العملات الدهب في كل مكان · أكتر واحد يجمع يكسب",150,{"arena":q[2],"foot":q[3],"car":q[4],"n":40},[],1)
	# ---------- street-night extras: storm races, lantern collects, a storm derby
	_add("race","race","race_storm_shibuya","سباق العاصفة · دورة شيبويا","الكل في هيزر · برق ومطر · 2 لفة",360,{"rt":LOOPS[0][2],"laps":2,"car":"hazer"},["storm","night"],1)
	_add("race","race","race_storm_corniche","سباق العاصفة · الكورنيش","سباق طويل تحت البرق",300,{"rt":SPR[0][2],"laps":1,"car":""},["storm"],1)
	_add("collect","collect","collect_shrine","جمع الفوانيس · المعبد","العملات الدهب حوالين المعبد · أكتر واحد يجمع يكسب",150,{"arena":_N(8,1,100),"foot":true,"car":"","n":40},[],1)
	_add("collect","collect","collect_storm","جمع الكنوز تحت العاصفة","بالعربيات في المطر والبرق · أكتر واحد يجمع يكسب",150,{"arena":_N(5,5,220),"foot":false,"car":"hazer","n":40},["storm","night"],1)
	_add("derby","derby","derby_storm","حلبة العاصفة","خبّط واتجنّب تحت البرق",240,{"arena":_N(5,8,60),"car":"","rs":-1.0},["ram","storm"],2)
	_add("free","free","free_lantern","ليلة الفوانيس","تجمع تحت فوانيس المعبد · مفيش خسارة ولا كسب",1800,{"arena":_N(8,1,40),"foot":false},["night"],1)
	_add("free","free","free_storm","جلسة العاصفة","اتفرّج على البرق مع صحابك",1800,{"arena":_N(2,8,40),"foot":false},["storm","night"],1)
	# ---------- demolition derby
	var DB:=[["garage","حلبة الجراج",_N(5,8,60),""],["stadium","حلبة الملعب",_N(1,4,60),""],["runway","حلبة المطار",{"x":0.0,"z":City.E2+105.0,"r":80.0},""],["beach","حلبة الشاطئ",{"x":City.E2+24.0,"z":-80.0,"r":45.0},"kiri"],["build","حلبة موقع البناء",_N(2,2,60),"lightbody"],["trucks","حلبة الشاحنات",_N(8,7,70),"truck"]]
	for q in DB:
		_add("derby","derby","derby_"+q[0],str(q[1]),"خبّط واتجنّب · آخر عربية سليمة بتكسب",240,{"arena":q[2],"car":q[3],"rs":-1.0},["ram"],2)
	# ---------- delivery duel
	var DV:=[["fast","ديليفري السريع","kiri"],["taxi","توصيلة التاكسي","taxi"],["bike","ديليفري بالموتوسيكل","caferacer"],["foot","توصيل على الرجلين",""]]
	for q in DV:
		_add("deliv","deliv","deliv_"+q[0],str(q[1]),"استلم الطرد وسلّمه · أول واحد في كل جولة بيكسب",240,{"car":q[2],"foot":q[2]=="","arena":_N(5,5,200),"rounds":8},[],1)
	# ---------- free time
	var FR:=[["cross","تجمع الكروسينج","pubs",_N(2,8,40),""],["garage","تجمع العربيات","car meet",_N(5,8,45),""],["corniche","رحلة الكورنيش","cruise",_N(10,5,40),""],["beach","غروب الشاطئ","sunset",{"x":City.E2+24.0,"z":0.0,"r":40.0},"night"]]
	for q in FR:
		_add("free","free","free_"+q[0],str(q[1]),"مفيش خسارة ولا كسب · اتفسّح ودردش مع صحابك",1800,{"arena":q[3],"foot":false},[] if str(q[4])=="" else [q[4]],1)
	return _all
