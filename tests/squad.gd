extends SceneTree
const Network=preload("res://session.gd")
var net
var school=0
var outdir=""
var start=0
var stage=0
var last=0
var until_exit=0
var waves={}
func _initialize():
	var args=OS.get_cmdline_user_args()
	school=int(args[0])
	outdir=args[1]
	net=Network.new()
	net.name="Game"
	net.save_dir=outdir
	root.add_child(net)
	net.issue.connect(func(err): print("Issue ",err); quit(2))
	start=Time.get_ticks_msec()
	startup.call_deferred()
func startup():
	net.play("host" if school==0 else "join","Peer%d"%school,"127.0.0.1",str(school+1).repeat(32),school)
func _process(_dt):
	var t=Time.get_ticks_msec()
	if t-start>67000:
		print("FAIL ",stage," ",waves)
		quit(1)
		return true
	if net.snapshot.is_empty(): return false
	var f=net.snapshot
	var p=f.me
	if stage==0 and f.count==8:
		stage=1
		net.action("defend")
	if stage==1 and f.war.joined and f.war.count==8 and f.allies.size()==7:
		assert(p.school==school and p.zone==3)
		stage=2
		if school==4: net.input_dir=Vector2(0,-1)
	if stage==2 and school==4 and p.pos.y< -7.5: net.input_dir=Vector2.ZERO
	if stage==2 and f.war.phase=="assault" and t-last>520+school*13:
		waves[f.war.wave]=true
		last=t
		net.action("attack")
		net.action("spell")
		if p.echo>=0: net.action("echo")
	if stage==2 and f.war.phase=="won":
		if not p.pending==3: print("No reward for ",school," at ",p.pos)
		net.input_dir=Vector2.ZERO
		net.action("home")
		print("Player ",school," waves ",waves.size()," claim ",p.pending," spells ",p.seen.size()-p.seen.count(0))
		stage=3
		net.action("collect")
		net.action("collect")
		until_exit=t+(1700 if school==0 else 900)
	if stage==3 and t>until_exit:
		if p.gold=="180" and p.rescues==1 and p.pending==-1 and p.practice[p.school]>100:
			print("OK defense ",school," gold ",p.gold," mastery points ",p.practice[p.school])
		net.stop()
		quit(0)
	return false
