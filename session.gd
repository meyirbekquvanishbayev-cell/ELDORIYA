extends Node
## Private co-op. The host keeps simulation, saves and awards. Guests only send intent.
const Rules = preload("res://simulation.gd")
const Link=preload("res://private_link.gd")
const Invite=preload("res://invitation.gd")
var private_link
const PORT=27841
const PROTOCOL=7
const Room=preload("res://room.gd")
var room=Room.new()
var reason=""
var closing=false
var school=0
signal changed(frame:Dictionary)
signal notice(key:String,args:Array)
signal issue(key:String)
var sim
var mode=""
var save_dir="user://"
var nick=""
var token=""
var files={}
var active=false
var send_time=0.0
var persist_time=0.0
var input_dir=Vector2.ZERO
var prev_dir=Vector2.ZERO
var sync_time=0.0
var attempt=0
var listen_ip=""
var peer:ENetMultiplayerPeer
var snapshot={}
var guest_rate={}
var freeze=false
const PACKET_BYTES=1100
var frame_seq=0
var partial=PackedByteArray()
var waiting_for=-1
var next_piece=0
# Fixed field lists keep changing dictionary names out of real-time traffic.
var PERSON="id nick level xp gold zone spell bag quest done school practice echo seen pending rescues awakened links pos face hp cd magic shield cast effect aim origin swing flash echo_cd impact echo_aim echo_fx link_time link_source burst point link_color last_element learn_fx learn_at new_kind dash from_step snare relic place look auto_walk chapters towns contracts mist frost ice_spot ice_n ember fire_spot mark".split(" ")
var EVENT="zone wave hp phase time joined credit count alive boss life maxlife marker fuse shock attack_id victim retryable".split(" ")

func _ready():
	# Only the host exchanges state with guests. Do not relay peer events
	# to other guests when several of them close the room simultaneously.
	multiplayer.server_relay=false
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_fail)
	multiplayer.server_disconnected.connect(_fail)
	multiplayer.peer_disconnected.connect(_depart)
	multiplayer.peer_connected.connect(_arrive)

func _path(s:String) -> String:
	return save_dir.path_join(s+".json")

func _read_copy(candidate:String,key:String) -> Dictionary:
	if not FileAccess.file_exists(candidate): return {}
	var f=FileAccess.open(candidate,FileAccess.READ)
	if not f: return {}
	var parser=JSON.new()
	var parsed=parser.parse(f.get_as_text())
	f.close()
	if parsed!=OK or not (parser.data is Dictionary): return {}
	var value:Dictionary=parser.data
	if key=="solo" or key.begins_with("party_"):
		if not value.has_all(["level","gold","bag","zone"]): return {}
		if not (value.bag is Array) or not str(value.level).is_valid_int() or not str(value.gold).is_valid_int(): return {}
	return value

func read_data(key:String) -> Dictionary:
	var path=_path(key)
	for candidate in [path,path+".bak"]:
		var value=_read_copy(candidate,key)
		if not value.is_empty(): return value
	return {}

func write_data(key:String, value:Dictionary) -> bool:
	var path=_path(key)
	var f=FileAccess.open(path+".new",FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(value))
	f.flush()
	var err=f.get_error()
	f.close()
	if err!=OK:
		return false
	# Preserve the last valid backup when a damaged primary was ignored.
	if not _read_copy(path,key).is_empty():
		if DirAccess.rename_absolute(path,path+".bak")!=OK: return false
	return DirAccess.rename_absolute(path+".new",path)==OK

func checkpoint():
	if sim:
		for id in files.keys(): save_player(id)

func skip_first_defense():
	if mode!="offline" or not sim or sim.war.phase!="waiting": return
	sim.players[1].first_wait=false
	sim.war.phase="warning"
	save_player(1)
	_send()

func save_player(id:int):
	if sim and files.has(id) and sim.players.has(id):
		if write_data(files[id],sim.persisted(id)):
			sim.dirty.erase(id)
		else:
			notice.emit("save_error",[])

