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
var arm:=0.0      # armour 0..100
var med:=0        # med kits
var kills:=0
var wm:=0         # gun-shop missions done
var ch2:=0        # chapter 2/3 missions done
var fest_seen:=-1
var settings:={"quality":"high","music":1.0}
const SAVE:="user://tokyo_neon_save.json"

func _ready():
	load_game()
	if OS.has_feature("mobile") and not settings.has("set"):
		settings.quality="mid"

func save_game():
	var d:={"money":money,"minute":minute,"day":day,"story":story,"char":char_id,"owned":owned,"jobs":jobs_done,"settings":settings,"wp":wp,"arm":arm,"med":med,"kills":kills,"wm":wm,"ch2":ch2,"hp":hp}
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
	var s=d.get("settings",{})
	if typeof(s)==TYPE_DICTIONARY: settings.merge(s,true)

func add_money(v:int):
	money+=v

func hour()->float: return minute/60.0
func is_night()->bool: return minute<6.0*60 or minute>19.0*60
func clock_text()->String:
	var dn:=["الاتنين","التلات","الأربع","الخميس","الجمعة","السبت","الحد"]
	return "%s %02d:%02d" % [dn[day%7],int(minute/60)%24,int(minute)%60]
