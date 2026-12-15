class_name Net extends Node
# WebSocket client for the Tokyo Neon relay (server/relay.js): list servers, create one, join one by name (+ password),
# and pass messages between the host and the players.  All traffic is JSON text frames.

signal rooms_received(list:Array)
signal created(id:int)
signal joined(info:Dictionary)
signal peer_joined(id:int,nick:String)
signal peer_left(id:int)
signal got(from:int,d:Dictionary)
signal closed(reason:String)
signal kicked
signal failed(code:String,msg:String)
signal link_lost

# Set this to the address of your deployed relay (see server/README.md).  Players can also type their own in the online menu.
const DEFAULT_URL:=""      # e.g. "wss://my-relay.onrender.com"  (left empty on purpose: never send names / passwords to a server that isn't yours)

var ws:WebSocketPeer
var url:=""
var open:=false
var connecting:=false
var t_conn:=0.0
var my_id:=0
var host_id:=0
var room:=""
var players:={}            # id -> {nick}
var queue:Array=[]         # messages waiting for the socket to open
var ping_t:=0.0
var rtt:=0.0
var ping_sent:=0.0
var in_room:=false
var bytes_out:=0
var bytes_in:=0

static func norm(u:String)->String:
	u=u.strip_edges()
	if u=="": u=DEFAULT_URL
	if u=="": return ""
	if not (u.begins_with("ws://") or u.begins_with("wss://")):
		u=("ws://" if (u.begins_with("192.") or u.begins_with("10.") or u.begins_with("172.") or u.begins_with("localhost") or u.begins_with("127.")) else "wss://")+u
	return u

func connect_to(u:String)->bool:
	close()
	url=norm(u)
	if url=="":
		failed.emit("nourl","اكتب عنوان الريلاي في الخانة (شوف server/README.md)");return false
	ws=WebSocketPeer.new()
	ws.inbound_buffer_size=262144;ws.outbound_buffer_size=262144
	var err:=ws.connect_to_url(url)
	if err!=OK:
		failed.emit("conn","العنوان غلط أو مش مدعوم");ws=null;return false
	connecting=true;t_conn=0.0;open=false
	return true

func close():
	if ws:
		if open: _tx({"t":"leave"})
		ws.close()
	ws=null;open=false;connecting=false;in_room=false;my_id=0;host_id=0;room="";players={};queue=[]

func is_host()->bool: return in_room and my_id!=0 and my_id==host_id

func _tx(o:Dictionary):
	if not ws or not open:
		queue.append(o);return
	var s:=JSON.stringify(o);bytes_out+=s.length();ws.send_text(s)

func list_rooms(): _tx({"t":"list"})
func create_room(name:String,pass_:String,mx:int,nick:String,info:Dictionary={}): _tx({"t":"create","name":name,"pass":pass_,"max":mx,"nick":nick,"info":info})
func join_room(name:String,pass_:String,nick:String): _tx({"t":"join","name":name,"pass":pass_,"nick":nick})
func set_info(info:Dictionary): _tx({"t":"info","info":info})
func kick(id:int): _tx({"t":"kick","id":id})
func send_to(to:Variant,d:Dictionary): _tx({"t":"msg","to":to,"d":d})     # to: 0 = everybody else, "host", or an id

func _process(dt:float):
	if not ws: return
	ws.poll()
	var st:=ws.get_ready_state()
	if st==WebSocketPeer.STATE_CONNECTING:
		t_conn+=dt
		if t_conn>45.0:
			var was:=connecting;ws.close();ws=null;connecting=false
			if was: failed.emit("timeout","مقدرتش أوصل للريلاي (النت أو العنوان)")
		return
	if st==WebSocketPeer.STATE_OPEN:
		if not open:
			open=true;connecting=false
			for q in queue: _tx(q)
			queue=[]
		while ws!=null and ws.get_available_packet_count()>0:
			var raw:=ws.get_packet().get_string_from_utf8();bytes_in+=raw.length()
			var m=JSON.parse_string(raw)
			if typeof(m)==TYPE_DICTIONARY: _on(m)
		if ws==null: return
		ping_t+=dt
		if ping_t>4.0 and in_room:
			ping_t=0.0;ping_sent=Time.get_ticks_msec();_tx({"t":"ping"})
	elif st==WebSocketPeer.STATE_CLOSED:
		var was_open:=open or connecting or in_room
		ws=null;open=false;connecting=false;var was_in:=in_room;in_room=false
		if was_in: link_lost.emit()
		elif was_open: failed.emit("conn","مقدرتش أوصل للريلاي")

func _on(m:Dictionary):
	match str(m.get("t","")):
		"pong": rtt=float(Time.get_ticks_msec()-ping_sent)
		"rooms": rooms_received.emit(m.get("rooms",[]))
		"created":
			my_id=int(m.id);host_id=my_id;in_room=true;room=str(m.room.name);players={my_id:{"nick":""}}
			created.emit(my_id)
		"joined":
			my_id=int(m.id);host_id=int(m.host);in_room=true;room=str(m.room.name);players={}
			for p in m.players: players[int(p.id)]={"nick":str(p.nick)}
			joined.emit(m)
		"peer_join":
			players[int(m.id)]={"nick":str(m.nick)};peer_joined.emit(int(m.id),str(m.nick))
		"peer_left":
			players.erase(int(m.id));peer_left.emit(int(m.id))
		"msg":
			if typeof(m.get("d"))==TYPE_DICTIONARY: got.emit(int(m.from),m.d)
		"closed":
			in_room=false;closed.emit(str(m.get("reason","")))
		"kicked":
			in_room=false;kicked.emit()
		"err": failed.emit(str(m.get("code","")),str(m.get("msg","")))
