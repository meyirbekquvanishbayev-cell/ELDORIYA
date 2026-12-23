extends SceneTree
const App=preload("res://main.gd")
var app
var path
var graphical=false
func _initialize():
	path=OS.get_cmdline_user_args()[0]
	graphical=DisplayServer.get_name()!="headless"
	app=App.new()
	app.name="Eldoria"
	app.test_folder=path.path_join("profile"+str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(app.test_folder)
	call_deferred("check_game")
func shot(n:String):
	await process_frame
	await process_frame
	if graphical:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join(n+".png"))
	print("view ",n)
func check_game():
	root.add_child(app)
	app.set_language(0)
	await shot("main")
	app.choose_game("offline")
	await shot("choice")
	app.begin("offline")
	for j in 3: await process_frame
	await shot("game")
	app.open_guild()
	await shot("talk")
	app.display("ranks")
	await shot("ranks")
	app.display("talk")
	app.ask("Darajam qanday?")
	assert(app.answer.text.contains("100"))
	app.display("quest")
	await shot("quest")
	app.task_action("accept")
	app.cast_spell()
	assert(app.profile.bag[0]==1)
	app.open_guild("quest")
	app.task_action("claim")
	app.sell()
	assert(app.profile.level=="2" and app.profile.gold=="70")
	app.ui.clear_all(app.pop)
	app.display("travel")
	await shot("travel")
	app.travel(1)
	await shot("snow")
	app.display("magic")
	await shot("magic")
	app.equip(1)
	app.travel(2)
	app.go_hunt()
	await shot("drakes")
	app.return_guild()
	app.display("rescue")
	await shot("rescue")
	app.defend()
	await shot("defend")
	app.travel(2)
	app.net.action("home")
	app.display("pause")
	await shot("pause")
	app.set_language(1)
	app.display("magic")
	await shot("magic_ru")
	app.set_language(2)
	app.display("online")
	await shot("net")
	app.end_session()
	app.begin("offline")
	assert(app.profile.level=="2" and app.profile.zone==2 and app.profile.echo==0 and app.profile.spell==1)
	app.end_session()
	await process_frame
	app.queue_free()
	await create_timer(.75).timeout
	print("Screen and save checks completed")
	quit(0)
