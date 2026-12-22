class_name Missions extends Node3D
# Story missions (same story as the web version) + side jobs. Kinds: seq, race, chase, collect, flight, escape.

signal message(title:String,sub:String)
signal finished(reward:int)

var main:Node
var city:City
var cur:Dictionary={}      # running mission
var marker:Node3D
var beam:MeshInstance3D
var ring:MeshInstance3D
var items:=[]
var timer:=0.0
var hold:=0.0
var chase_car:Vehicle
var police:=[]
var stars:=0
var escape_t:=0.0
var job:Dictionary={}

func story_list()->Array:
	var P:Dictionary=city.places
	var home:Vector2=P.home
	return [
		{"t":"أهلاً في طوكيو","at":home+Vector2(7,-1),"lines":["{p}! أخيراً وصلت طوكيو. البيت ده بقى بيتك، الأوضة فوق.","p:أخيراً وصلت! المدينة دي جامدة أوي.","عندي طلب صغير: فيه طرد مستنيني في محل في أكيهابارا.","هاته لحد هنا. عربيتك الكيري جنب البيت، اضغط F عشان تركبها."],
			"make":func(): return {"kind":"seq","pts":[{"p":city.spot("akiba"),"t":"استلم الطرد من محل في أكيهابارا"},{"p":home+Vector2(0,-3),"t":"رجّع الطرد عند البيت"}],"timer":0,"reward":3000}},
		{"t":"سباق شينجوكو","at":Vector2(City.rc(2)+12,City.rc(2)+12),"lines":["{p}، الشباب في شينجوكو بيقولوا إنك بطيء.","p:سباق؟ أنا مستعد.","فيه سباق شوارع دلوقتي: 7 نقط تفتيش، ومعاك 95 ثانية.","لو كسبت، هعرّفك على صاحبي كين."],
			"make":func(): return {"kind":"race","pts":route(7,2,2),"timer":95,"reward":5000}},
		{"t":"الحرامي","at":Vector2(City.rc(6)+12,City.rc(2)+12),"lines":["يا {p}! واحد خد شنطة الكاميرا وهرب بعربية!","p:فين راح؟ أنا وراه!","لسه قريب. الحقه وقرّب منه لحد ما يقف.","بس براحة، من غير ما تخبط حد."],
			"make":func(): return {"kind":"chase","timer":80,"reward":6000}},
		{"t":"لقطات طوكيو","at":P.get("cross",Vector2(City.rc(2)+11,City.rc(8)+11)),"lines":["عايزين نعمل ألبوم صور لطوكيو.","p:يلا بينا نصوّر.","عدّي على البوابة الحمرا في الحديقة، وبعدين البرج، وبعدين ارجع التقاطع ده.","وخلي بالك من الشجر في الحديقة، صوره حلوة."],
			"make":func(): return {"kind":"seq","pts":[{"p":P.torii,"t":"صوّر البوابة الحمرا في حديقة يويوغي"},{"p":P.tower,"t":"صوّر برج ميناتو"},{"p":P.get("cross",Vector2(City.rc(2)+11,City.rc(8)+11)),"t":"ارجع صوّر تقاطع شيبويا"}],"timer":0,"reward":4000}},
		{"t":"دروس الطيران","at":P.airport+Vector2(-8,0),"lines":["أهلاً في مطار نيون!","p:طيارة؟! بجد؟","الطيارة دي بقت بتاعتك. W تزوّد السرعة، Shift تطلّع، Space تنزّل، وA وD تميل.","عدّي من كل الحلقات في السما، وبعدين انزل على الممر بالراحة."],
			"make":func(): return {"kind":"flight","give":"plane","pts":rings(),"timer":0,"reward":9000}},
		{"t":"سوء تفاهم","at":Vector2(City.rc(5)+12,City.rc(7)+12),"lines":["{p}… فيه سوء تفاهم. الشرطة فاكرين عربيتنا عربية تانية.","p:حاضر… بس متقلقيش.","لحد ما نوضّح، ابعد عنهم لحد ما النجوم تختفي.","وأنا هكلمهم وأفهّمهم."],
			"make":func(): return {"kind":"escape","timer":0,"reward":7000}},
		{"t":"سباق الموتوسيكلات","at":Vector2(City.rc(7)+12,City.rc(8)+12),"lines":["النهارده سباق الموتوسيكلات في غينزا.","p:موتوسيكل؟ ده أنا بحبهم.","جبتلك الكافيه ريسر، اركبه.","10 نقط تفتيش في 120 ثانية. يلا!"],
			"make":func(): return {"kind":"race","give":"caferacer","pts":route(10,7,8),"timer":120,"reward":11000}},
		{"t":"مهرجان المعبد","at":P.shrine+Vector2(3,0),"lines":["{p}! النهارده مهرجان معبد أساكوسا.","p:6 فوانيس؟ سهلة.","الكاهن وزّع 6 فوانيس دهبي في أماكن مختلفة في المدينة.","لمّهم كلهم في 150 ثانية ورجّعهم هنا للمعبد."],
			"make":func(): return {"kind":"collect","pts":collect_pts(6),"timer":150,"after":{"p":P.shrine,"t":"رجّع الفوانيس للمعبد"},"reward":12000}},
		{"t":"أتوبيس الفريق","at":P.gas+Vector2(0,3),"lines":["يا {p}، أتوبيس فريق الكورة عطل عند البنزينة!","p:الفريق في أمان معايا.","الفريق ركب أتوبيس المدينة اللي جنبك، وصّلهم للملعب قبل الماتش.","الأتوبيس تقيل، هدّي في الملفات."],
			"make":func(): return {"kind":"seq","give":"bus","pts":[{"p":P.stadium,"t":"وصّل الفريق لملعب طوكيو","time":110}],"timer":0,"reward":13000}},
		{"t":"غروب أودايبا","at":home+Vector2(7,-1),"lines":["{p}، عمرك ركبت العجلة الكبيرة في أودايبا؟","p:أودايبا؟ يلا بينا.","تعالى نروح الشط نتفرج على المنظر.","ركّبني معاك ويلا قبل ما نتأخر!"],
			"make":func(): return {"kind":"seq","pts":[{"p":P.beach,"t":"وصّل {f} للشط","time":150},{"p":P.ferris+Vector2(-16,8),"t":"اقف مع {f} واتفرجوا على العجلة الكبيرة","hold":4}],"timer":0,"reward":15000,"ride":true}},
		{"t":"ليلة البرج","at":home+Vector2(7,-1),"lines":["{p}… النهارده آخر ليلة قبل ما أسافر.","p:أكيد. يلا بينا.","عايز أشوف طوكيو من فوق البرج معاك.","خدني بالعربية، ولازم نوصل قبل ما الأسانسير يقفل!"],
			"make":func(): return {"kind":"seq","pts":[{"p":P.tower,"t":"وصّل {f} للبرج","time":110}],"timer":0,"reward":20000,"ride":true,
				"end":["شوف المنظر ده… طوكيو كلها منورة.","خد مفتاح الهيزر تيربو، هدية مني. هتلاقيها في جراجك.","وعد: هنكمّل المغامرات لما أرجع."],"gift":"hazer"}},
	]

