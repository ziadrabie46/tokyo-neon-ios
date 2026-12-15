class_name OnlineUI extends RefCounted
# Menus of the online mode: create a server (name + optional password), join one by name, the in-game hub
# (players / activities / chat / more) and the results card.  Panels use main._panel() so the world keeps running behind them.

var on:Online
var main:Node
var st:Label
var rooms_box:VBoxContainer
var acts_box:VBoxContainer
var f_name:LineEdit
var f_pass:LineEdit
var f_nick:LineEdit
var f_relay:LineEdit
var form:=""
var max_pl:=8
var cat:="race"
var tab:="players"
var sel_mods:Array=[]
var q:=""
var res_open:=false
var chat_in:LineEdit
var mod_btns:={}
var v_name:=""
var v_pass:=""
var v_nick:=""
var v_relay:=""

func setup(o:Online,m:Node):
	on=o;main=m
	on.status.connect(_status)
	on.session_changed.connect(_session)
	on.net.rooms_received.connect(_rooms)

func _valid(n:Variant)->bool: return is_instance_valid(n)

func _status(text:String,good:bool):
	if _valid(st):
		st.text=text;st.add_theme_color_override("font_color",UI.GREEN if good else Color("#ff6a6a"))
	elif on.active: main.msg(text,"",1.8)

func _session():
	if on.active and form!="":
		form="";main._close_panel()

func _def_nick()->String:
	var n:=str(G.settings.get("nick",""))
	return n if n!="" else str(Chars.PCH[G.char_id].name)

# ---------------------------------------------------------------- widgets
func _field(box:Control,lab:String,ph:String,text:="",secret:=false,mx:=24)->LineEdit:
	UI.fonts()
	var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",10);box.add_child(hb)
	var le:=LineEdit.new();le.text=text;le.placeholder_text=ph;le.secret=secret;le.max_length=mx;le.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	le.custom_minimum_size=Vector2(0,40);le.add_theme_font_override("font",UI.font_b);le.add_theme_font_size_override("font_size",16)
	var sb:=UI.box(Color("#24252a"),4,12,6,Color(1,1,1,.14),1)
	le.add_theme_stylebox_override("normal",sb);le.add_theme_stylebox_override("focus",UI.box(Color("#2c2d33"),4,12,6,UI.GOLD,1));le.add_theme_stylebox_override("read_only",sb)
	le.add_theme_color_override("font_color",Color.WHITE);le.add_theme_color_override("font_placeholder_color",Color(1,1,1,.32));le.add_theme_color_override("caret_color",UI.GOLD)
	le.alignment=HORIZONTAL_ALIGNMENT_RIGHT;le.select_all_on_focus=true
	hb.add_child(le)
	var l:=UI.label(lab,14,UI.SUB,1);l.custom_minimum_size=Vector2(104,0);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hb.add_child(l)
	return le

func _title(box:Control,t:String):
	var l:=UI.label(t,13,UI.GOLD,2);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;box.add_child(l)

func _note(box:Control,t:String,col:=UI.SUB):
	var l:=UI.label(t,13,col,1);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(l)

func _status_label(box:Control):
	st=UI.label("",14,UI.SUB,2);st.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;st.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(st)

func _keep():
	if _valid(f_name): v_name=f_name.text
	if _valid(f_pass): v_pass=f_pass.text
	if _valid(f_nick): v_nick=f_nick.text
	if _valid(f_relay): v_relay=f_relay.text

func _pill_style(b:Button,on_:bool):
	var n:=UI.box(UI.GOLD if on_ else Color("#24252a"),4,12,4,Color(1,1,1,.1),0 if on_ else 1)
	b.add_theme_stylebox_override("normal",n);b.add_theme_stylebox_override("pressed",n);b.add_theme_stylebox_override("hover",UI.box(UI.GOLD.lightened(.1) if on_ else Color("#2e2f35"),4,12,4))
	var fc:=Color("#111") if on_ else Color.WHITE
	for k in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(k,fc)

# ---------------------------------------------------------------- entry
func open_menu():
	if on.active: open_hub();return
	form=""
	var box:VBoxContainer=main._panel("أونلاين","العب مع صحابك على النت: سباقات، مطاردات، ضرب نار وأكتر من 100 نشاط")
	box.add_child(UI.mb("اعمل سيرفر","سمّيه واحط كلمة سر لو عايز",open_host,true))
	box.add_child(UI.mb("ادخل سيرفر","اكتب اسمه وكلمة السر لو عليه",open_join))
	box.add_child(UI.mb("إيه اللي جوه؟","%d نشاط · %d مود"%[OCat.all().size(),OCat.MODS.size()],open_info))
	_note(box,"السيرفر بيشتغل على جهاز المضيف، واللاعبين بيتقابلوا عن طريق ريلاي على النت (شوف server/README.md).")

