extends SceneTree
const Net=preload("res://session.gd")
const Server=preload("res://private_server.gd")
const Invite=preload("res://invitation.gd")
var server
var base
var address
var clients=[]
var issues={}
var total=0
var failed=0

func _initialize(): call_deferred("run")
func check(ok,what):
	total+=1
	if not ok:
		failed+=1
		push_error(what)
func client(i):
	var n=Net.new()
	root.add_child(n)
	n.save_dir=base.path_join("client"+str(i))
	DirAccess.make_dir_recursive_absolute(n.save_dir)
	n.issue.connect(func(why): issues[n]=why;print(i," ",why))
	clients.append(n)
	return n
func ready_for(n,count=1):
	for i in 130:
		if issues.has(n) or (n.active and n.snapshot.count==count): break
		await physics_frame
	return n.active and n.snapshot.count==count
func pause_frames(k):
	for i in k: await physics_frame
func advance(n):
	n.action("attack")
	if n.snapshot.me.magic<=.04: n.action("spell")
	if n.snapshot.me.echo>=0 and n.snapshot.me.echo_cd<=.04: n.action("echo")
func cleanup():
	for n in clients: n.stop()
	await pause_frames(4)
	server.shutdown()
	print("Private rooms ",total," checks, ",failed," failures")
	quit(1 if failed>0 else 0)
func run():
	base=OS.get_cmdline_user_args()[0].path_join("private"+str(Time.get_ticks_usec()))
	var db=base.path_join("data")
	server=Server.new()
	root.add_child(server)
	check(server.start(0,db)==OK,"start")
	var port=server.port
	address="ws://127.0.0.1:"+str(port)
	check(Invite.address("Example.org/")=="wss://example.org","secure default")
	for wrong in ["ws://game.example","http://localhost","wss://name@a.org","wss://x:65536","file:///etc","wss://?","wss://./"]:
		check(Invite.address(wrong)=="","invalid address "+wrong)
	var a=client(0)
	var b=client(1)
	a.play_private(address,"Jasur",7)
	check(await ready_for(a),"owner connected")
	if not a.active: await cleanup();return
	var code=a.private_link.code
	check(Invite.parse(Invite.ticket(address,code).to_lower())==[address,code],"ticket round trip")
	var other=client(2)
	other.play_private(address,"Lola",3)
	check(await ready_for(other),"second independent arena")
	check(code!=other.private_link.code,"separate codes")
	var bad=client(3)
	bad.play_private(address,"Guest",0,"AAAAAAAAAAAA" if code!="AAAAAAAAAAAA" else "BBBBBBBBBBBB")
	await ready_for(bad)
	check(issues.get(bad)=="room_unknown","unknown room")
	var dup=client(0)
	dup.play_private(address,"Double",0,code)
	await ready_for(dup)
	check(issues.get(dup)=="seat_busy","no duplicate profile")
	b.play_private(address,"Arslon",2,code)
	check(await ready_for(b,2),"friend entered")
	if not b.active: await cleanup();return
	var team=[]
	for i in range(4,10):
		var x=client(i)
		team.append(x)
		x.play_private(address,"Guest"+str(i),i%8,code)
	check(await ready_for(a,8),"eight connected")
	check(a.snapshot.party.size()==8 and other.snapshot.count==1,"roster isolated")
	var ninth=client(10)
	ninth.play_private(address,"Ninth",1,code)
	await ready_for(ninth)
	check(issues.get(ninth)=="room_full","ninth seat blocked")
	for x in team: x.stop()
	check(await ready_for(a,2),"seats released")
	a.action("defend")
	b.action("defend")
	var left=false
	for i in 3300:
		await physics_frame
		if not b.active: break
		var w=b.snapshot.war
		if w.phase=="assault" and i%33==0:
			if a.active: advance(a)
			advance(b)
		if w.phase=="assault" and w.wave==2 and not left:
			check(a.snapshot.war.credit,"owner participated")
			a.stop()
			left=true
		if w.phase in ["won","lost"]: break
	if not b.active: check(false,"combat connection");await cleanup();return
	check(left and b.snapshot.count==1,"room survived departure")
	check(b.snapshot.war.phase=="won" and b.snapshot.me.pending==3,"guest completed three waves")
	check(other.snapshot.me.pending==-1 and other.snapshot.me.gold=="0" and other.snapshot.me.rescues==0,"no leaked rewards")
	var before=b.snapshot.me.duplicate(true)
	var expected=before.duplicate(true)
	Net.Rules.gain(expected,200,180)
	Net.Rules.train(expected,100)
	for j in 3: b.action("collect")
	await pause_frames(12)
	var paid=b.snapshot.me.duplicate(true)
	check(paid.gold==expected.gold and paid.rescues==1 and paid.pending==-1,"one payout")
	check(paid.level==expected.level and paid.xp==expected.xp and paid.practice==expected.practice,"XP and mastery")
	check(paid.echo>=0 and paid.seen.max()>0,"monster ability acquired")
	other.stop()
	b.stop()
	await pause_frames(12)
	server.shutdown()
	check(server.start(port,db)==OK,"server restarted")
	a.play_private(address,"Jasur",0,code)
	check(await ready_for(a),"owner returned to durable room")
	if a.active:
		check(a.snapshot.me.pending==3 and a.snapshot.me.school==7,"absent defender still eligible")
		a.action("collect")
		a.action("collect")
		await pause_frames(10)
		check(a.snapshot.me.gold=="180" and a.snapshot.me.rescues==1,"offline credit paid once")
	b.play_private(address,"Arslon",0,code)
	check(await ready_for(b,2),"guest rejoined")
	if b.active:
		b.action("collect")
		await pause_frames(12)
		for key in ["school","spell","practice","level","xp","gold","bag","seen","echo","rescues","pending"]:
			check(b.snapshot.me[key]==paid[key],"restored "+key)
		print("After reboot: ",b.snapshot.me.level," / ",b.snapshot.me.gold," / ",b.snapshot.me.rescues," rescue")
	check(not FileAccess.file_exists(b.save_dir.path_join("solo.json")),"solo untouched")
	await cleanup()
