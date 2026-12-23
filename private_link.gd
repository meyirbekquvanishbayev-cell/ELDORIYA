extends RefCounted
const Invite=preload("res://invitation.gd")
var ws=WebSocketPeer.new()
var hello=[]
var code=""
var url=""
var sent=false
var last=0
var reason=""
var elapsed=0.
var last_move=Vector2.ZERO
var greeted=false

func connect_room(endpoint:String,mode:String,join_code:String,identity:String,nick:String,school:int,options=null) -> String:
	url=Invite.address(endpoint)
	if url.is_empty(): return "bad_server"
	if mode=="join" and not Invite.valid(join_code): return "room_unknown"
	hello=["hello",Invite.VERSION,mode,join_code,identity,nick,school]
	last=Time.get_ticks_msec()
	ws.inbound_buffer_size=262144
	ws.outbound_buffer_size=16384
	ws.max_queued_packets=64
	ws.heartbeat_interval=5.
	if ws.connect_to_url(url,options)!=OK: return "join_error"
	return ""

func poll(net,dt):
	ws.poll()
	var now=Time.get_ticks_msec()
	if ws.get_ready_state()==WebSocketPeer.STATE_CLOSED or now-last>15000:
		reason="link_down" if net.active else "join_error"
		return
	if ws.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	if not sent:
		ws.send_text(JSON.stringify(hello))
		hello.clear()
		sent=true
	var latest=PackedByteArray()
	var events=[]
	while ws.get_available_packet_count()>0:
		var data=ws.get_packet()
		last=now
		if not ws.was_string_packet():
			if greeted: latest=data
			continue
		var msg=JSON.parse_string(data.get_string_from_utf8())
		if not msg is Array or msg.size()<2: continue
		if msg[0]=="error" and msg[1] in Invite.ERRORS:
			reason=msg[1]
			return
		if msg[0]=="welcome" and not greeted and msg[1] is String and Invite.valid(msg[1]):
			greeted=true
			code=msg[1]
		if msg[0]=="event" and msg.size()==3 and msg[1] is String and msg[2] is Array and greeted:
			events.append(msg)
	if not latest.is_empty():
		var frame=net.unpack(latest)
		if frame.is_empty() or not frame.me is Dictionary or not frame.party is Array or frame.party.size()>8:
			reason="version_mismatch"
			return
		net.active=true
		net.snapshot=frame
		net.changed.emit(frame)
		if net.private_link!=self: return
	if not net.active: return
	for event in events:
		net.notice.emit(event[1],event[2])
	elapsed+=dt
	if last_move.distance_to(net.input_dir)>.05 or elapsed>.11 or (last_move!=Vector2.ZERO and net.input_dir==Vector2.ZERO):
		ws.send_text(JSON.stringify(["m",net.input_dir.x,net.input_dir.y]))
		elapsed=0.
		last_move=net.input_dir

func action(cmd,arg):
	if ws.get_ready_state()==WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(["a",cmd,arg]))

func stop():
	ws.close(1000,"bye")
	ws.poll()