func open_info():
	var box:VBoxContainer=main._panel("إيه اللي جوه الأونلاين؟","كل نشاط ليه وصف ومودات مقترحة، والمضيف بيختار ويضيف مودات")
	_title(box,"النشاطات (%d)"%OCat.all().size())
	for c in OCat.CAT_ORDER:
		var L:Array=OCat.by_cat(c)
		if L.is_empty(): continue
		var names:=[]
		for a in L.slice(0,4): names.append(str(a.n))
		box.add_child(UI.row(str(OCat.CATS[c]),"%s…"%"، ".join(names),"%d"%L.size(),"",Callable()))
	_title(box,"المودات (%d)"%OCat.MODS.size())
	var names2:=[]
	for m in OCat.MODS: names2.append(str(m.n))
	_note(box,"، ".join(names2),Color("#c8c9cc"))
	box.add_child(UI.pill("رجوع",open_menu))

# ---------------------------------------------------------------- create a server
func open_host():
	_keep();form="host"
	var box:VBoxContainer=main._panel("اعمل سيرفر","انت المضيف: جهازك هو الحكم والريلاي بيوصّل الناس بيك. الاسم لازم يكون مميز.")
	f_nick=_field(box,"اسمك","اسم اللاعب",v_nick if v_nick!="" else _def_nick(),false,16)
	f_name=_field(box,"اسم السيرفر","مثلاً: سباق الشلة",v_name if v_name!="" else str(G.settings.get("srv","")),false,24)
	f_pass=_field(box,"كلمة السر","سيبها فاضية لو السيرفر مفتوح",v_pass,true,32)
	var mr:=HBoxContainer.new();mr.add_theme_constant_override("separation",10);box.add_child(mr)
	mr.add_child(UI.seg([["4","٤"],["8","٨"],["12","١٢"],["16","١٦"]],str(max_pl),func(k): _keep();max_pl=int(k);open_host()))
	var msp:=Control.new();msp.size_flags_horizontal=Control.SIZE_EXPAND_FILL;mr.add_child(msp)
	var ml:=UI.label("أقصى عدد لاعبين",14,UI.SUB,1);ml.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;mr.add_child(ml)
	_status_label(box)
	var b:=UI.pill("ابدأ السيرفر",_do_host,true);b.custom_minimum_size=Vector2(0,44);box.add_child(b)
	f_relay=_field(box,"عنوان الريلاي","سيبه فاضي للعنوان الافتراضي",v_relay if v_relay!="" else str(G.settings.get("relay","")),false,120)
	box.add_child(UI.pill("رجوع",func(): _keep();form="";open_menu()))

func _do_host():
	_keep()
	if v_name.strip_edges()=="": _status("اكتب اسم للسيرفر",false);return
	G.settings["relay"]=v_relay.strip_edges();G.settings["srv"]=v_name.strip_edges();G.save_game()
	_status("بنوصل للريلاي…",true)
	on.host_server(v_name,v_pass,max_pl,v_nick)

# ---------------------------------------------------------------- join a server
func open_join():
	_keep();form="join"
	var box:VBoxContainer=main._panel("ادخل سيرفر","اكتب اسم السيرفر بالظبط (وكلمة السر لو عليه قفل) أو اختار من اللي مفتوح.")
	f_nick=_field(box,"اسمك","اسم اللاعب",v_nick if v_nick!="" else _def_nick(),false,16)
	f_name=_field(box,"اسم السيرفر","اسم السيرفر",v_name,false,24)
	f_pass=_field(box,"كلمة السر","لو السيرفر عليه كلمة سر",v_pass,true,32)
	_status_label(box)
	var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",8);box.add_child(hb)
	var b:=UI.pill("ادخل",_do_join,true);b.custom_minimum_size=Vector2(140,44);hb.add_child(b)
	var r:=UI.pill("السيرفرات المفتوحة",_refresh_rooms);r.custom_minimum_size=Vector2(0,44);r.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hb.add_child(r)
	f_relay=_field(box,"عنوان الريلاي","سيبه فاضي للعنوان الافتراضي",v_relay if v_relay!="" else str(G.settings.get("relay","")),false,120)
	rooms_box=VBoxContainer.new();rooms_box.add_theme_constant_override("separation",6);box.add_child(rooms_box)
	box.add_child(UI.pill("رجوع",func(): _keep();form="";on.net.close();open_menu()))