# chapter 2 (after the story) and chapter 3 (the wedding) — same lines as the web version
func ch2_list()->Array:
	var P:Dictionary=city.places;var home:Vector2=P.home;var hb:=home+Vector2(7,-1)
	return [
		{"t":"ليلة في أودايبا","lines":["خلّصنا كل المشاكل… فاكر لما قولتلي عايز تفرّجني على البحر؟","p:فاكر. يلا بينا على أودايبا دلوقتي."],
			"make":func(): return {"kind":"seq","pts":[{"p":P.ferris+Vector2(-40,0),"t":"وصّل {f} للعجلة الكبيرة"}],"reward":5000,"ride":true},"e":["المنظر من هنا تحفة… شكراً إنك جبتني."]},
		{"t":"المصوّر المجهول","lines":["فيه واحد بيصوّرنا من ساعة ما خرجنا!","p:استني… هو ده اللي في العربية الرمادي. هلحقه."],
			"make":func(): return {"kind":"chase","car":"milano","timer":120,"reward":8000},"e":["طلع صحفي… مسح الصور. أحسن."]},
		{"t":"دين قديم","lines":["العصابة اللي في روبونجي بتقول إن صاحب الكافيه عليه دين ليهم.","p:مفيش حد هيتهدد في المنطقة دي تاني."],
			"make":func(): return {"kind":"combat","at":cross_at("roppongi"),"waves":[[4,"pistol"],[4,"smg"]],"reward":14000,"diff":1.25,"arm":true},"e":["إنت مجنون… بس شكراً."]},
		{"t":"سباق على الحب","lines":["واحد من سواقين الشارع اتحدّاك قدامي.","p:خليه يحصّلني لو يقدر."],
			"make":func(): return {"kind":"race","pts":route(9,City.SN.x,City.SN.y),"timer":110,"reward":10000,"give":"hazer"},"e":["كسبت! كنت عارفة."]},
		{"t":"الخاتم","lines":["p:عايز أقولك حاجة مهمة… بس مش هنا. تعالي معايا للمعبد.","ماشي… قلقتني!"],
			"make":func(): return {"kind":"seq","pts":[{"p":P.shrine+Vector2(0,6),"t":"روح للمعبد في أساكوسا"}],"reward":20000,"ride":true},
			"e":["p:{f}… تتجوزيني؟","أيوه! ألف مرة أيوه!","p:طوكيو كلها بقت بتاعتنا."],"fin":1},
		{"t":"دعوات الفرح","lines":["لازم نوزّع دعوات الفرح على صحابنا قبل آخر الأسبوع!","p:هاتي الدعوات، هلفّ بيها المدينة كلها."],
			"make":func(): return {"kind":"collect","what":"دعوات","pts":[{"p":city.spot("shinjuku")},{"p":city.spot("akiba")},{"p":city.spot("shibuya")},{"p":city.spot("ginza")},{"p":city.spot("roppongi")}],"timer":220,"after":{"p":hb,"t":"ارجع البيت"},"reward":9000},
			"e":["كله وصل؟ كين قال إنه جاي بعربيته الجديدة!","p:وجدو حسن قال هيعمل أحلى صينية بسبوسة."]},
		{"t":"بدلة الفرح","lines":["الترزي في غينزا خلّص البدلة. روح قيسها!","p:وأنا راجع هعدّي أجيب الورد من شيبويا."],
			"make":func(): return {"kind":"seq","pts":[{"p":city.spot("ginza"),"t":"قيس البدلة عند الترزي في غينزا (اقف 3 ثواني)","hold":3},{"p":city.spot("shibuya"),"t":"خد ورد الفرح من شيبويا","time":120},{"p":hb,"t":"رجّع البدلة والورد للبيت","time":140}],"reward":11000},
			"e":["الورد تحفة… وإنت هتبقى أشيك عريس في طوكيو."]},
		{"t":"بابا كريم","lines":["p:بابا كريم جاي من القاهرة النهارده عشان الفرح!","روح استقبله في المطار، وأنا هجهّز البيت."],
			"make":func(): return {"kind":"seq","pts":[{"p":P.airport+Vector2(-8,0),"t":"استقبل بابا كريم في مطار نيون (استناه 3 ثواني)","hold":3},{"p":hb,"t":"وصّل بابا كريم للبيت","time":170}],"reward":13000},
			"e":["أهلاً يا عمو! طوكيو نوّرت.","p:بابا قالي إنه فخور بيا… أول مرة يقولها."]},
		{"t":"حماية الفرح","lines":["العصابة اللي ضربناها في روبونجي ناويين يخرّبوا الفرح!","p:مش هيقرّبوا. استنيني هنا، أنا رايحلهم."],
			"make":func(): return {"kind":"combat","at":cross_at("shibuya"),"waves":[[4,"pistol"],[5,"smg"]],"reward":18000,"diff":1.3,"arm":true},
			"e":["خلاص؟ محدش هيضايقنا تاني؟","p:خلاص. الفرح بكرة، ومحدش هيوقفه."]},
		{"t":"ليلة الفرح","lines":["النهارده اليوم… أنا متوترة أوي!","p:وأنا كمان. يلا على المعبد، كل الناس مستنيانا."],
			"make":func(): return {"kind":"seq","pts":[{"p":P.shrine+Vector2(0,6),"t":"روح للمعبد في أساكوسا، الفرح هناك","time":200},{"p":P.shrine+Vector2(2,6),"t":"اقف قدام المعبد مع العروسة (4 ثواني)","hold":4}],"reward":50000,"ride":true},
			"fw":true,"e":["مبروك علينا!","p:من أول يوم في طوكيو وأنا عارف إنها هتبقى إنتي.","بص فوق… الألعاب النارية دي عشانّا!"],"fin":2},
	]

