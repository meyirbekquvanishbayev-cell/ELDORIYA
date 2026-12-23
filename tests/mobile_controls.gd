extends SceneTree
const App=preload("res://main.gd")
var app
var checks=0
var fail=0

func _initialize(): call_deferred("run")
func verify(ok,where):
	checks+=1
	if not ok:
		fail+=1
		push_error(where)
func screen_finger(id,point,down):
	var event=InputEventScreenTouch.new()
	event.index=id
	event.position=point
	event.pressed=down
	root.push_input(event,true)
func tap2(control):
	var xy=control.get_global_rect().get_center()
	screen_finger(2,xy,true)
	screen_finger(2,xy,false)
func bounds(tree,section):
	for child in tree.get_children():
		if not child is Control or not child.is_visible_in_tree(): continue
		if child is Button and not child.text.is_empty():
			var dims=child.get_global_rect()
			var caption=child.text
			var font=child.get_theme_font("font")
			var fontsize=child.get_theme_font_size("font_size")
			var tw=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fontsize).x
			verify(tw<=child.size.x-2,section+" wide button: "+caption+" "+str(tw)+" / "+str(child.size.x))
			verify(dims.position.x>=-1 and dims.position.y>=-1 and dims.end.x<=app.W+1 and dims.end.y<=app.H+1,section+" outside: "+caption)
		bounds(child,section)
func run():
	var tmp=OS.get_cmdline_user_args()[0].path_join("mobile_controls"+str(Time.get_ticks_usec()))
	for language in 3:
		app=App.new()
		app.test_folder=tmp.path_join(str(language))
		DirAccess.make_dir_recursive_absolute(app.test_folder)
		root.add_child(app)
		app.set_language(language)
		await process_frame
		bounds(app.menu,"start")
		app.choose_game("offline")
		await process_frame
		bounds(app.menu,"choose")
		app.begin("offline")
		await process_frame
		bounds(app.hud,"play")
		var hold=app.hud_refs.center+Vector2(42,-20)
		screen_finger(1,hold,true)
		tap2(app.hud_refs.spell)
		verify(app.stick.length()>.4 and app.profile.echo==0,"moving + spell")
		var center=Vector2(app.W*.55,app.H*.47)
		screen_finger(3,center,true)
		var gesture=InputEventScreenDrag.new()
		gesture.position=center+Vector2(88,28)
		gesture.relative=Vector2(88,28)
		gesture.index=3
		root.push_input(gesture,true)
		verify(absf(app.world.heading)>.1 and app.stick_finger==1,"moving + camera")
		screen_finger(3,gesture.position,false)
		tap2(app.hud_refs.dash)
		verify(app.profile.dash>3 and app.stick_finger==1,"moving + dodge")
		screen_finger(1,hold,false)
		verify(app.stick==Vector2.ZERO and app.view_finger==-1,"release")
		app.return_guild()
		for mode in ["pause","magic","travel","talk","ranks","rescue","quest","bag"]:
			app.display(mode)
			await process_frame
			bounds(app.menu,mode+str(language))
		app.end_session()
		app.queue_free()
		await process_frame
	print("Touch and menu checks ",checks,", failed ",fail," (UZ / RU / EN)")
	quit(1 if fail else 0)