func _valid(key:String) -> bool:
	return key.length()==32 and key.is_valid_hex_number(false) and key[0] not in ["-","+"]

func play_private(endpoint:String,who:String,chosen:int,code:String="",options=null):
	stop()
	closing=false
	mode="internet"
	reason=""
	nick=who.strip_edges().left(16)
	if nick.is_empty(): nick="Arslon"
	school=clampi(chosen,0,7)
	var target=Invite.address(endpoint)
	var profile_key="internet_"+target.sha256_text()
	var identity=read_data(profile_key).get("key","")
	if not identity is String or identity.length()!=64 or not identity.is_valid_hex_number(false):
		identity=Crypto.new().generate_random_bytes(32).hex_encode()
		if not write_data(profile_key,{"key":identity}):
			stop()
			issue.emit("cloud_save_error")
			return
	private_link=Link.new()
	var error=private_link.connect_room(target,"create" if code.is_empty() else "join",Invite.clean(code),identity,nick,school,options)
	if error:
		stop()
		issue.emit(error)

func play(kind:String, nickname:String, address:String="", custom_token:String="",chosen:int=0):
	stop()
	mode=kind
	reason=""
	closing=false
	room=Room.new()
	school=clampi(chosen,0,7)
	nick=nickname.strip_edges().left(16)
	if nick.is_empty(): nick="Arslan"
	var prefs=read_data("identity")
	token=custom_token if not custom_token.is_empty() else str(prefs.get("key",""))
	if not _valid(token):
		token=Crypto.new().generate_random_bytes(16).hex_encode()
	if custom_token.is_empty():
		write_data("identity",{"key":token,"name":nick,"address":address,"school":school})
	if kind=="offline":
		active=true
		sim=Rules.new()
		_register(1,nick,"solo",school)
		var hero=sim.players[1]
		if bool(read_data("guide_choice").get("skip",false)): hero.first_wait=false
		if hero.first_wait: sim.war.phase="waiting"
		_send()
		return
	peer=ENetMultiplayerPeer.new()
	if kind=="host" or kind=="server":
		var err=peer.create_server(PORT,8 if kind=="server" else 7)
		if err!=OK:
			stop()
			issue.emit("host_error")
			return
		multiplayer.multiplayer_peer=peer
		sim=Rules.new()
		sim.war.resolved.connect(_settle)
		active=true
		listen_ip=""
		for ip in IP.get_local_addresses():
			if ip.is_valid_ip_address() and "." in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
				listen_ip=ip
				break
		if kind=="host":
			_register(1,nick,"party_"+token,school)
			_send()
	elif kind=="join":
		if not address.strip_edges().is_valid_ip_address() or peer.create_client(address.strip_edges(),PORT)!=OK:
			stop()
			issue.emit("join_error")
			return
		multiplayer.multiplayer_peer=peer
		var marker=attempt
		get_tree().create_timer(10.0).timeout.connect(func():
			if mode=="join" and not active and marker==attempt:
				_fail())

func _connected():
	if mode=="join":
		enroll.rpc_id(1,nick,token,PROTOCOL,school)

func _fail():
	if mode!="join": return
	var why=reason if not reason.is_empty() else ("link_down" if active else "join_error")
	stop()
	issue.emit(why)

func _settle(cycle,town,won):
	room.settle(cycle,town,won)
	_flush_absent()
	# A pending victory must survive a close before the next autosave.
	checkpoint()

func _flush_absent():
	for file in room.unsaved.keys():
		if write_data(file,room.unsaved[file]): room.unsaved.erase(file)
		else: notice.emit("save_error",[])

@rpc("authority","call_remote","reliable")
func ended(key:String):
	if mode!="join" or key not in ["host_left","version_mismatch","seat_busy"]: return
	reason=key
	var epoch=attempt
	# Complete the RPC before replacing the active multiplayer peer.
	get_tree().create_timer(.035).timeout.connect(func():
		if epoch==attempt and mode=="join": _fail())