func _do_join():
	_keep()
	if v_name.strip_edges()=="": _status("اكتب اسم السيرفر",false);return
	G.settings["relay"]=v_relay.strip_edges();G.save_game()
	_status("بندخل السيرفر…",true)
	on.join_server(v_name,v_pass,v_nick)

func _refresh_rooms():
	_keep();G.settings["relay"]=v_relay.strip_edges()
	_status("بنجيب السيرفرات…",true)
	if on.net.connect_to(on.url()): on.net.list_rooms()

func _rooms(list:Array):
	if not _valid(rooms_box): return
	for c in rooms_box.get_children(): c.queue_free()
	if list.is_empty():
		_status("مفيش سيرفرات مفتوحة دلوقتي",true);return
	_status("%d سيرفر"%list.size(),true)
	for r in list:
		var inf:Dictionary=r.get("info",{}) if typeof(r.get("info",{}))==TYPE_DICTIONARY else {}
		var note:="المضيف: %s · %d/%d لاعب"%[str(r.get("host","")),int(r.get("players",0)),int(r.get("max",0))]
		if str(inf.get("a",""))!="": note+=" · بيلعبوا: "+str(inf.a)
		var nm:=str(r.get("name",""));var locked:=bool(r.get("locked",false))
		rooms_box.add_child(UI.row(nm,note+(" · مقفول بكلمة سر" if locked else ""),"","كلمة السر" if locked else "ادخل",func():
			f_name.text=nm
			if locked: f_pass.grab_focus()
			else: _do_join(),true))

# ---------------------------------------------------------------- hub (inside a server)
func open_hub(t:=""):
	if not on.active: open_menu();return
	form="";if t!="": tab=t
	var np:int=on.net.players.size()
	var sub:="%d لاعب%s · %s"%[np," · انت المضيف" if on.is_host else "",("بيلعبوا: "+str(on.A.get("n","")) if on.ph!="idle" and not on.A.is_empty() else "فسحة")]
	var box:VBoxContainer=main._panel("أونلاين · "+on.server_name,sub)
	box.add_child(UI.seg([["players","اللاعبين"],["acts","النشاطات"],["chat","الشات"],["more","أكتر"]],tab,func(k): _keep_hub();tab=str(k);open_hub()))
	match tab:
		"players": _tab_players(box)
		"acts": _tab_acts(box)
		"chat": _tab_chat(box)
		_: _tab_more(box)

func _keep_hub(): pass

func _tab_players(box:VBoxContainer):
	var ids:Array=on.net.players.keys();ids.sort()
	for id in ids:
		var nk:=on._nick_of(int(id));var tags:=[]
		if int(id)==on.net.host_id: tags.append("المضيف")
		if int(id)==on.my_id: tags.append("إنت")
		var note:=" · ".join(tags)
		if on.ph!="idle" and on.S.has("sc"): note+=(" · " if note!="" else "")+"نقط %d"%on._sc_of(int(id))
		var kick:=on.is_host and int(id)!=on.my_id
		var i:=int(id)
		box.add_child(UI.row(nk,note,"","اطرد" if kick else "",func(): on.net.kick(i);main._close_panel(),true,null,false))
	if on.is_host: _note(box,"بلّغ صحابك باسم السيرفر "+"«%s»"%on.server_name+(" وكلمة السر «%s»"%on.server_pass if on.server_pass!="" else " (مفتوح من غير كلمة سر)"))
	else: _note(box,"المضيف هو اللي بيبدأ الأنشطة. اقترح عليه من تاب النشاطات.")

