extends SceneTree
const App=preload("res://main.gd")
const Server=preload("res://private_server.gd")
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
	var tmp=OS.get_cmdline_user_args()[0].path_join("control"+str(Time.get_ticks_usec()))
	var server=Server.new()
	root.add_child(server)
	check(server.start(0,tmp.path_join("db"))==OK,"server running")
	var address="ws://127.0.0.1:"+str(server.port)
	for language in 3:
		app=App.new()
		app.test_folder=tmp.path_join(str(language))
		DirAccess.make_dir_recursive_absolute(app.test_folder)
		root.add_child(app)
		app.set_language(language)
		await process_frame
		scan(app.menu)
		app.display("internet")
		await process_frame
		scan(app.menu)
		touch(find_button(app.menu,"private_new"))
		check(app.state=="internet","empty endpoint refused")
		app.server_field.text=address
		touch(find_button(app.menu,"private_join"))
		check(app.state=="internet","empty room code refused")
		touch(find_button(app.menu,"private_new"))
		check(app.state=="choose","creation prompts for school")
		app.selected=4
		app.begin(app.pending_mode)
		for i in 90:
			await physics_frame
			if app.state!="wait": break
		check(app.state=="game","game launched")
		if app.state!="game": quit(2);return
		var invitation=app.Invite.ticket(address,app.invite_code)
		touch(app.hud_refs.link)
		await process_frame
		check(app.state=="team","team")
		scan(app.menu)
		check(find_button(app.menu,"copy_invite")!=null,"copy option")
		app.end_session()
		await physics_frame
		app.display("internet")
		await process_frame
		scan(app.menu)
		touch(find_button(app.menu,"resume_private"))
		for i in 90:
			await physics_frame
			if app.state!="wait": break
		check(app.state=="game" and app.profile.school==4,"one touch resume")
		app.end_session()
		app.display("internet")
		app.server_field.text=""
		app.code_field.text=invitation
		touch(find_button(app.menu,"private_join"))
		check(app.state=="choose" and app.internet_addr==address and app.pending_mode=="private_join","full ticket")
		app.go_back()
		check(app.state=="internet","school back")
		for reason in ["join_error","room_unknown","room_full","link_down","server_full","cloud_save_error","room_limit","bad_server","seat_busy"]:
			app._error(reason)
			await process_frame
			scan(app.menu)
			app.go_back()
			check(app.state=="internet" and app.retry_left<=0,"return "+reason)
		app.go_back()
		check(app.state=="start","back to start")
		app.sound.shutdown()
		app.queue_free()
		await process_frame
	server.shutdown()
	print("Private controls ",checks," checks / ",failed," failures in UZ RU EN")
	quit(1 if failed else 0)
