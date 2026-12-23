extends SceneTree
## Run once as host and once as join on a loopback connection.
const Network=preload("res://session.gd")
const V=preload("res://valley.gd")
var net
var side
var start=0
var stage=0
var last=0
var host=false
func _initialize():
	var args=OS.get_cmdline_user_args()
	side=args[0]
	host=side=="host"
	net=Network.new()
	net.save_dir=args[1]
	root.add_child(net)
	net.issue.connect(func(err): print("FAIL ",side," ",err); quit(2))
	start=Time.get_ticks_msec()
	call_deferred("play")
func play():
	net.play(side,side,"127.0.0.1",("c" if host else "d").repeat(32),1 if host else 2)
func bump():
	stage+=1
	last=Time.get_ticks_msec()
func _process(_dt):
	var now=Time.get_ticks_msec()
	if now-start>50000:
		print("FAIL ",side," stage ",stage)
		quit(1)
		return true
	if net.snapshot.is_empty(): return false
	var f=net.snapshot
	var p=f.me
	match stage:
		0:
			if f.count==2 and f.allies.size()==1:
				bump()
		1:
			if now-last>500:
				net.action("road",2)
				bump()
		2:
			if p.place==V.CAVE and V.near_box(p) and f.allies.size()==1:
				net.action("treasure")
				net.action("treasure")
				bump()
		3:
			if p.gold=="60" and p.relic==1 and p.xp==40 and now-last>700:
				net.action("auto")
				bump()
		4:
			if p.zone==3 and p.place==V.CITY and f.allies.size()==1: bump()
		5:
			if now-last>500:
				net.action("building")
				bump()
		6:
			if p.place==V.SMITHY and f.allies.size()==1:
				net.action("craft")
				net.action("craft")
				bump()
		7:
			if p.relic==2 and p.gold=="60" and p.xp==40 and f.allies.size()==1:
				print("Party ",side," shares path, cave and forge, personal loot OK")
				bump()
		8:
			if now-last>(1300 if host else 520):
				net.stop()
				quit()
	return false