func _tab_acts(box:VBoxContainer):
	var host:=on.is_host
	if on.ph!="idle" and not on.A.is_empty():
		box.add_child(UI.row("شغّال: "+str(on.A.n),str(on.A.d),"","وقّف" if host else "",func(): on.stop_activity();main._close_panel(),true,null,false))
	if host:
		var hb:=HBoxContainer.new();hb.add_theme_constant_override("separation",8);box.add_child(hb)
		var sur:=UI.pill("مفاجأة",_surprise,true);sur.custom_minimum_size=Vector2(0,40);hb.add_child(sur)
		var au:=UI.pill("تلقائي: "+("شغال" if on.H and on.H.auto else "مقفول"),func(): if on.H: on.H.auto=not on.H.auto;open_hub());au.custom_minimum_size=Vector2(0,40);hb.add_child(au)
		var cl:=UI.pill("امسح المودات",func(): sel_mods=[];open_hub());cl.custom_minimum_size=Vector2(0,40);hb.add_child(cl)
		_title(box,"المودات (اختياري · بتتضاف على النشاط)")
		var mf:=HFlowContainer.new();mf.add_theme_constant_override("h_separation",6);mf.add_theme_constant_override("v_separation",6);box.add_child(mf)
		mod_btns={}
		for m in OCat.MODS:
			var id:=str(m.id);var b:=UI.button(str(m.n),func(): _toggle_mod(id),13);b.custom_minimum_size=Vector2(0,32);_pill_style(b,sel_mods.has(id));mf.add_child(b);mod_btns[id]=b
	_title(box,"النشاطات")
	var cf:=HFlowContainer.new();cf.add_theme_constant_override("h_separation",6);cf.add_theme_constant_override("v_separation",6);box.add_child(cf)
	for c in OCat.CAT_ORDER:
		var cc:String=c;var n:=OCat.by_cat(cc).size()
		if n==0: continue
		var b:=UI.button("%s %d"%[str(OCat.CATS[cc]),n],func(): cat=cc;q="";open_hub(),13);b.custom_minimum_size=Vector2(0,32);_pill_style(b,cat==cc and q=="");cf.add_child(b)
	var se:=LineEdit.new();UI.fonts();se.placeholder_text="دوّر على نشاط…";se.text=q;se.custom_minimum_size=Vector2(0,38);se.add_theme_font_override("font",UI.font_b);se.add_theme_font_size_override("font_size",15)
	se.add_theme_stylebox_override("normal",UI.box(Color("#24252a"),4,12,6,Color(1,1,1,.14),1));se.add_theme_stylebox_override("focus",UI.box(Color("#2c2d33"),4,12,6,UI.GOLD,1))
	se.add_theme_color_override("font_placeholder_color",Color(1,1,1,.32));se.alignment=HORIZONTAL_ALIGNMENT_RIGHT
	se.text_changed.connect(func(t:String): q=t;_fill_acts());box.add_child(se)
	acts_box=VBoxContainer.new();acts_box.add_theme_constant_override("separation",6);box.add_child(acts_box)
	_fill_acts()

func _toggle_mod(id:String):
	if sel_mods.has(id): sel_mods.erase(id)
	else: sel_mods.append(id)
	if mod_btns.has(id) and _valid(mod_btns[id]): _pill_style(mod_btns[id],sel_mods.has(id))

func _fill_acts():
	if not _valid(acts_box): return
	for c in acts_box.get_children(): c.queue_free()
	var L:Array=[]
	if q.strip_edges()!="":
		var qq:=q.strip_edges()
		for a in OCat.all(): if str(a.n).contains(qq) or str(a.d).contains(qq): L.append(a)
	else: L=OCat.by_cat(cat)
	if L.is_empty(): _note(acts_box,"مفيش نتايج");return
	var np:int=on.net.players.size()
	for a in L:
		var id:=str(a.id);var mn:=int(a.min)
		var note:=str(a.d)+" · %d د"%int(ceilf(float(a.t)/60.0))
		if mn>1: note+=" · من %d لاعبين"%mn
		if not (a.mods as Array).is_empty():
			var mm:=[]
			for m in a.mods: mm.append(OCat.mod_name(str(m)))
			note+=" · "+"، ".join(mm)
		var ok:=np>=mn
		if on.is_host: acts_box.add_child(UI.row(str(a.n),note,"","ابدأ" if ok else "محتاج %d"%mn,func(): _start(id),ok,null,true))
		else: acts_box.add_child(UI.row(str(a.n),note,"","اقترح",func(): on.send_chat("اقتراح: "+str(OCat.get_act(id).n)),true,null,false))

func _start(id:String):
	if on.start_activity(id,sel_mods): main._close_panel()

