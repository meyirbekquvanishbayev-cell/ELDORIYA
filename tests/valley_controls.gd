extends SceneTree
const App=preload("res://main.gd")
const V=preload("res://valley.gd")
var app
var checks=0
var failed=0
func _initialize():
	call_deferred("cases")
func check(yes,msg):
	checks+=1
	if not yes:
		failed+=1
		push_error(msg)
func scan(node):
	for c in node.get_children():
		if not c is Control or not c.is_visible_in_tree(): continue
		if c is Button and c.text:
			var r=c.get_global_rect()
			var font=c.get_theme_font("font")
			var text_size=font.get_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,-1,c.get_theme_font_size("font_size"))
			check(text_size.x<c.size.x-1,"button overflow "+c.text)
			check(r.position.x>=0 and r.position.y>=0 and r.end.x<=app.W+1 and r.end.y<=app.H+1,"screen edge "+c.text)
		if c is Label and c.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			check(c.get_visible_line_count()==c.get_line_count(),"clipped "+c.text)
		scan(c)
func find_button(node,key):
	if node is Button and node.text==app.t(key): return node
	for c in node.get_children():
		var b=find_button(c,key)
		if b: return b
	return null
func touch(b):
	check(b!=null and b.visible,"button present")
	if b==null: return
	var pos=b.get_global_rect().get_center()
	var game=app.state=="game"
	for down in [true,false]:
		if game:
			var e=InputEventScreenTouch.new()
			e.position=pos
			e.index=1
			e.pressed=down
			root.push_input(e,true)
		else:
			var e=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=pos
			e.pressed=down
			root.push_input(e,true)
func walk():
	for i in 870:
		if app.net.sim.players[1].auto_walk==0: break
		app.net.sim.tick(1./30)
	app.net._send()
func cases():
	var tmp=OS.get_cmdline_user_args()[0].path_join("route"+str(Time.get_ticks_usec()))
	for language in 3:
		app=App.new()
		app.test_folder=tmp.path_join(str(language))
		DirAccess.make_dir_recursive_absolute(app.test_folder)
		root.add_child(app)
		app.set_language(language)
		app.begin("offline")
		app.net.set_physics_process(false)
		await process_frame
		touch(app.hud_refs.valley)
		await process_frame
		check(app.state=="valley","open valley")
		scan(app.menu)
		touch(find_button(app.menu,"enter_room"))
		await process_frame
		check(app.profile.place==V.HALL and app.near_keeper(),"in hall")
		touch(app.hud_refs.talk)
		check(app.state=="talk","speak")
		app.ask(["Aks g‘ori","Пещера","Cave"][language])
		check(app.answer.text==app.t("road_answer"),"route hint")
		app.display("game")
		touch(app.hud_refs.seek)
		touch(app.hud_refs.valley)
		await process_frame
		touch(find_button(app.menu,"cave_run"))
		await process_frame
		check(app.profile.place==V.WOODS,"road started")
		scan(app.hud)
		walk()
		await process_frame
		check(app.profile.place==V.CAVE and app.hud_refs.talk.text==app.t("open_box"),"chest prompt")
		scan(app.hud)
		touch(app.hud_refs.talk)
		check(app.profile.relic==1 and app.profile.gold=="60","chest loot")
		touch(app.hud_refs.talk)
		walk()
		check(app.profile.zone==3 and app.profile.place==0,"Tolzor")
		touch(app.hud_refs.valley)
		await process_frame
		scan(app.menu)
		touch(find_button(app.menu,"enter_room"))
		await process_frame
		touch(app.hud_refs.talk)
		await process_frame
		scan(app.menu)
		touch(find_button(app.menu,"forge_action"))
		check(app.profile.relic==2 and app.hud_refs.objective.text==app.t("relic2"),"amulet")
		touch(app.hud_refs.seek)
		touch(app.hud_refs.valley)
		await process_frame
		touch(find_button(app.menu,"bridge_run"))
		walk()
		check(app.profile.zone==0 and app.profile.place==0,"return")
		app.end_session()
		app.begin("offline")
		check(app.profile.zone==0 and app.profile.relic==2 and app.profile.gold=="60","reopen")
		app.end_session()
		app.queue_free()
		await process_frame
	print("Valley touch, saves and layout in three languages ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