func announce_close():
	if closing or not peer or mode not in ["host","server"]: return
	closing=true
	checkpoint()
	for id in multiplayer.get_peers():
		if files.has(id): ended.rpc_id(id,"host_left")
	peer.host.flush()

func finish_notice():
	var until=Time.get_ticks_msec()+1200
	while closing and peer and not multiplayer.get_peers().is_empty() and Time.get_ticks_msec()<until:
		await get_tree().process_frame

func _reject(id,key):
	ended.rpc_id(id,key)
	peer.host.flush()
	var epoch=attempt
	get_tree().create_timer(.25).timeout.connect(func():
		if epoch==attempt and peer and multiplayer.get_peers().has(id) and not files.has(id):
			peer.disconnect_peer(id))

func _register(id:int, who:String, file:String,chosen:int):
	files[id]=file
	var data=room.unsaved.get(file,{})
	room.unsaved.erase(file)
	if room.seats.has(file): data=room.seats[file].data
	if data.is_empty(): data=read_data(file)
	# A room character keeps its original school when a device rejoins.
	if mode=="private_server" and not data.is_empty(): chosen=-1
	sim.add_player(id,who,data,chosen)
	if id!=1: room.reconnect(sim,id,file)
	sim.dirty[id]=true

func _arrive(id:int):
	if not sim: return
	var marker=attempt
	get_tree().create_timer(9.0).timeout.connect(func():
		if marker==attempt and sim and not files.has(id) and peer and multiplayer.get_peers().has(id):
			peer.disconnect_peer(id))

func _depart(id:int):
	if not sim or not files.has(id):
		return
	room.disconnect_guest(sim,id,files[id])
	save_player(id)
	files.erase(id)
	guest_rate.erase(id)
	sim.remove_player(id)

@rpc("any_peer","call_remote","reliable")
func enroll(who:String,key:String,version:int,chosen:int):
	var id=multiplayer.get_remote_sender_id()
	if not sim or mode not in ["server","host"] or id<=1 or files.has(id):
		return
	if version!=PROTOCOL:
		_reject(id,"version_mismatch")
		return
	if files.values().has("party_"+key):
		_reject(id,"seat_busy")
		return
	if not _valid(key) or chosen<0 or chosen>=8:
		peer.disconnect_peer(id)
		return
	var name_ok=""
	for ch in who.substr(0,16):
		if ch.unicode_at(0)>=32 and ch.unicode_at(0)<0x202a:
			name_ok+=ch
	if name_ok.strip_edges().is_empty(): name_ok="Arslan"
	_register(id,name_ok,"party_"+key,chosen)
	_send()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func steer(dir:Vector2):
	if sim:
		sim.move(multiplayer.get_remote_sender_id(),dir)

@rpc("any_peer","call_remote","reliable")
func request(cmd:String, arg:int):
	if not sim or closing: return
	var id=multiplayer.get_remote_sender_id()
	if not sim.players.has(id): return
	var limiter=guest_rate.get(id, [sim.clock,0])
	if sim.clock-limiter[0]>=1.0:
		limiter=[sim.clock,0]
	limiter[1]+=1
	guest_rate[id]=limiter
	if limiter[1]<=16:
		sim.act(id,cmd,arg)
		if cmd in ["treasure","craft","collect","chapter","caravan","city_work","town_guard"] and sim.dirty.has(id): save_player(id)

func action(cmd:String,arg:int=-1):
	if not active or closing: return
	if sim and mode!="server":
		sim.act(1,cmd,arg)
		if cmd in ["collect","sell","claim","defend","retry","treasure","craft","chapter","caravan","city_work","town_guard"] and sim.dirty.has(1): save_player(1)
		_send()
	elif mode=="internet" and private_link:
		private_link.action(cmd,arg)
	elif mode=="join":
		request.rpc_id(1,cmd,arg)

func wire(frame):
	var pl=[]
	var desc=[]
	for key in PERSON: pl.append(frame.me[key])
	for key in EVENT: desc.append(frame.war[key])
	return var_to_bytes([pl,desc,frame.allies,frame.mobs,frame.count,frame.get("party",[])]).compress(FileAccess.COMPRESSION_DEFLATE)

