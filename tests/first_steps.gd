extends SceneTree
const App=preload("res://main.gd")
var app
var tmp
func _initialize():
	tmp=OS.get_cmdline_user_args()[0].path_join("lesson"+str(Time.get_ticks_usec()))
	call_deferred("run")
func run():
	for s in 8:
		app=App.new()
		app.test_folder=tmp.path_join(str(s))
		DirAccess.make_dir_recursive_absolute(app.test_folder)
		root.add_child(app)
		app.set_language(s%3)
		app.choose_game("offline")
		app.choose_school(s)
		app.begin("offline")
		await process_frame
		assert(app.hud_refs.tutorial.visible and app.profile.school==s)
		for step in 10:
			if app.profile.awakened: break
			app.lesson_action()
			for n in 20: app.net.sim.tick(.033)
			app.net._send()
		assert(app.profile.awakened and app.profile.echo>=0)
		app.lesson_action()
		assert(app.state=="rescue")
		app.defend()
		assert(app.state=="game" and app.profile.zone==3 and not app.hud_refs.tutorial.visible)
		var before=app.profile.pos
		app.dash()
		var next=app.profile.pos
		assert(before.distance_to(next)>5.)
		app.dash()
		assert(app.profile.pos==next)
		app.end_session()
		app.begin("offline")
		assert(app.profile.school==s and app.profile.awakened)
		app.end_session()
		app.queue_free()
		await process_frame
		print("Opening and dodge OK ",s)
	app=App.new()
	app.test_folder=tmp.path_join("optional")
	DirAccess.make_dir_recursive_absolute(app.test_folder)
	root.add_child(app)
	app.begin("offline")
	app.skip_intro()
	app.end_session()
	app.begin("offline")
	assert(not app.hud_refs.tutorial.visible)
	app.end_session()
	app.queue_free()
	await process_frame
	print("Optional tutorial skipped and persisted")
	quit(0)