# chapter 4 (after the wedding): "ليالي الياكوزا"
func ch4_list()->Array:
	var P:Dictionary=city.places;var home:Vector2=P.home;var hb:=home+Vector2(7,-1)
	var pier:=Vector2(City.BEACH.x0+24,City.PIER.z+22)
	return [
		{"t":"رسالة غريبة","lines":["{p}… لقيت الجواب ده تحت باب البيت. مكتوب فيه: «الدين لسه مخلصش».","p:العصابة تاني؟ مش معقول.","مكتوب كمان إن فيه حد مستنيك فوق برج ميناتو.","p:هروح أشوف مين. خليكي هنا ومتفتحيش لحد."],
			"make":func(): return {"kind":"seq","pts":[{"p":P.tower,"t":"روح لبرج ميناتو واستنى (3 ثواني)","hold":3,"time":150},{"p":city.spot("akiba"),"t":"الراجل قال: «المخزن في أكيهابارا». روح بسرعة","time":140}],"reward":12000},
			"e":["المحل فاضي… بس فيه خريطة على الحيطة عليها علامة عند الميناء.","p:الميناء؟ يبقى ده المكان اللي بيخبّوا فيه حاجتهم."]},
		{"t":"مطاردة الفينكس","lines":["{p}! عربية فينكس سودا كانت واقفة قدام البيت من ساعة، ولسه ماشية!","p:هو ده اللي ساب الجواب. مش هيفلت مني."],
			"make":func(): return {"kind":"chase","car":"phoenix","timer":130,"reward":16000},
			"e":["p:اعترف… قال إن زعيم الياكوزا «ريو» عايز ياخد محل جدو حسن.","محل جدو حسن؟! ده تعب عمره كله!"]},
		{"t":"سباق منتصف الليل","lines":["ريو بعتلك تحدّي: لو كسبت سباق منتصف الليل، هيسيب محل جدو حسن.","p:يبقى يجهّز نفسه للخسارة."],
			"make":func(): return {"kind":"race","pts":route(12,City.SN.x,City.SN.y),"timer":140,"reward":20000},
			"e":["كسبت! بس ريو مش هيلتزم بكلمته… أنا عارفاه.","p:يبقى نروحله إحنا. الميناء."]},
		{"t":"مخزن الميناء","lines":["رجالة ريو متجمعين على الشط جنب رصيف الميناء.","p:مش هسيبهم يقرّبوا من حد فينا تاني."],
			"make":func(): return {"kind":"combat","at":pier,"waves":[[5,"pistol"],[5,"smg"],[3,"rifle",{"boss":true}]],"reward":32000,"diff":1.35,"arm":true},
			"e":["p:ريو وقع… والشرطة جاية على الصوت!","اهرب يا {p}! وأنا هقابلك في البيت."]},
		{"t":"ليلة الحرية","lines":["p:الشرطة ورايا!","ابعد عنهم وتعالى على البيت… كله هيبقى تمام."],
			"make":func(): return {"kind":"escape","timer":0,"reward":45000,"gift":"phoenix"},
			"fw":true,"e":["خلاص… جدو حسن اتصل وقال إن المحل رجعله، والشرطة قبضت على ريو.","p:طوكيو رجعت أمان تاني.","وعربية الفينكس دي بقت بتاعتك، هدية من جدو حسن!"],"fin":3},
	]

func ch5_list()->Array:
	var P:Dictionary=city.places
	return [
		{"t":"دعوة الملوك","lines":["{p}! سمعت إن «ملوك الأسفلت» بيدوّروا على سواق جديد.","p:ملوك الأسفلت؟ ده أكبر نادي سباقات شوارع في طوكيو!","لازم تحضّر عربيتك الأول: عدّي على ورشة نيون، وبعدين قابل كابتن الملوك في شيبويا."],
			"make":func(): return {"kind":"seq","pts":[{"p":main.extras.garage_p,"t":"عدّي على ورشة نيون","time":160},{"p":city.spot("shibuya"),"t":"قابل كابتن الملوك في شيبويا","time":160}],"reward":14000},
			"e":["الكابتن: «بتسوق حلو… بس الملوك مش بيمشوا في خط مستقيم.»","الكابتن: «اختبارك الأول: الدرفت. وريني الدخان.»"]},
		{"t":"اختبار الدرفت","lines":["الكابتن بيقول: اجمع 2500 نقطة درفت وهو بيتفرج.","p:بسيطة. هولّع الكاوتش."],
			"make":func(): return {"kind":"drift","need":2500,"timer":110,"reward":16000},
			"e":["الكابتن: «مش بطال أبداً!» · «بس الدرفت للاستعراض… الملوك الحقيقيين بيكسبوا السباقات.»","p:السباق الجاي هيكون ليّ."]},
		{"t":"سباق الكورنيش","lines":["الليلة في سباق الكورنيش: 11 نقطة تفتيش والوقت بيجري.","p:هعدّي من كل نقطة وأنا ماسك الدركسيون بإيدين من حديد."],
			"make":func(): return {"kind":"race","pts":route(11,6,3),"timer":118,"reward":20000},
			"e":["الكابتن: «الأول! مفيش حد غيرك وصل بالوقت ده.»","واحد من الملوك زعل… وعربيته الهيزر لسه بتلمع في الضلمة."]},
		{"t":"مطاردة منتصف الليل","lines":["{p}! «ظافر» من الملوك خد عربيتك التجريبية وهرب بيها!","p:مش هسيبه. هوريه مين السواق هنا."],
			"make":func(): return {"kind":"chase","car":"hazer","timer":125,"reward":24000},
			"e":["ظافر: «خلاص! سلّمت. كنت عايز أشوفك بتسوق بس.»","p:المرة الجاية اسأل الأول."]},
		{"t":"ملك الأسفلت","lines":["الكابتن بيقول: السباق الأخير. 15 نقطة تفتيش على طول المدينة كلها.","p:ده سباق الملوك… وأنا داخل أكسبه."],
			"make":func(): return {"kind":"race","pts":route(15,3,6),"timer":150,"reward":40000,"gift":"caferacer"},
			"fw":true,"e":["الكابتن: «ملك الأسفلت الجديد!»","وهو بيسلمك مفاتيح كافيه ريسر: «دي عربية الملوك. استاهلتها.»","p:الأسفلت ده بتاعنا دلوقتي."],"fin":4},
	]