func unpack(data):
	var raw=data.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty(): return {}
	var v=bytes_to_var(raw)
	if not v is Array or v.size()!=6: return {}
	if not v[0] is Array or not v[1] is Array or v[0].size()!=PERSON.size() or v[1].size()!=EVENT.size(): return {}
	var frame={"me":{},"war":{},"allies":v[2],"mobs":v[3],"count":v[4],"party":v[5]}
	for i in PERSON.size(): frame.me[PERSON[i]]=v[0][i]
	for i in EVENT.size(): frame.war[EVENT[i]]=v[1][i]
	return frame

# A missing fragment drops only its own update. Each following snapshot is independent.
@rpc("authority","call_remote","unreliable_ordered",2)
func receive(seq:int,part:int,final:bool,payload:PackedByteArray):
	if mode!="join" or part<0 or part>8 or payload.size()>PACKET_BYTES: return
	if part==0:
		partial=PackedByteArray()
		waiting_for=seq
		next_piece=0
	if seq!=waiting_for or part!=next_piece: return
	next_piece+=1
	partial.append_array(payload)
	if not final: return
	waiting_for=-1
	var frame=unpack(partial)
	if frame.is_empty(): return
	active=true
	snapshot=frame
	changed.emit(frame)

@rpc("authority","call_remote","reliable")
func message(key:String,args:Array):
	if mode=="join":
		notice.emit(key,args)

func _send():
	frame_seq+=1
	var party=[] if mode=="offline" else room.roster(sim)
	for id in sim.players.keys():
		var frame=sim.snapshot(id)
		frame.party=party
		if id==1:
			snapshot=frame
			changed.emit(frame)
		else:
			var packet=wire(frame)
			for offset in range(0,packet.size(),PACKET_BYTES):
				receive.rpc_id(id,frame_seq,offset/PACKET_BYTES,offset+PACKET_BYTES>=packet.size(),packet.slice(offset,offset+PACKET_BYTES))
		var pending=sim.events[id].duplicate()
		sim.events[id].clear()
		for event in pending:
			if id==1:
				notice.emit(event[0],event[1])
			else:
				message.rpc_id(id,event[0],event[1])

func _physics_process(delta:float):
	if mode=="internet" and private_link:
		var current=private_link
		current.poll(self,delta)
		if current==private_link and current.reason:
			var why=current.reason
			stop()
			issue.emit(why)
		return
	if not active or closing or (mode=="offline" and freeze): return
	if sim:
		if mode!="server":
			sim.move(1,input_dir)
		sim.tick(delta)
		sync_time+=delta
		persist_time+=delta
		if sync_time>=0.064:
			sync_time=0.0
			_send()
		if persist_time>=0.7:
			if not room.unsaved.is_empty(): _flush_absent()
			persist_time=0
			for id in sim.dirty.keys():
				save_player(id)
	else:
		send_time+=delta
		if input_dir.distance_to(prev_dir)>0.04 or send_time>0.09 or (input_dir.is_zero_approx() and not prev_dir.is_zero_approx()):
			send_time=0.0
			steer.rpc_id(1,input_dir)
			prev_dir=input_dir

func stop():
	if private_link:
		private_link.stop()
		private_link=null
	prev_dir=Vector2.ZERO
	listen_ip=""
	waiting_for=-1
	partial.clear()
	attempt+=1
	active=false
	freeze=false
	mode=""
	input_dir=Vector2.ZERO
	prev_dir=Vector2.ZERO
	if sim:
		_flush_absent()
		for id in files.keys():
			save_player(id)
	sim=null
	files.clear()
	guest_rate.clear()
	snapshot={}
	if peer:
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
		peer.close()
		peer=null

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_CLOSE_REQUEST:
		if sim:
			for id in files.keys(): save_player(id)

func _exit_tree():
	if sim:
		for id in files.keys(): save_player(id)
