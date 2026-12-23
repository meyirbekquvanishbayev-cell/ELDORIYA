extends SceneTree
const App=preload("res://main.gd")
var app
func _initialize():
	app=App.new()
	app.name="Eldoria"
	app.test_folder=OS.get_cmdline_user_args()[0].path_join("inputs"+str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(app.test_folder)
	call_deferred("start")
func mouse(pos,down):
	var e=InputEventMouseButton.new()
	e.position=pos
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)
func click(pos):
	mouse(pos,true)
	mouse(pos,false)
func touch(pos,down,id=0):
	var e=InputEventScreenTouch.new()
	e.position=pos
	e.index=id
	e.pressed=down
	root.push_input(e,true)
func tap(pos):
	touch(pos,true)
	touch(pos,false)
func button_in(node,s):
	if node is Button and node.text.trim_suffix("   ›")==s: return node
	for child in node.get_children():
		var b=button_in(child,s)
		if b: return b
	return null
func press(key):
	var b=button_in(app.menu,app.t(key))
	assert(b!=null)
	click(b.get_global_rect().get_center())
func start():
	root.add_child(app)
	await process_frame
	press("offline")
	await process_frame
	assert(app.state=="choose")
	press("school_enter")
	await process_frame
	assert(app.state=="game")
	var mid=app.hud_refs.talk.get_global_rect().get_center()
	tap(mid)
	await process_frame
	assert(app.state=="talk")
	press("quest")
	await process_frame
	assert(app.state=="quest")
	press("accept")
	await process_frame
	assert(app.state=="game" and app.profile.quest[0]==0)
	var stick=app.hud_refs.center+Vector2(56,0)
	touch(stick,true,1)
	touch(app.hud_refs.spell.get_global_rect().get_center(),true,2)
	await process_frame
	assert(app.stick.x>0.5 and app.profile.bag[0]==1)
	touch(stick,false,1)
	touch(app.hud_refs.spell.get_global_rect().get_center(),false,2)
	assert(app.stick==Vector2.ZERO)
	click(mid)
	await process_frame
	assert(app.state=="talk")
	press("quest")
	await process_frame
	press("claim")
	await process_frame
	assert(app.state=="trade")
	press("sell")
	assert(app.profile.level=="2" and app.profile.gold=="70")
	app.display("game")
	await process_frame
	click(button_in(app.hud,app.t("magic")).get_global_rect().get_center())
	assert(app.state=="magic")
	app.press_page("game")
	var point=Vector2(app.W/2,app.H/2)
	mouse(point,true)
	var move=InputEventMouseMotion.new()
	move.relative=Vector2(120,-60)
	move.position=point+move.relative
	root.push_input(move,true)
	mouse(move.position,false)
	assert(app.world.heading!=0)
	app.end_session()
	app.queue_free()
	await process_frame
	print("Menu input, joystick + concurrent magic, keyboard/mouse layout and first quest passed")
	quit()
