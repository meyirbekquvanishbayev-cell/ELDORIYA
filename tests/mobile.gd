extends SceneTree
# Run with an isolated scratch folder. Optional second argument points at a 0.3 solo.json.
const App=preload("res://main.gd")
const Rules=preload("res://simulation.gd")
const FPS=preload("res://performance.gd")
var app
var work=""
var checked=0
var failed=0
func _initialize():
	work=OS.get_cmdline_user_args()[0].path_join("mobile_"+str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(work)
	call_deferred("run")
func check(ok,label):
	checked+=1
	if not ok:
		push_error(label)
		failed+=1
func new_game(tag):
	app=App.new()
	app.name="Eldoria"
	app.test_folder=work.path_join(tag)
	DirAccess.make_dir_recursive_absolute(app.test_folder)
	root.add_child(app)
	app.begin("offline")
func drop():
	app.end_session()
	root.remove_child(app)
	app.free()
func sim_time(count):
	for frame in count*30: app.net.sim.tick(1./30.)
	app.net._send()
func put(path,content):
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(content)
	f.close()
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()>=2:
		var old=FileAccess.get_file_as_string(args[1])
		var orig=JSON.parse_string(old)
		DirAccess.make_dir_recursive_absolute(work.path_join("migrate"))
		put(work.path_join("migrate/solo.json"),old)
		new_game("migrate")
		var snapshot=JSON.parse_string(JSON.stringify(app.net.sim.persisted(1)))
		for key in orig:
			if key in ["bag","seen"]:
				var size_old=orig[key].size()
				check(snapshot[key].slice(0,size_old)==orig[key],"migration "+key)
				check(snapshot[key].size()==54 and snapshot[key].slice(size_old).count(0.0)==54-size_old,"six new empty slots "+key)
			else: check(orig[key]==snapshot[key],"migration "+key)
		print("Migrated 0.3 level ",snapshot.level," gold ",snapshot.gold," practice ",snapshot.practice[0]," spell ",snapshot.echo)
		drop()
	new_game("first")
	check(app.profile.level=="1" and app.profile.gold=="0" and app.profile.echo==-1,"new profile")
	sim_time(120)
	check(app.net.snapshot.war.phase=="waiting" and app.net.sim.war.hp==180,"safe 120 seconds")
	app.lesson_action()
	check(app.profile.echo==0,"learned wolf spell")
	app.lesson_action()
	check(app.profile.awakened,"used wolf spell")
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(app.net.freeze and app.state=="pause","suspended")
	check(app.net.read_data("solo").awakened,"saved on suspend")
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(app.net.freeze,"resumed to pause")
	app.display("game")
	check(not app.net.freeze and app.foreground,"continue")
	drop()
	new_game("first")
	check(app.walkthrough and app.profile.awakened and app.net.snapshot.war.phase=="waiting","persisted tutorial")
	app.lesson_action()
	check(app.state=="rescue","tutorial guild")
	app.defend()
	check(app.profile.zone==3 and app.net.sim.war.timer<=3.0 and not app.profile.first_wait,"voluntary defense")
	sim_time(4)
	check(app.net.sim.war.phase=="assault","assault")
	var sim=app.net.sim
	for i in 1800:
		if i%8==0 and sim.war.phase=="assault":
			for cmd in ["attack","spell","echo"]: sim.act(1,cmd)
		sim.tick(.066)
		if sim.war.phase=="won": break
	app.net._send()
	check(app.profile.pending==3,"active payout")
	app.collect()
	app.collect()
	check(app.profile.gold=="180" and app.profile.rescues==1,"unique payment")
	var saved=sim.persisted(1)
	drop()
	new_game("first")
	check(app.net.sim.persisted(1)==saved,"preserved stats after victory")
	check(not app.walkthrough and app.net.sim.war.phase=="warning","normal cycle after victory")
	app.net.checkpoint()
	var path=app.test_folder.path_join("solo.json")
	for garbage in ["{broken","{}","[]",'{"gold":"0","level":"1","zone":3,"bag":false}']:
		put(path,garbage)
		check(app.net.read_data("solo").gold=="180","recover from damaged main save")
		app.net.checkpoint()
		check(app.net._read_copy(path+".bak","solo").gold=="180","backup preserved")
	drop()
	new_game("skip")
	app.skip_intro()
	sim_time(46)
	check(app.net.sim.war.phase=="assault","skip keeps rotation")
	drop()
	new_game("skip")
	check(not app.walkthrough and app.net.sim.war.phase=="warning","skip persisted")
	app.display("pause")
	var light=app.light_mode
	app.toggle_quality()
	check(app.world.town.sun.shadow_enabled==light,"shadow budget")
	app.toggle_meter()
	check(app.state=="game" and app.monitor.running,"performance start")
	app.monitor.frame(0)
	app.monitor.frame(1000000)
	app.display("pause")
	app.toggle_meter()
	check(not app.monitor.running and app.net.read_data("fps_test").fps.size()==1,"saved report")
	drop()
	new_game("skip")
	check(app.light_mode!=light and app.monitor.values.size()==1,"retained graphics and report")
	drop()
	var model=Rules.new()
	model.add_player(1,"Host",{})
	model.add_player(2,"Guest",{})
	for j in 46*30: model.tick(1./30.)
	check(model.war.phase=="assault","shared clock runs")
	for expected in [854,855,900]:
		var bench=FPS.new()
		bench.begin(true)
		bench.frame(0)
		for second in 900:
			var fps=30 if second<expected else 24
			for f in fps: bench.frame(second*1000000+roundi(1000000.*(f+1)/fps))
		check(bench.values.size()==900 and bench.fast==expected and not bench.running,"900 one-second bins")
		check(bench.record()["pass"]==(expected>=855),"95 percent threshold")
		bench.load_record(bench.record())
		check(bench.fast==expected and bench.values.size()==900,"load 900 results")
	print("Mobile checks: ",checked," failed: ",failed," / two minutes, pause, recovery, old save, victory, skip, clock, FPS")
	quit(1 if failed else 0)
