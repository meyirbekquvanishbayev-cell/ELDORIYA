extends SceneTree
const Network=preload("res://session.gd")
var net
var kind
var outdir
var start=0
var stage=0
var host_ready=false
var ready_time=0
var attempts=0
func _initialize():
	var args=OS.get_cmdline_user_args()
	kind=args[0]
	outdir=args[1]
	net=Network.new()
	net.save_dir=outdir
	root.add_child(net)
	net.issue.connect(func(err): print(kind,": ",err); quit(2))
	start=Time.get_ticks_msec()
	startup.call_deferred()
func startup():
	net.play(kind,kind,"127.0.0.1","a".repeat(32) if kind=="host" else "b".repeat(32),7 if kind=="host" else 1)
	net.action("accept")
func _process(_dt):
	var t=Time.get_ticks_msec()
	if t-start>12000:
		print("FAIL ",kind," stage ",stage," ",net.snapshot)
		quit(1)
		return true
	if net.snapshot.is_empty(): return false
	var f=net.snapshot
	var p=f.me
	if stage>=2 and p.school!=(7 if kind=="host" else 1): quit(9)
	if stage==0 and f.allies.size()==1:
		stage=1
		net.action("accept")
		ready_time=t
	if stage==1 and p.quest[0]==0 and t-ready_time>380:
		stage=2
		net.action("attack")
		ready_time=t
	if stage==2 and p.bag[0]==1 and p.quest[0]==1:
		stage=3
		net.action("sell")
		net.action("claim")
	if stage==3 and p.gold=="70" and p.level=="2":
		stage=4
		net.action("travel",11)
		net.action("equip",14 if kind=="host" else 2)
	if stage==4 and p.zone==11 and p.spell==(14 if kind=="host" else 2) and f.allies.size()==1:
		stage=5
		net.action("spell")
		ready_time=t
	if stage==5 and p.magic>0 and t-ready_time>700:
		stage=6
		net.input_dir=Vector2(1,0)
		ready_time=t
	if stage==6 and p.pos.x>0.3 and f.allies.size()==1 and f.allies[0][2].x>0.3:
		stage=7
		print(kind," | two peers, shared hunt, payout, travel, spell, sync OK")
		ready_time=t
	if stage==7 and t-ready_time>(800 if kind=="host" else 250):
		net.stop()
		quit(0)
	return false
