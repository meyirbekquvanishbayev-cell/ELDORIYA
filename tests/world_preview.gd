extends SceneTree
const World=preload("res://world.gd")
const Sim=preload("res://simulation.gd")
const Lang=preload("res://language.gd")
func _initialize():
	start.call_deferred()
func start():
	var game=World.new()
	game.lang=Lang.new()
	root.add_child(game)
	var sim=Sim.new()
	sim.add_player(1,"Arslan",{})
	for i in [0,1]:
		sim.act(1,"travel",i)
		game.refresh(sim.snapshot(1))
		for j in 5: await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]+"/world"+str(i)+".png")
		print("City preview ",i)
	quit()
