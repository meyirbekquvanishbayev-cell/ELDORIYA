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
				net.action("chapter",0)
				bump()
		1:
			if p.chapters[0]==1 and p.mark==24 and f.allies.size()==1 and p.pos.distance_to(f.allies[0][2])<3. and now-last>600:
				net.action("attack")
				bump()
		2:
			if p.chapters[0]==2:
				if p.bag[48]!=1 or p.seen[48]!=1:
					push_error("loss of cooperative kill")
					quit(3)
				net.action("chapter",2)
				net.action("chapter",2)
				bump()
			elif now-last>950:
				net.action("attack")
				last=now
		3:
			if p.chapters[0]==3 and p.gold=="55" and f.allies.size()==1 and f.allies[0][2].distance_to(p.pos)<1.:
				net.action("echo")
				bump()
		4:
			if p.mist>0 and f.allies.size()==1 and f.allies[0][23]>0:
				print(side," rare hunt, independent rewards and shared mist OK")
				bump()
		5:
			if now-last>(2050 if host else 700):
				net.stop()
				quit()
	return false
