extends SceneTree
## Start one "host" and one "join" with a shared empty test folder on loopback.
const Network=preload("res://session.gd")
var net
var host=false
var outdir=""
var start=0
var stage=0
var last=0
var until_exit=0
var waves={}
func _initialize():
	var args=OS.get_cmdline_user_args()
	host=args[0]=="host"
	outdir=args[1]
	net=Network.new()
	net.save_dir=outdir
	root.add_child(net)
	net.issue.connect(func(err): print("Issue ",err); quit(2))
	start=Time.get_ticks_msec()
	startup.call_deferred()
func startup():
	var role="host" if host else "join"
	net.play(role,role,"127.0.0.1","a".repeat(32) if host else "b".repeat(32),2 if host else 0)
func _process(_dt):
	var t=Time.get_ticks_msec()
	if t-start>65000:
		print("FAIL ",stage," ",waves)
		quit(1)
		return true
	if net.snapshot.is_empty(): return false
	var f=net.snapshot
	var p=f.me
	if stage==0 and f.count==2:
		stage=1
		net.action("defend")
	if stage==1 and f.war.joined and f.war.count==2 and f.allies.size()==1:
		if p.school==f.allies[0][13] or p.zone!=3: quit(3)
		stage=2
	if stage==2 and f.war.phase=="assault" and t-last>535:
		waves[f.war.wave]=true
		last=t
		net.action("attack")
		net.action("spell")
		if p.echo>=0: net.action("echo")
	if stage==2 and p.pending==3:
		if waves.size()!=3 or p.echo<0: quit(4)
		stage=3
		net.action("collect")
		net.action("collect")
	if stage==3 and p.gold=="180" and p.rescues==1 and p.pending==-1 and p.practice[p.school]>100:
		print("Town defense OK ",p.nick," waves ",waves.size()," school ",p.school," power ",p.echo," gold ",p.gold," mastery points ",p.practice[p.school])
		stage=4
		until_exit=t+(1900 if host else 950)
	if stage==4 and t>until_exit:
		net.stop()
		quit(0)
	return false
