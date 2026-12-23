extends Node
## One authoritative simulation per live invitation. TCP and TLS remain on
## this node. Each detached Session owns its guild, saves, combat and rewards.
const Net=preload("res://session.gd")
const Invite=preload("res://invitation.gd")
const MAX_SOCKETS=160
const MAX_LIVE=16
const MAX_ROOMS=256
const IDLE=300.
var listener=TCPServer.new()
var tls_options
var connections={}
var matches={}
var root_path=""
var next_id=100
var port=0
var ratelimit={}
var started=false

func launch() -> Error:
	var raw_port=OS.get_environment("ELDORIA_PORT")
	if raw_port.is_empty(): raw_port=OS.get_environment("PORT")
	var n=8443 if raw_port.is_empty() else int(raw_port)
	if n<1 or n>65535: return ERR_INVALID_PARAMETER
	var base=OS.get_environment("ELDORIA_DATA")
	if base.is_empty(): base="user://private"
	var crt=OS.get_environment("ELDORIA_TLS_CERT")
	var key_file=OS.get_environment("ELDORIA_TLS_KEY")
	var options=null
	if not crt.is_empty() or not key_file.is_empty():
		var cert=X509Certificate.new()
		var key=CryptoKey.new()
		if crt.is_empty() or key_file.is_empty() or cert.load(crt)!=OK or key.load(key_file)!=OK:
			return ERR_INVALID_DATA
		options=TLSOptions.server(key,cert)
	return start(n,base,options)

func start(n:int,base:String,options=null) -> Error:
	root_path=ProjectSettings.globalize_path(base)
	if not root_path.is_absolute_path(): return ERR_INVALID_PARAMETER
	if DirAccess.make_dir_recursive_absolute(root_path)!=OK: return ERR_CANT_CREATE
	tls_options=options
	var result=listener.listen(n,"0.0.0.0" if options else "127.0.0.1")
	if result!=OK: return result
	port=listener.get_local_port()
	started=true
	print("Eldoria 0.9  ", "WSS" if options else "WS loopback","  ",port,"  /  8 players per room")
	return OK

func _ready():
	set_physics_process(true)

func _physics_process(dt):
	if not started: return
	var now=Time.get_ticks_msec()
	for j in 8:
		if not listener.is_connection_available(): break
		var tcp=listener.take_connection()
		if not tcp: continue
		var ip=tcp.get_connected_host()
		if connections.size()>=MAX_SOCKETS or not allowed(ip,now):
			tcp.disconnect_from_host()
			continue
		next_id+=1
		tcp.set_no_delay(true)
		var item={"id":next_id,"tcp":tcp,"ssl":null,"ws":null,"room":"","last":now,"window":now,"limit":0,"closing":false,"end":0}
		connections[next_id]=item
		if tls_options:
			item.ssl=StreamPeerTLS.new()
			if item.ssl.accept_stream(tcp,tls_options)!=OK: drop(item)
		else: begin_socket(item,tcp)
	for id in connections.keys():
		if connections.has(id): pump(connections[id],now)
	for code in matches.keys():
		var arena=matches[code]
		var net=arena.net
		if net.sim.players.is_empty():
			arena.wait+=dt
			if arena.wait>IDLE: release(code)
			continue
		arena.wait=0.
		net.sim.tick(minf(dt,.1))
		net.sync_time+=dt
		net.persist_time+=dt
		if net.sync_time>=.067:
			net.sync_time=0.
			broadcast_room(net)
		if net.persist_time>=.6:
			net.persist_time=0.
			net._flush_absent()
			for id in net.sim.dirty.keys(): net.save_player(id)

func allowed(ip:String,now:int) -> bool:
	if ratelimit.size()>512:
		for addr in ratelimit.keys():
			if now-ratelimit[addr][0]>30000: ratelimit.erase(addr)
	if not ratelimit.has(ip) and ratelimit.size()>512: return false
	var rec=ratelimit.get(ip,[now,0])
	if now-rec[0]>30000: rec=[now,0]
	rec[1]+=1
	ratelimit[ip]=rec
	return rec[1]<=60

func begin_socket(item,stream):
	var ws=WebSocketPeer.new()
	ws.inbound_buffer_size=8192
	ws.outbound_buffer_size=131072
	ws.max_queued_packets=48
	ws.heartbeat_interval=5.
	item.ws=ws
	if ws.accept_stream(stream)!=OK: drop(item)

func pump(item,now):
	if item.closing and now>=item.end:
		drop(item)
		return
	if now-item.last>(22000 if item.room else 12000):
		drop(item)
		return
	if not item.ws:
		item.ssl.poll()
		match item.ssl.get_status():
			StreamPeerTLS.STATUS_CONNECTED: begin_socket(item,item.ssl)
			StreamPeerTLS.STATUS_HANDSHAKING: pass
			_: drop(item)
		return
	var ws=item.ws
	ws.poll()
	if ws.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		drop(item)
		return
	if ws.get_ready_state()!=WebSocketPeer.STATE_OPEN or item.closing: return
	if now-item.window>=1000:
		item.window=now
		item.limit=0
	for j in 20:
		if ws.get_available_packet_count()==0: break
		var raw=ws.get_packet()
		item.limit+=1
		if not ws.was_string_packet() or raw.size()>768 or item.limit>80:
			reject(item,"join_error")
			break
		var payload=JSON.new()
		if payload.parse(raw.get_string_from_utf8())!=OK:
			reject(item,"join_error")
			break
		var obj=payload.data
		if not obj is Array or obj.is_empty() or not obj[0] is String:
			reject(item,"join_error")
			break
		item.last=now
		if item.room.is_empty(): enter(item,obj)
		else: intent(item,obj)
		if item.closing: break

