extends SceneTree
# Exercise a real loss, the one-click rematch and the deferred payout.
const App=preload("res://main.gd")
const Rules=preload("res://simulation.gd")
var app
var failed=0
var count=0
var output=""
var graphics=false

func check(yes,why):
	count+=1
	if yes: return
	failed+=1
	push_error(why)

func _initialize():
	output=OS.get_cmdline_user_args()[0].path_join("mentor"+str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(output)
	graphics=DisplayServer.get_name()!="headless"
	call_deferred("exercise")

func picture(key):
	if not graphics: return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(key+".png"))

func press(b):
	var touch=InputEventScreenTouch.new()
	touch.index=1
	touch.position=b.get_global_rect().get_center()
	touch.pressed=true
	root.push_input(touch,true)
	touch.pressed=false
	root.push_input(touch,true)

func exercise():
	for language in 3:
		var dir=output.path_join(str(language))
		DirAccess.make_dir_recursive_absolute(dir)
		app=App.new()
		app.test_folder=dir
		root.add_child(app)
		app.set_language(language)
		app.light_mode=true
		app.choose_game("offline")
		app.choose_school(2)
		app.begin("offline")
		app.net.set_physics_process(false)
		var s=app.net.sim
		var h=app.hud_refs
		await process_frame
		check(h.mentor.visible and h.speech.text==app.t("mentor_wolf"),"mentor appears")
		check(h.skip.position.y+h.skip.size.y<h.center.y-141,"gesture area")
		app.world.intro=0.
		await picture("bridge"+str(language))
		press(h.tutorial)
		check(app.profile.quest[0]==1 and app.profile.echo==0,"contract and spell")
		check(h.speech.text==app.t("mentor_pair"),"link hint")
		press(h.tutorial)
		check(app.profile.links>0 and app.profile.shield>0,"first combo")
		check(h.speech.text==app.t("mentor_combo"),"rescue prompt")
		press(h.tutorial)
		check(app.state=="rescue","opened guild")
		app.defend()
		check(not h.mentor.visible,"mentor dismissed")
		for k in 900:
			s.tick(.066)
			if s.war.phase=="lost": break
		app.net._send()
		check(s.war.phase=="lost" and h.decision.visible and app.profile.pending<0,"retry offered")
		var sack=app.profile.bag.duplicate()
		await picture("loss"+str(language))
		press(h.decision)
		check(s.war.phase=="warning" and s.war.wave==0 and s.war.hp==180,"retry same town")
		check(app.profile.zone==3 and app.profile.bag==sack and app.profile.echo==0,"inventory preserved")
		check(not h.decision.visible and s.war.credit.is_empty(),"reset previous participation")
		for step in 1800:
			if step%8==0:
				for cmd in ["attack","spell","echo"]: s.act(1,cmd)
			s.tick(.066)
			if s.war.phase=="won": break
		app.net._send()
		check(app.profile.pending==3 and h.decision.visible,"payout choice")
		press(h.decision)
		check(app.state=="rescue","choice panel")
		await picture("payout"+str(language))
		app.go_hunt()
		check(app.profile.pending==3 and app.state=="game","reward held")
		app.return_guild()
		app.collect()
		app.collect()
		check(app.profile.gold=="180" and app.profile.rescues==1,"no duplicate claim")
		app.end_session()
		app.sound.shutdown()
		if graphics: await create_timer(.18).timeout
		app.queue_free()
		await process_frame
	# Joining a shared retry must never reset a teammate's encounter.
	var group=Rules.new()
	for id in [1,2,3]: group.add_player(id,"P"+str(id),{},id)
	group.act(1,"defend")
	group.act(2,"defend")
	group.war.finish(group,false)
	group.act(3,"travel",3)
	group.act(3,"retry")
	check(group.war.phase=="lost","spectator cannot restart raid")
	group.act(1,"retry")
	group.war.hp=156
	group.act(1,"retry")
	group.act(2,"retry")
	check(group.war.hp==156 and group.war.defenders.size()==2,"second player rejoins")
	group.war.finish(group,false)
	group.remove_player(2)
	check(not group.war.retry_roster.has(2),"disconnected hero removed")
	group.tick(26.)
	group.act(1,"retry")
	check(group.war.town==4 and group.war.retry_roster.is_empty(),"next town unaffected")
	print("Mentor and replay checks ",count," failed ",failed)
	quit(1 if failed else 0)
