extends Node
# Global state (autoload "G"): save data, money, clock, settings.
var money:int=5000
var minute:float=19.0*60.0   # minutes since midnight
var day:int=0
var story:int=0
var char_id:String="zigoon"
var owned:Array=["kiri"]
var jobs_done:int=0
var stars:int=0
var hp:float=100.0
var wp:={"own":{},"sl":["",""],"cur":0}   # weapons: owned {k:{mg,am}}, 2 slots, current (0 = fists)
var wp_keep=null  # online: the player's real weapons while the session loadout is in `wp` (what gets saved)
var arm:=0.0      # armour 0..100
var med:=0        # med kits
var kills:=0
var wm:=0         # gun-shop missions done
var ch2:=0        # chapter 2/3 missions done
var fest_seen:=-1
var settings:={"quality":"high","music":1.0}
# v3 ("big update")
var cats:Array=[]       # lucky cats found (indices)
var lan:Array=[]        # hidden lanterns found (indices)
var props:Array=[]      # properties owned (keys)
var ach:Array=[]        # achievements unlocked (keys)
var tune:Dictionary={}  # car key -> {eng:0..3, nitro:bool, neon:"#hex"|"" , paint:"#hex"|""}
var stat:Dictionary={"taxi":0,"deliv":0,"drift":0.0,"dist":0.0,"earned":0,"photos":0,"nitro":0.0,"top":0.0,"cats":0,"cams":0,"gold":0}
var races:Dictionary={}   # race / drift challenge key -> best medal (0 bronze .. 2 gold)
var ch5:int=0           # chapter 5 missions done
var wk:int=0            # street stories (phone) done
var ch4:int=0           # chapter 4 missions done
var radio:int=0         # radio station (0 = off)
var daily:String=""     # last daily reward date
var streak:int=0
var ver:int=0           # last "what's new" seen
var last_pay_day:int=-1
const SAVE:="user://tokyo_neon_save.json"

func _ready():
	load_game()
	if OS.has_feature("mobile") and not settings.has("set"):
		settings.quality="mid"

func save_game():
	var d:={"money":money,"minute":minute,"day":day,"story":story,"char":char_id,"owned":owned,"jobs":jobs_done,"settings":settings,"wp":(wp_keep if wp_keep!=null else wp),"arm":arm,"med":med,"kills":kills,"wm":wm,"ch2":ch2,"hp":hp,
		"cats":cats,"lan":lan,"props":props,"ach":ach,"tune":tune,"stat":stat,"ch4":ch4,"ch5":ch5,"wk":wk,"races":races,"radio":radio,"daily":daily,"streak":streak,"ver":ver,"lpd":last_pay_day}
	var f:=FileAccess.open(SAVE,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d))

func load_game():
	if not FileAccess.file_exists(SAVE): return
	var f:=FileAccess.open(SAVE,FileAccess.READ)
	if not f: return
	var d=JSON.parse_string(f.get_as_text())
	if typeof(d)!=TYPE_DICTIONARY: return
	money=int(d.get("money",money));minute=float(d.get("minute",minute));day=int(d.get("day",0))
	story=int(d.get("story",0));char_id=str(d.get("char","zigoon"));owned=d.get("owned",owned);jobs_done=int(d.get("jobs",0))
	var w=d.get("wp",null)
	if typeof(w)==TYPE_DICTIONARY and w.has("own"): wp=w;wp.cur=int(wp.get("cur",0))
	arm=float(d.get("arm",0));med=int(d.get("med",0));kills=int(d.get("kills",0));wm=int(d.get("wm",0));ch2=int(d.get("ch2",0));hp=maxf(30,float(d.get("hp",100)))
	cats=d.get("cats",[]);lan=d.get("lan",[]);props=d.get("props",[]);ach=d.get("ach",[]);ch4=int(d.get("ch4",0));ch5=int(d.get("ch5",0));wk=int(d.get("wk",0));radio=int(d.get("radio",0))
	daily=str(d.get("daily",""));streak=int(d.get("streak",0));ver=int(d.get("ver",0));last_pay_day=int(d.get("lpd",-1))
	var rc=d.get("races",{})
	if typeof(rc)==TYPE_DICTIONARY: races=rc
	var tu=d.get("tune",{})
	if typeof(tu)==TYPE_DICTIONARY: tune=tu
	var stt=d.get("stat",{})
	if typeof(stt)==TYPE_DICTIONARY: stat.merge(stt,true)
	var s=d.get("settings",{})
	if typeof(s)==TYPE_DICTIONARY: settings.merge(s,true)

func add_money(v:int):
	money+=v
	if v>0: stat.earned=int(stat.get("earned",0))+v

func reset_v3():
	cats=[];lan=[];props=[];ach=[];tune={};ch4=0;ch5=0;wk=0;races={};radio=0;last_pay_day=-1
	stat={"taxi":0,"deliv":0,"drift":0.0,"dist":0.0,"earned":0,"photos":0,"nitro":0.0,"top":0.0,"cats":0,"cams":0,"gold":0}

func hour()->float: return minute/60.0
func is_night()->bool: return minute<6.0*60 or minute>19.0*60
func clock_text()->String:
	var dn:=["الاتنين","التلات","الأربع","الخميس","الجمعة","السبت","الحد"]
	return "%s %02d:%02d" % [dn[day%7],int(minute/60)%24,int(minute)%60]