func _surprise():
	var all:=OCat.all();var np:int=on.net.players.size();var c:=[]
	for a in all: if int(a.min)<=np and str(a.cat)!="free": c.append(a)
	if c.is_empty(): return
	var a:Dictionary=c[randi()%c.size()]
	var m:=[]
	var pool:Array=OCat.MODS.duplicate();pool.shuffle()
	for i in randi()%3: m.append(str(pool[i].id))
	if on.start_activity(str(a.id),m): main.msg("مفاجأة: "+str(a.n),"، ".join(m.map(func(x): return OCat.mod_name(str(x)))),2.4);main._close_panel()

func _tab_chat(box:VBoxContainer):
	var L:Array=on.chat_log.slice(maxi(0,on.chat_log.size()-12))
	if L.is_empty(): _note(box,"لسه مفيش كلام. قول حاجة!")
	for m in L:
		var l:=UI.label("%s: %s"%[str(m.n),str(m.m)],15,UI.GOLD if bool(m.me) else Color.WHITE,1);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(l)
	var qf:=HFlowContainer.new();qf.add_theme_constant_override("h_separation",6);qf.add_theme_constant_override("v_separation",6);box.add_child(qf)
	for t in ["يلا بينا!","GG","استنوني","ههههه","تعالوا هنا","حلو!","ياه!"]:
		var tt:String=t;var b:=UI.button(tt,func(): on.send_chat(tt);open_hub("chat"),14);b.custom_minimum_size=Vector2(0,34);_pill_style(b,false);qf.add_child(b)
	chat_in=_field(box,"رسالة","اكتب رسالة…","",false,80)
	chat_in.text_submitted.connect(func(t:String): on.send_chat(t);open_hub("chat"))
	var sb:=UI.pill("ابعت",func(): on.send_chat(chat_in.text);open_hub("chat"),true);box.add_child(sb)

func _tab_more(box:VBoxContainer):
	_note(box,"السيرفر: %s · اللاعبين: %d · البنج: %d مللي"%[on.server_name,on.net.players.size(),int(on.net.rtt)])
	if on.is_host:
		_note(box,"كلمة السر: %s"%(on.server_pass if on.server_pass!="" else "مفيش (مفتوح)"))
		var lb:=UI.pill("اقفل السيرفر",func(): main._close_panel();on.leave("قفلت السيرفر"));lb.custom_minimum_size=Vector2(0,44);box.add_child(lb)
	else:
		var lb2:=UI.pill("اخرج من السيرفر",func(): main._close_panel();on.leave("خرجت من السيرفر"));lb2.custom_minimum_size=Vector2(0,44);box.add_child(lb2)
	box.add_child(UI.pill("ارجع للّعبة",func(): main._close_panel(),true))
	_note(box,"الخريطة: M · الشات: T · قايمة الأونلاين: Esc أو الموبايل")

# ---------------------------------------------------------------- results
func show_results(d:Dictionary,mine:int):
	var a:=OCat.get_act(str(d.get("a","")))
	var box:VBoxContainer=main._panel("النتيجة · "+str(a.get("n","")),("خلصت: "+_why(str(d.get("why","")))))
	res_open=true
	var names:Dictionary=d.get("names",{});var rw:Dictionary=d.get("rw",{})
	var i:=0
	for r in d.get("rk",[]):
		i+=1;var id:=int(r[0]);var nk:=str(names.get(str(id),on._nick_of(id)))
		var pay:=int(rw.get(str(id),0))
		var me:=id==on.my_id
		var ttl:String="%d. %s%s"%[i,nk,(" (إنت)" if me else "")]
		var sub2:String=str(r[2])
		if sub2=="": sub2="%d نقطة"%int(r[1])
		var prz:String=""
		if pay>0: prz="+¥"+UI.money(pay)
		box.add_child(UI.row(ttl,sub2,prz,"",Callable()))
	if mine>0: _note(box,"كسبت ¥%s"%UI.money(mine),UI.GREEN)
	_note(box,"الجولة الجاية قريب… دوس «تمام» عشان ترجع للّعبة")
	var pb:Control=main.panel_box
	if pb: pb.tree_exited.connect(func(): res_open=false)

func close_results():
	if res_open and main.panel_box!=null: main._close_panel()
	res_open=false

func _why(w:String)->String:
	match w:
		"time": return "الوقت خلص"
		"all": return "الكل وصل"
		"grace": return "انتهى وقت السماح"
		"kills": return "حد وصل للهدف"
		"ladder": return "حد خلّص السلاسل"
		"empty": return "مفيش لاعبين"
		"rounds": return "الجولات خلصت"
	return "الجولة انتهت"
