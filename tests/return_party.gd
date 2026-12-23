extends SceneTree
## Two or more real ENet processes. The light mage uses only a group shield.
const Network=preload("res://session.gd")
var net
var n
var count
var key
var school
var stage=0
var last=0
var start=0
var attack=0
var saved=false
var expected={}
var original_id=-1
var notified=false
var shield_seen=false
var out
var names=["Arslon","Zilola","Jasur","Diyor","Oysha","Burhon","Yasmina","Anvar"]
func _initialize():
	var args=OS.get_cmdline_user_args()
	n=int(args[0])
	count=int(args[1])
	out=args[2]
	school=[2,7,1,0,4,5,6,3][n]
	key=str(n+1).repeat(32)
	net=Network.new()
	net.name="Session"
	net.save_dir=out
	root.add_child(net)
	net.issue.connect(on_error)
	net.notice.connect(func(event,_args):
		if event=="seat_credit": notified=true)
	start=Time.get_ticks_msec()
	call_deferred("login")

func login():
	net.play("host" if n==0 else "join",names[n],"127.0.0.1",key,school)
func on_error(err):
	if err=="host_left" and stage==6:
		print("Guest ",n," host_left OK")
		quit(0)
	else:
		printerr("FAIL ",n," ",err," at stage ",stage)
		quit(2)
func mark():
	var done=FileAccess.open(out.path_join(str(n)+".ok"),FileAccess.WRITE)
	done.store_string("ready")
	done.close()
func _process(_delta):
	var now=Time.get_ticks_msec()
	if now-start>99000:
		printerr("FAIL ",n," stage ",stage," timed out")
		quit(1)
		return true
	if stage in [3,5]:
		if now-last>1200:
			stage=4 if stage==3 else 7
			login()
		return false
	if net.snapshot.is_empty(): return false
	var f=net.snapshot
	var p=f.me
	var d=f.war
	if f.party.size()!=f.count:
		printerr("FAIL roster")
		quit(3)
	if stage==0 and f.count==count:
		original_id=p.id
		stage=1
		net.action("defend")
		if n==1: net.action("equip",15)
	if stage==1 and d.joined and d.count==count:
		stage=2
	if p.shield>0 and n==0: shield_seen=true
	if stage==4 and d.joined and d.credit and notified and p.id!=original_id and p.spell==15:
		print("Reconnected with credit, changed network id, same shield on wave ",d.wave)
		saved=true
		stage=2
	if stage==2 and d.phase=="assault" and now-attack>517+n*9:
		attack=now
		if n==1:
			if p.magic<=.01: net.action("spell")
		else:
			net.action("attack")
			net.action("spell")
			if p.echo>=0: net.action("echo")
	if stage==2 and n==1 and d.wave==2 and d.phase=="assault" and d.credit and not saved:
		stage=3
		last=now
		print("Shield-only helper leaving during wave 2")
		net.stop()
		return false
	if stage==2 and p.pending==3:
		if (n==1 and not saved) or (n==0 and not shield_seen):
			printerr("FAIL missing helper state")
			quit(4)
		expected=p.duplicate(true)
		Network.Rules.gain(expected,200,180)
		Network.Rules.train(expected,100)
		net.action("home")
		net.action("collect")
		net.action("collect")
		stage=8
	if stage==8 and p.pending<0 and p.rescues==1 and p.gold=="180":
		if n==1:
			if p.practice[7]!=expected.practice[7] or p.level!=expected.level or p.xp!=expected.xp:
				printerr("FAIL reward ",p.practice[7]," ",p.level," ",p.xp)
				quit(5)
				return true
			print("Shield only 180 gold, 200 XP, 100 practice OK")
			last=now
			stage=5
			net.stop()
			return false
		stage=6
		mark()
	if stage==7 and now-last>1700:
		if p.pending!=-1 or p.rescues!=1 or p.gold!="180" or p.practice[7]!=expected.practice[7]:
			printerr("FAIL duplicated payment")
			quit(6)
		net.action("collect")
		stage=6
		mark()
		print("Reconnected after claim OK")
	if stage==6 and n==0:
		for i in count:
			if not FileAccess.file_exists(out.path_join(str(i)+".ok")): return false
		print("Room of ",count," complete")
		stage=9
		last=now
		net.announce_close()
	if stage==9 and (now-last>1400 or net.snapshot.count==1):
		net.stop()
		quit(0)
	return false
