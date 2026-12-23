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
func cases():
	var tmp=OS.get_cmdline_user_args()[0].path_join("room"+str(Time.get_ticks_usec()))
	for l in 3:
		app=App.new()
		app.test_folder=tmp.path_join(str(l))
		DirAccess.make_dir_recursive_absolute(app.test_folder)
		root.add_child(app)
		app.set_language(l)
		app.begin("host")
		app.net.set_physics_process(false)
		await process_frame
		touch(app.hud_refs.link)
		await process_frame
		check(app.state=="team","roster button")
		scan(app.menu)
		var snap=app.net.snapshot
		for n in range(1,8):
			snap.party.append([n+1,"Nodir"+str(n),n,n,64,110,n%5,n%2==1,"12"])
		snap.count=8
		app.display("team")
		await process_frame
		scan(app.menu)
		app.go_back()
		check(app.state=="game","team view closed")
		snap.count=1
		app.end_session()
		for reason in ["host_left","version_mismatch","join_error","seat_busy","link_down"]:
			app._error(reason)
			await process_frame
			scan(app.menu)
			check(app.state=="interrupted" and app.retry_reason==reason,"reason "+reason)
			if reason=="link_down": check(app.retry_left>0,"auto retry countdown")
			else: check(app.retry_left<=0,"no unsolicited retry")
			app.go_back()
			check(app.state=="online" and app.retry_left==0,"cancel retry")
		app.recent_room={"ip":"127.0.0.1","school":6}
		app.display("online")
		await process_frame
		scan(app.menu)
		touch(find_button(app.menu,"last_session"))
		check(app.state=="wait" and app.selected==6,"quick rejoin")
		app.cancel_wait()
		app.queue_free()
		await process_frame
	print("Roster, recovery and controls ",checks," checks / ",failed," failures in UZ RU EN")
	quit(1 if failed else 0)