# street stories: three more missions + a repeatable lantern hunt, opened from the phone ("مهمات الشارع")
func wk_list()->Array:
	var P:Dictionary=city.places;var f:String=main.fr_name()
	return [
		{"t":"رامن الفجر","d":f+" جعانة! هات الرامن السخن من شينجوكو ووصّله للملعب قبل ما يبرد",
			"make":func(): return {"kind":"seq","pts":[{"p":city.spot("shinjuku"),"t":"استلم الرامن السخن من شينجوكو","time":120},{"p":P.stadium,"t":"وصّل الرامن للملعب قبل ما يبرد","time":100}],"timer":0,"reward":9000},
			"e":["الرامن لسه سخن! ده أحسن رامن أكلته في حياتي.","p:ده لسه أول الليلة… فيه مفاجآت تانية في الشارع."]},
		{"t":"درفت الشتا","d":"الشوارع مبلولة الليلة: اجمع 4000 نقطة درفت في دقيقتين",
			"make":func(): return {"kind":"drift","need":4000,"timer":120,"reward":12000},
			"e":["شوفت الدخان وراك؟ الشارع كله بيتكلم عنك!","p:وده بس البداية… سمعت إن الفوانيس بتنور المعبد الليلة."]},
		{"t":"ليلة الفوانيس","d":"المعبد بيحتفل بأول ليلة شتا: لمّ 8 فوانيس دهبي من أنحاء طوكيو ورجّعهم للمعبد",
			"make":func(): return {"kind":"collect","pts":collect_pts(8),"timer":170,"after":{"p":P.shrine,"t":"رجّع الفوانيس لمعبد أساكوسا"},"reward":16000,"gift":"lightbody"},
			"fw":true,"e":["الفوانيس نوّرت المعبد كله… أحلى ليلة شتا في طوكيو.","الكاهن بيشكرك وبيدّيك مفتاح اللايتبودي 4×4: «للطرق الصعبة».","p:طوكيو بالليل ما بتتعوضش."]},
		{"t":"سارق الفانوس الكبير","d":"حد خد الفانوس الكبير بتاع المعبد وهرب بعربية! الحقه تحت المطر",
			"make":func(): return {"kind":"chase","car":"doutrive","timer":125,"reward":18000},
			"e":["السارق وقف ورجّع الفانوس… طلع عايز يحتفل بيه لوحده!","p:الفانوس ده بتاع طوكيو كلها."]},
		{"t":"سباق العاصفة","d":"أخطر سباق في السنة: 13 نقطة تفتيش والبرق فوق راسك",
			"make":func(): return {"kind":"race","pts":route(13,5,5),"timer":128,"reward":26000},
			"e":["كسبت السباق والسما بتنور فوقك!","الشباب هتفوا باسمك في الشارع كله.","p:ده لسه الكبير ما جاش."]},
		{"t":"زعيم الفوانيس","d":"عصابة «الفانوس الأسود» جاية تسرق فلوس المهرجان. وقّفهم عند شيبويا",
			"make":func(): return {"kind":"combat","at":cross_at("shibuya"),"waves":[[4,"pistol"],[5,"smg"],[3,"rifle",{"boss":true}]],"reward":42000,"diff":1.3,"arm":true,"gift":"armored"},
			"fw":true,"e":["المهرجان اتنقذ… والناس بتصقّف لك من الشبابيك.","وصاحب المهرجان بيسلمك مفتاح العربية المصفّحة: «حماية طوكيو عليك».","p:طوكيو بالليل بتاعتنا."]},
	]

# open activity: a timed lantern hunt, any time, any number of times
func lantern_def()->Dictionary:
	var P:Dictionary=city.places
	return {"t":"صيد الفوانيس","d":"6 فوانيس في أنحاء طوكيو في 110 ثانية، وسلّمهم للمعبد",
		"make":func(): return {"kind":"collect","pts":collect_pts(6),"timer":110,"after":{"p":P.shrine,"t":"سلّم الفوانيس للمعبد"},"reward":4500}}