func reject(item,why):
	item.closing=true
	item.end=Time.get_ticks_msec()+700
	item.ws.send_text(JSON.stringify(["error",why]))

func room_path(code:String):
	return root_path.path_join(code.sha256_text())

func open_arena(code:String):
	if matches.has(code): return matches[code].net
	if matches.size()>=MAX_LIVE:
		for candidate in matches.keys():
			if matches[candidate].net.sim.players.is_empty() and matches[candidate].net.room.seats.is_empty():
				release(candidate)
				break
	if matches.size()>=MAX_LIVE: return null
	var net=Net.new()
	net.mode="private_server"
	net.active=true
	net.save_dir=room_path(code)
	net.sim=Net.Rules.new()
	net.sim.war.resolved.connect(net._settle)
	matches[code]={"net":net,"wait":0.}
	return net

func enter(item,obj):
	if obj.size()!=7 or obj[0]!="hello" or obj[1]!=Invite.VERSION:
		reject(item,"version_mismatch")
		return
	if not obj[2] is String or obj[2] not in ["create","join"] or not obj[3] is String or not obj[4] is String or not obj[5] is String or typeof(obj[6]) not in [TYPE_FLOAT,TYPE_INT]:
		reject(item,"join_error")
		return
	var code=obj[3]
	var token=obj[4]
	var skill=int(obj[6])
	if skill!=obj[6] or skill<0 or skill>7 or token.length()!=64 or not token.is_valid_hex_number(false) or token[0] in ["-","+"]:
		reject(item,"join_error")
		return
	if obj[2]=="create":
		if DirAccess.get_directories_at(root_path).size()>=MAX_ROOMS:
			reject(item,"room_limit")
			return
		code=Invite.issue()
		while DirAccess.dir_exists_absolute(room_path(code)): code=Invite.issue()
		if DirAccess.make_dir_absolute(room_path(code))!=OK:
			reject(item,"cloud_save_error")
			return
	elif not Invite.valid(code) or not DirAccess.dir_exists_absolute(room_path(code)):
		reject(item,"room_unknown")
		return
	var net=open_arena(code)
	if not net:
		if obj[2]=="create": DirAccess.remove_absolute(room_path(code))
		reject(item,"server_full")
		return
	var file="party_"+token.sha256_text()
	if net.files.values().has(file):
		reject(item,"seat_busy")
		return
	if net.files.size()>=Invite.CAPACITY:
		reject(item,"room_full")
		return
	var name_ok=""
	for c in obj[5].substr(0,16):
		if c.unicode_at(0)>=32 and c.unicode_at(0)<0x202a: name_ok+=c
	if name_ok.strip_edges().is_empty(): name_ok="Arslon"
	item.room=code
	net._register(item.id,name_ok,file,skill)
	net.save_player(item.id)
	if net.sim.dirty.has(item.id):
		reject(item,"cloud_save_error")
		return
	item.ws.send_text(JSON.stringify(["welcome",code]))
	net.sync_time=1.

func intent(item,obj):
	var net=matches[item.room].net
	var id=item.id
	if obj.size()!=3: return
	if obj[0]=="m":
		if typeof(obj[1]) not in [TYPE_INT,TYPE_FLOAT] or typeof(obj[2]) not in [TYPE_INT,TYPE_FLOAT]: return
		net.sim.move(id,Vector2(obj[1],obj[2]))
	elif obj[0]=="a" and obj[1] is String and obj[1] in Net.Rules.VALID_ACTIONS:
		if typeof(obj[2]) not in [TYPE_INT,TYPE_FLOAT] or obj[2]< -1 or obj[2]>119 or int(obj[2])!=obj[2]: return
		var limit=net.guest_rate.get(id,[net.sim.clock,0])
		if net.sim.clock-limit[0]>=1.: limit=[net.sim.clock,0]
		limit[1]+=1
		net.guest_rate[id]=limit
		if limit[1]>16: return
		net.sim.act(id,obj[1],int(obj[2]))
		if net.sim.dirty.has(id): net.save_player(id)

func broadcast_room(net):
	var team=net.room.roster(net.sim)
	for id in net.files.keys():
		var item=connections.get(id)
		if not item or item.closing or item.ws.get_ready_state()!=WebSocketPeer.STATE_OPEN: continue
		if item.ws.get_current_outbound_buffered_amount()>24576: continue
		var f=net.sim.snapshot(id)
		f.party=team
		if item.ws.send(net.wire(f))!=OK: continue
		for event in net.sim.events[id]:
			item.ws.send_text(JSON.stringify(["event",event[0],event[1]]))
		net.sim.events[id].clear()

func drop(item):
	if not item.room.is_empty() and matches.has(item.room):
		matches[item.room].net._depart(item.id)
	if item.ws and item.ws.get_ready_state()==WebSocketPeer.STATE_OPEN: item.ws.close()
	if item.ssl and not item.ws: item.ssl.disconnect_from_stream()
	item.tcp.disconnect_from_host()
	connections.erase(item.id)

func release(code):
	var net=matches[code].net
	net.stop()
	net.free()
	matches.erase(code)

func shutdown():
	started=false
	listener.stop()
	for item in connections.values(): drop(item)
	for code in matches.keys(): release(code)
func _exit_tree(): shutdown()
