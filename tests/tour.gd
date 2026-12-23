extends SceneTree
# The movie uses the game controls with a fresh offline profile, 20 fps.
const App=preload("res://main.gd")
var app
var frame=0
var won_at=-1
var evaded=0
var wave_mark=0
var last_wave=0
var dashed_frame=-100
func _initialize():
	var temp=OS.get_cmdline_user_args()[0]
	app=App.new()
	app.name="Eldoria"
	app.test_folder=temp.path_join("tour"+str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(app.test_folder)
	call_deferred("launch")
func launch():
	root.add_child(app)
	app.set_language(0)
func _process(_dt):
	if not app.is_inside_tree(): return false
	frame+=1
	match frame:
		1: app.nick="Arslan"
		35: app.choose_game("offline")
		53: app.choose_school(2)
		77: app.begin("offline")
		113: app.lesson_action()
		149: app.lesson_action()
		195: app.press_page("magic")
		239: app.display("game")
		251: app.lesson_action()
		298: app.defend()
		322: app.stick=Vector2(.72,-.64)
		334: app.stick=Vector2.ZERO
	if frame>334 and won_at<0:
		var d=app.net.snapshot.war
		var rot=clampf((frame-334.0)/24.,0,1)
		var goal=atan2(app.profile.pos.x,maxf(6.3,9.8+app.profile.pos.y))
		app.world.heading=lerp_angle(app.world.heading,rot*(goal+.061*sin(frame*.041)),.17)
		app.world.tilt=lerpf(app.world.tilt,.17+rot*(.055+.034*sin(frame*.044)),.18)
		if d.phase=="assault":
			if d.wave!=last_wave:
				wave_mark=frame
				last_wave=d.wave
			if d.fuse>1.32 and d.fuse<1.54 and d.attack_id!=evaded: app.stick=Vector2(0,.48)
			if d.fuse>0 and d.fuse<1.32 and d.attack_id!=evaded:
				evaded=d.attack_id
				print("Dash ",frame)
				app.dash()
				app.stick=Vector2.ZERO
				dashed_frame=frame
			if frame==dashed_frame+30: app.stick=Vector2(0,-.93)
			if frame==dashed_frame+51: app.stick=Vector2.ZERO
			if frame> wave_mark+37:
				if frame%12==0 and app.world.nearest_distance<=13.8: app.attack()
				if frame%11==0 and app.world.nearest_distance<18.9: app.cast_spell()
				if frame%14==0 and app.world.nearest_distance<18.9: app.cast_beast()
		if app.profile.pending>=3:
			won_at=frame
			print("Won ",won_at," ",app.profile.pos," combos ",app.profile.links," dodged ",evaded)
	if won_at>0:
		match frame-won_at:
			24:
				if not app.near_keeper(): app.return_guild()
			39: app.open_guild("rescue")
			79: app.collect()
			118: app.open_guild("ranks")
			159: app.sound.shutdown()
			165:
				print("Tour OK, rescues ",app.profile.rescues," gold ",app.profile.gold)
				quit(0 if app.profile.rescues==1 and evaded>=1 and app.profile.links>0 else 1)
	if frame%80==0 and frame>77: print("Frame ",frame," ",app.state," ",app.net.snapshot.war.phase," wave ",app.net.snapshot.war.wave," crystal ",app.net.snapshot.war.hp)
	if frame>=1410: quit(2)
	return false