# missions from the gun shop owner
func wm_list()->Array:
	var P:Dictionary=city.places
	return [
		{"t":"تدريب الرماية","d":"اضرب 10 أهداف في 45 ثانية في ميدان المحل","make":func(): return {"kind":"range","need":10,"hits":0,"timer":45,"reward":1500}},
		{"t":"عصابة الجراج","d":"عصابة مسيطرة على جراج العربيات. نضّف المكان","make":func(): return {"kind":"combat","at":P.parking,"waves":[[4,"pistol"],[3,"smg"]],"reward":6000}},
		{"t":"احمي "+main.fr_name(),"d":"ناس بتضايق "+main.fr_name()+" عند الملعب. روح احميها","make":func(): return {"kind":"combat","protect":true,"at":P.court,"waves":[[3,"pistol"],[3,"pistol"],[3,"smg"]],"reward":9000}},
		{"t":"العربية المصفحة","d":"حرامية هجموا على عربية فلوس في جينزا. وقّفهم قبل ما يهربوا","make":func(): return {"kind":"combat","at":cross_at("ginza"),"truck":true,"timer2":150,"waves":[[5,"smg"],[3,"rifle"]],"reward":15000}},
		{"t":"زعيم العصابة","d":"آخر مواجهة: الزعيم ورجالته في شينجوكو","make":func(): return {"kind":"combat","at":cross_at("shinjuku"),"waves":[[4,"pistol"],[4,"smg"],[3,"rifle",{"boss":true}]],"reward":30000,"gift":"rifle"}},
	]

func cross_at(d:String)->Vector2:
	var bs:=[]
	for b in city.blocks:
		if b.d==d: bs.append(b)
	if bs.is_empty(): bs=city.blocks
	var b:Dictionary=bs[randi()%bs.size()]
	return Vector2(float(b.cx)+City.PITCH/2.0,float(b.cz)+City.PITCH/2.0)

const SIDEJOBS:=[
	{"t":"رامن سخن","from":"shinjuku","to":"shibuya","pay":1800,"a":"استلم طلب الرامن من مطعم في شينجوكو","b":"وصّل الرامن لشيبويا قبل ما يبرد"},
	{"t":"زبون مستعجل","from":"shibuya","to":"ginza","pay":2200,"a":"خد الزبون من جنب تقاطع شيبويا","b":"وصّله لمحل الساعات في غينزا"},
	{"t":"طرد إلكترونيات","from":"akiba","to":"roppongi","pay":2000,"a":"استلم الطرد من محل في أكيهابارا","b":"سلّمه لمكتب في روبونغي"},
	{"t":"كلب تايه","from":"park","to":"shinjuku","pay":2400,"a":"لاقي الكلب التايه في الحديقة","b":"رجّعه لصاحبه في شينجوكو"},
	{"t":"ورد الساكورا","from":"park","to":"akiba","pay":1500,"a":"خد بوكيه الساكورا من الحديقة","b":"سلّمه لكافيه في أكيهابارا"},
	{"t":"ضيف البرج","from":"ginza","to":"tower","pay":2400,"a":"استقبل الضيف من غينزا","b":"وصّله لبرج ميناتو"},
	{"t":"تصوير المعبد","from":"roppongi","to":"shrine","pay":2600,"a":"خد المصوّر من روبونغي","b":"وصّله لمعبد أساكوسا"},
	{"t":"مشجع متأخر","from":"akiba","to":"stadium","pay":2800,"a":"خد المشجع من أكيهابارا","b":"وصّله للملعب قبل الماتش"},
]

func setup(m:Node,c:City):
	main=m;city=c
	marker=Node3D.new();add_child(marker)
	beam=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=1.6;cm.bottom_radius=1.6;cm.height=60;cm.cap_top=false;cm.cap_bottom=false;beam.mesh=cm
	var bm:=StandardMaterial3D.new();bm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;bm.albedo_color=Color(1,.82,.25,.22);bm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;bm.cull_mode=BaseMaterial3D.CULL_DISABLED
	beam.material_override=bm;beam.position.y=30;marker.add_child(beam)
	ring=MeshInstance3D.new();var tm:=TorusMesh.new();tm.inner_radius=5.4;tm.outer_radius=6.2;ring.mesh=tm
	var rm:=StandardMaterial3D.new();rm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;rm.albedo_color=Color(2.5,2,.6);ring.material_override=rm;ring.rotation.x=PI/2;add_child(ring);ring.visible=false
	marker.visible=false

# ---- helpers ----
func route(n:int,i0:int,j0:int)->Array:
	var pts:=[];var i:=i0;var j:=j0;var back:=-1
	for k in n:
		var ds:=Vehicle.dirs_at(i,j,back);var d:int=ds[randi()%ds.size()]
		i+=Vehicle.DV[d].x;j+=Vehicle.DV[d].y;back=(d+2)%4
		pts.append({"p":Vector2(City.rc(i),City.rc(j)),"t":"عدّي من نقطة التفتيش"})
	return pts

func rings()->Array:
	var a:Vector2=city.places.airport;var pts:=[]
	var base:=Vector3(a.x-150,0,City.AF.rz)
	var path:=[Vector3(base.x+260,40,base.z),Vector3(300,70,200),Vector3(100,90,-200),Vector3(-250,80,-250),Vector3(-300,60,200),Vector3(-120,30,City.AF.rz),Vector3(40,2,City.AF.rz)]
	for i in path.size(): pts.append({"p3":path[i],"p":Vector2(path[i].x,path[i].z),"t":"عدّي من الحلقة" if i<path.size()-1 else "انزل على الممر بالراحة"})
	return pts

func collect_pts(n:int)->Array:
	var a:=[]
	for i in n: a.append({"p":city.spot(["shinjuku","akiba","shibuya","ginza","roppongi","park"][randi()%6]),"t":"لمّ الفوانيس الدهبي"})
	return a

# ---- life cycle ----
func active()->bool: return not cur.is_empty()

