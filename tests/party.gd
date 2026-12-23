extends SceneTree
var network
var id
var dest
var start
var ready_time=0
var casted=false
func _initialize():
	var args=OS.get_cmdline_user_args()
	id=int(args[0])
	dest=args[1]
	start=Time.get_ticks_msec()
	network=preload("res://session.gd").new()
	network.name="Session"
	network.save_dir=dest
	root.add_child(network)
	network.issue.connect(func(e): print("Error ",e);quit(1))
	call_deferred("connect_room")
func connect_room():
	network.play("host" if id==0 else "join","Arslan_%d"%id,"127.0.0.1",str(id+1).repeat(32),id)
func _process(_dt):
	var now=Time.get_ticks_msec()
	if now-start>14000:
		print("Timeout at ",id)
		quit(2)
		return true
	if not network.snapshot.is_empty() and network.snapshot.allies.size()==7:
		if ready_time==0:
			ready_time=now
			network.input_dir=Vector2.from_angle(id*.77)
			network.action("equip",id*2)
		if not casted and now-ready_time>450:
			casted=true
			network.input_dir=Vector2.ZERO
			network.action("spell")
		if now-ready_time>900 and network.snapshot.me.school==id and network.snapshot.me.magic>0 and network.snapshot.me.pos.distance_to(Vector2(0,3))>1:
			var f=FileAccess.open(dest.path_join(str(id)+".ok"),FileAccess.WRITE)
			f.store_string("Eight participants visible with real-time movement and spell")
			f.close()
	var ack=true
	for i in 8:
		if not FileAccess.file_exists(dest.path_join(str(i)+".ok")): ack=false;break
	if ack:
		print("Room of 8 OK on peer ",id)
		network.stop()
		quit(0)
	return false