func start(def:Dictionary,is_story:=true):
	cur=(def.make as Callable).call();cur["def"]=def;cur["story"]=is_story;cur["i"]=0;timer=float(cur.get("timer",0));hold=0.0
	if def.has("ch2"): cur["ch2"]=def.ch2
	if def.has("ch4"): cur["ch4"]=def.ch4
	if def.has("ch5"): cur["ch5"]=def.ch5
	if main.extras and main.extras.busy(): main.extras.stop_gig()
	if main.races and main.races.active(): main.races.stop("",true)
	if def.has("wk"): cur["wk"]=def.wk
	if def.has("wm"): cur["wm"]=def.wm;cur["diff"]=[1.0,1.1,1.2,1.35,1.5][mini(4,int(def.wm))]
	cur["title"]=str(def.t);cur["combat"]=cur.kind=="combat";cur["st"]=false;cur["wi"]=0;cur["frHp"]=100.0
	if cur.has("give"): main.give_vehicle(cur.give,true)
	if cur.get("arm",false) and main.weapons.cur_w()=="":
		# chapter fights: make sure the player has something to fight with
		if not G.wp.own.has("pistol"): main.weapons.give("pistol",45)
		G.wp.cur=1;message.emit(def_t(),"خد المسدس ده — Q تغيّر السلاح، كليك شمال تضرب");
	match cur.kind:
		"chase": _spawn_thief(str(cur.get("car","hazer")))
		"combat":
			timer=0;marker.visible=true;var at:Vector2=cur.at;marker.position=Vector3(at.x,0,at.y);ring.visible=false
			message.emit(def_t(),str(def.get("d","روح للمكان المعلّم واقضي على العصابة")));return
		"range":
			var w:Dictionary=G.wp
			if w.own.is_empty(): main.weapons.give("pistol",45);cur["loan"]="pistol"
			if main.weapons.cur_w()=="": w.cur=1 if str(w.sl[0])!="" else 2
			cur.st=true;message.emit(def_t(),"اضرب الأهداف! كليك شمال تضرب · كليك يمين تنشّن");return
		"collect": _spawn_items()
		"escape": _start_escape()
		"drift":
			cur.score=0.0;message.emit(def_t(),"اعمل درفت واكسب %d نقطة · Space أو زرار «درفت» وانت بتلف بسرعة"%int(cur.need));return
	_point()

func _point():
	var k:String=cur.kind
	if k=="collect":
		message.emit(def_t(),"لمّ %d %s" % [items.size(),str(cur.get("what","فوانيس"))]);return
	if k=="chase" or k=="escape" or k=="drift": return
	var pts:Array=cur.pts
	if cur.i>=pts.size(): _done();return
	var pt:Dictionary=pts[cur.i]
	if pt.has("time"): timer=float(pt.time)
	marker.visible=true;var p:Vector2=pt.p;marker.position=Vector3(p.x,0,p.y)
	ring.visible=k=="flight" or k=="race"
	if pt.has("p3"): ring.position=pt.p3;ring.rotation=Vector3(PI/2,0,0)
	elif ring.visible: ring.position=Vector3(p.x,3.2,p.y)

func drift_now()->float:
	var live:=0.0;var c:Vehicle=main.player.car
	if c and c.drift_pts>25.0: live=c.drift_pts
	return float(cur.get("score",0.0))+live

func on_bank(pts:int):
	if not cur.is_empty() and cur.kind=="drift": cur.score=float(cur.get("score",0.0))+float(pts)

func def_t()->String: return str(cur.def.t) if cur.has("def") else ""

func objective()->String:
	if cur.is_empty():
		return str(job.get("txt","")) if not job.is_empty() else ""
	var k:String=cur.kind
	if k=="range": return "اضرب الأهداف (%d/%d)"%[int(cur.hits),int(cur.need)]
	if k=="combat":
		if not cur.st: return "روح للمكان المعلّم بالأحمر"
		var t:="اقضي على العصابة · فاضلين %d"%main.weapons.alive()
		if (cur.waves as Array).size()>1: t+=" · موجة %d/%d"%[int(cur.wi)+1,(cur.waves as Array).size()]
		if cur.get("protect",false): t+=" · %s %d%%"%[main.fr_name(),int(cur.frHp)]
		if float(cur.get("timer2",0))>0: t+=" · ⏱ %d"%int(cur.timer2)
		return t
	if k=="drift": return "درفت: %d / %d نقطة"%[int(drift_now()),int(cur.need)]
	if k=="chase": return "الحق الحرامي وقرّب منه" if cur.get("car","")=="" else "الحق العربية الرمادي وقرّب منها"
	if k=="escape": return "ابعد عن الشرطة لحد ما النجوم تختفي (%d نجوم)"%stars
	if k=="collect":
		var left:=0
		for it in items: if (it as Node3D).visible: left+=1
		if left==0 and cur.has("after"): return main.fmt(str(cur.after.t))
		return "لمّ ال%s: فاضل %d"%[str(cur.get("what","فوانيس الدهبي")),left]
	var pts:Array=cur.pts
	if cur.i<pts.size(): return main.fmt(str(pts[cur.i].t))+("  (%d/%d)"%[cur.i+1,pts.size()] if k=="race" or k=="flight" else "")
	return ""

func target()->Variant:
	if not job.is_empty(): return job.p
	if cur.is_empty(): return null
	if cur.kind=="chase" and chase_car: return Vector2(chase_car.position.x,chase_car.position.z)
	if cur.kind=="collect":
		for it in items:
			if (it as Node3D).visible: return Vector2(it.position.x,it.position.z)
		return cur.after.p if cur.has("after") else null
	if cur.kind=="escape" or cur.kind=="range" or cur.kind=="drift": return null
	if cur.kind=="combat": return cur.at if not cur.st else null
	var pts:Array=cur.pts
	return pts[cur.i].p if cur.i<pts.size() else null

func update(dt:float,pp:Vector3,in_car:bool,car:Vehicle):
	beam.rotate_y(dt)
	_wanted(dt,pp,in_car,car)
	if not job.is_empty(): _job(dt,pp,in_car);return
	if cur.is_empty(): return
	if timer>0:
		timer-=dt
		if timer<=0: fail("خلص الوقت!");return
	var k:String=cur.kind
	match k:
		"seq","race","flight":
			var pts:Array=cur.pts;var pt:Dictionary=pts[cur.i]
			var p:Vector2=pt.p;var d:=Vector2(pp.x-p.x,pp.z-p.y).length()
			var r:=8.0 if k=="race" else (12.0 if k=="flight" else 5.0)
			if k=="flight" and pt.has("p3"): d=pp.distance_to(pt.p3)
			if d<r:
				if pt.has("hold"):
					hold+=dt
					if hold<float(pt.hold): return
				hold=0;cur.i+=1;main.sfx("check")
				if k=="flight" and cur.i>=pts.size() and car and absf(car.speed)>30: fail("هبوط جامد!");return
				_point()
		"chase":
			if not chase_car: return
			var d:=Vector2(pp.x-chase_car.position.x,pp.z-chase_car.position.z).length()
			if d<7 and in_car:
				hold+=dt
				if hold>2.0: chase_car.ai={};chase_car.speed=0;chase_car.parked=true;_done()
			else: hold=maxf(0,hold-dt*.5)
			if d>260: fail("الحرامي هرب!")
		"collect":
			var left:=0
			for it in items:
				var n:Node3D=it
				if not n.visible: continue
				n.rotate_y(dt*2)
				if Vector2(pp.x-n.position.x,pp.z-n.position.z).length()<3.5: n.visible=false;main.sfx("check")
				else: left+=1
			if left==0:
				if cur.has("after"):
					marker.visible=true;var a:Vector2=cur.after.p;marker.position=Vector3(a.x,0,a.y)
					if Vector2(pp.x-a.x,pp.z-a.y).length()<6: _done()
				else: _done()
		"combat":
			var r:String=main.weapons.combat_update(cur,dt)
			if cur.st: marker.visible=false
			if r=="ok": _done()
			elif r!="": fail(r)
		"drift":
			if drift_now()>=float(cur.need): _done()
		"range":
			if main.interiors.inside==null or main.interiors.inside.kind!="guns": fail("خرجت من الميدان")
		"escape":
			var near:=999.0
			for pc in police: near=minf(near,Vector2(pp.x-pc.position.x,pp.z-pc.position.z).length())
			if near>120: escape_t+=dt
			else: escape_t=0
			if escape_t>4 and stars>0: stars-=1;escape_t=0
			if stars<=0: _clear_police();_done()

func _done():
	var reward:int=int(cur.get("reward",0))
	if G.char_id=="lojeh": reward=int(reward*1.5)
	marker.visible=false;ring.visible=false
	var was_story:bool=cur.story;var def:Dictionary=cur.get("def",{})
	for it in items: it.queue_free()
	items.clear()
	if chase_car: main.cars.erase(chase_car);chase_car.queue_free();chase_car=null
	var gift:String=cur.get("gift","")
	var ch5i:int=int(cur.get("ch5",-1));var ch4i:int=int(cur.get("ch4",-1));var ch:int=int(cur.get("ch2",-1));var wmi:int=int(cur.get("wm",-1));var wki:int=int(cur.get("wk",-1));var loan:String=cur.get("loan","")
	if cur.kind=="combat": main.weapons.clear_enemies(true)
	cur={}
	G.add_money(reward)
	if was_story: G.story+=1
	if ch>=0: G.ch2=maxi(G.ch2,ch+1)
	if ch4i>=0: G.ch4=maxi(G.ch4,ch4i+1)
	if ch5i>=0: G.ch5=maxi(G.ch5,ch5i+1)
	if wmi>=0: G.wm=maxi(G.wm,wmi+1)
	if wki>=0: G.wk=maxi(G.wk,wki+1)
	if loan!="": main.msg_later("المسدس هدية!","صاحب المحل سابهولك · خلّي بالك منه",3.0)
	if gift!="" and Weapons.WDEF.has(gift):
		main.weapons.give(gift);main.msg_later(str(Weapons.WDEF[gift].n)+" هدية!","اتحطت في مخزن السلاح",3.0)
	elif gift!="" and not G.owned.has(gift): G.owned.append(gift)
	G.save_game()
	message.emit("المهمة خلصت!","+¥%s"%main.money_txt(reward))
	finished.emit(reward)
	if def.has("e"):
		if def.get("fw",false): main.fireworks_show(main.player.position+Vector3(30,0,-40),45.0)
		var fin:int=int(def.get("fin",0))
		main.dialog(def.e,func():
			if fin==1: main.msg("الفصل التاني خلص!","الفصل التالت مستنيك في البيت: الفرح!",4)
			if fin==2: main.msg("الفصل التالت خلص!","الفصل الرابع مستنيك: ليالي الياكوزا",4)
			if fin==3: main.msg("الفصل الرابع خلص!","إنت دلوقتي ملك ليل طوكيو",4)
			if fin==4: main.msg("الفصل الخامس خلص!","إنت دلوقتي ملك الأسفلت · التحديات في الموبايل مستنياك",4))
	elif def.has("make"):
		var probe:Dictionary=(def.make as Callable).call()
		if probe.has("end"): main.dialog(probe.end,null)

func done_now():
	if not cur.is_empty(): _done()

func fail(why:String):
	message.emit("المهمة فشلت",why)
	if not cur.is_empty() and cur.kind=="combat": main.weapons.clear_enemies(true)
	marker.visible=false;ring.visible=false
	for it in items: it.queue_free()
	items.clear()
	if chase_car: main.cars.erase(chase_car);chase_car.queue_free();chase_car=null
	if cur.get("kind","")=="escape": _clear_police()
	cur={};job={}

func _spawn_thief(k:="hazer"):
	var v:=Vehicle.new();main.world.add_child(v);v.setup(k,city);v.ai_init()
	var pp:Vector3=main.player.position
	# start on a lane near the player
	v.ai_init_near(pp,40.0,90.0)
	v.ai.cruise=19.0;chase_car=v;main.cars.append(v)

func _spawn_items():
	for pt in cur.pts:
		var n:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=.6;sm.height=1.4;n.mesh=sm
		var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(3,2.2,.5);n.material_override=m
		var p:Vector2=pt.p;n.position=Vector3(p.x,1.6,p.y);add_child(n);items.append(n)
		var l:=OmniLight3D.new();l.light_color=Color("#ffd23f");l.omni_range=8;l.light_energy=2;n.add_child(l)

func _start_escape():
	stars=3;escape_t=0
	var pp:Vector3=main.player.position
	for i in 3:
		var v:=Vehicle.new();main.world.add_child(v);v.setup("police",city)
		var a:=randf()*TAU;var p:=Vector2(pp.x+cos(a)*70,pp.z+sin(a)*70)
		for t in 20:
			if not city.solid(p.x,p.y,2): break
			a=randf()*TAU;p=Vector2(pp.x+cos(a)*70,pp.z+sin(a)*70)
		v.position=Vector3(p.x,0,p.y);v.h=atan2(pp.x-p.x,pp.z-p.y);v.set_meta("cop",true);police.append(v);main.cars.append(v)

func _clear_police():
	for v in police:
		main.cars.erase(v);v.queue_free()
	police.clear();stars=0

func police_drive(dt:float,pp:Vector3,wet:float):
	for v in police:
		var to:=Vector2(pp.x-v.position.x,pp.z-v.position.z)
		var want:=atan2(to.x,to.y);var diff:=wrapf(want-v.h,-PI,PI)
		var thr:=1.0 if to.length()>8 else 0.0
		v.drive(thr*.92,clampf(diff*2.0,-1,1),absf(diff)>1.2 and absf(v.speed)>12,dt,wet)

# ---- side jobs ----
func start_job():
	if active(): return
	var j:Dictionary=SIDEJOBS[randi()%SIDEJOBS.size()]
	var a:=_place_of(j.from);var b:=_place_of(j.to)
	job={"def":j,"stage":0,"p":a,"b":b,"txt":j.a,"t":0.0}
	marker.visible=true;marker.position=Vector3(a.x,0,a.y)
	message.emit("شغلانة: "+j.t,j.a)

func _place_of(k:String)->Vector2:
	if city.places.has(k) and not ["park"].has(k): return city.places[k]
	return city.spot(k)

func _job(dt:float,pp:Vector3,in_car:bool):
	var p:Vector2=job.p
	if Vector2(pp.x-p.x,pp.z-p.y).length()<6:
		if job.stage==0:
			job.stage=1;job.p=job.b;job.txt=job.def.b;var b:Vector2=job.b;marker.position=Vector3(b.x,0,b.y);main.sfx("check")
			message.emit(job.def.t,job.def.b)
		else:
			var pay:int=int(job.def.pay);G.add_money(pay);G.jobs_done+=1;G.save_game()
			message.emit("الشغلانة خلصت!","+¥%s"%main.money_txt(pay));job={};marker.visible=false

# ---- wanted level (shooting, hitting people): police cars chase you; at 3+ stars cops on foot shoot back
var busted_t:=0.0
var cop_t:=0.0
var lost_t:=0.0
func add_star(n:int):
	if main.get("online") and main.online.active: return
	if not cur.is_empty() and cur.kind=="escape": return
	var before:=stars;stars=mini(5,stars+n);lost_t=0
	if stars>before:
		message.emit("★".repeat(stars),"الشرطة بتدوّر عليك!")
		var pp:Vector3=main.player.position
		while police.size()<mini(4,stars):
			var v:=Vehicle.new();main.world.add_child(v);v.setup("police",city)
			var a:=randf()*TAU;var p:=Vector2(pp.x+cos(a)*80,pp.z+sin(a)*80)
			for t in 20:
				if not city.solid(p.x,p.y,2): break
				a=randf()*TAU;p=Vector2(pp.x+cos(a)*80,pp.z+sin(a)*80)
			v.position=Vector3(p.x,0,p.y);v.h=atan2(pp.x-p.x,pp.z-p.y);v.set_meta("cop",true);police.append(v);main.cars.append(v)

func clear_wanted():
	_clear_police()
	for e in main.weapons.enemies:
		if e.cop: e.hp=0;e.dead=true;e.dt=99.0

func _wanted(dt:float,pp:Vector3,in_car:bool,car:Vehicle):
	if stars<=0 or (not cur.is_empty() and cur.kind=="escape"): return
	if main.interiors.inside!=null: lost_t+=dt*2
	var near:=999.0
	for pc in police: near=minf(near,Vector2(pp.x-pc.position.x,pp.z-pc.position.z).length())
	if near>110: lost_t+=dt
	else: lost_t=maxf(0,lost_t-dt*.5)
	if lost_t>6: stars-=1;lost_t=0;message.emit("★".repeat(stars) if stars>0 else "الشرطة سابتك","")
	if stars<=0: clear_wanted();return
	# busted when a police car reaches you and you're not moving
	var slow:bool=not in_car or (car and absf(car.speed)<2)
	if near<5.5 and slow: busted_t+=dt
	else: busted_t=maxf(0,busted_t-dt)
	if busted_t>2.5:
		busted_t=0;var fee:=mini(G.money,maxi(500,int(G.money*.1)))
		G.add_money(-fee);clear_wanted();if not cur.is_empty(): fail("اتقبض عليك")
		message.emit("اتقبض عليك!","الغرامة ¥"+UI.money(fee));main.weapons.st().cur=0
		if main.player.car: main.player.exit_car()
		var h:Vector2=city.places.get("hospital",city.places.home);main.player.position=Vector3(h.x+4,city.ground_y(h.x+4,h.y),h.y)
		return
	# cops on foot with guns from 3 stars
	cop_t-=dt
	if stars>=3 and not in_car and cop_t<=0 and main.interiors.inside==null:
		cop_t=4.0;var n:=0
		for e in main.weapons.enemies:
			if e.cop and not e.dead: n+=1
		if n<3:
			for pc in police:
				var d:=Vector2(pp.x-pc.position.x,pp.z-pc.position.z).length()
				if d<70: main.weapons.spawn_thug(pc.position.x+2,pc.position.z+2,"pistol",{"cop":true,"alert":true,"hp":80});break
