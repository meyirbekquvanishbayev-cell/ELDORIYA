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
	var tmp=OS.get_cmdline_user_args()[0].path_join("chronicle"+str(Time.get_ticks_usec()))
	for language in 3:
		app=App.new()
		app.test_folder=tmp.path_join(str(language))
		DirAccess.make_dir_recursive_absolute(app.test_folder)
		root.add_child(app)
		app.set_language(language)
		app.begin("offline")
		app.net.set_physics_process(false)
		var sim=app.net.sim
		var p=sim.players[1]
		await process_frame
		touch(app.hud_refs.story)
		await process_frame
		check(app.state=="story" and app.net.freeze,"open pause story")
		scan(app.menu)
		touch(find_button(app.menu,"rare_hunts"))
		await process_frame
		check(app.story_tab==1,"gallery")
		scan(app.menu)
		touch(find_button(app.menu,"track_it"))
		await process_frame
		check(app.state=="game" and app.profile.mark==24 and app.world.near_id==24 and not app.net.freeze,"first target")
		app.net.action("spell")
		for n in 60:
			if p.mark<0: break
			if n%5==0: app.net.action("attack")
			sim.tick(.1)
			app.net._send()
		check(p.seen[48]==1 and p.echo==48 and p.mark==-1,"learn by battle")
		touch(app.hud_refs.echo)
		check(p.mist>0. and not app.world.actors.me.body.visible,"mist shown")
		app.net.action("home")
		check(app.world.effects.is_empty() and app.world.actors.me.body.visible,"effects removed")
		for i in 6:
			p.seen[i+48]=1
			p.echo_cd=0.
			app.net.action("bind",i+48)
			app.net.action("track",i+48)
			app.net.action("echo")
			app.net._send()
			await process_frame
			check(p.echo_cd>0,"echo "+str(i))
			if i==1: check(app.world.effects.me.has("ice"),"ice visual")
			if i==5: check(app.world.effects.me.has("fire"),"fire visual")
			app.display("magic")
			await process_frame
			scan(app.menu)
			app.display("game")
		p.towns=[-1,-2,1,2,0,1,2,1,1]
		p.contracts=[0,0,1,0,0,0,2,3,3]
		app.net.action("travel",3)
		app.open_story(2)
		await process_frame
		scan(app.menu)
		touch(find_button(app.menu,"restore_shop"))
		await process_frame
		check(app.state=="game" and p.towns[1]==2 and app.world.actors.has("trader"),"restored shop")
		for r in 3:
			for stage in [0,1,2,3,4,5,6,7,8,9]:
				p.chapters[r]=stage
				app.net._send()
				app.story_choose(r)
				await process_frame
				scan(app.menu)
		app.display("game")
		app.end_session()
		app.begin("offline")
		check(app.profile.chapters==[9,9,9] and app.profile.towns[1]==2 and app.profile.seen[53]>0,"reopen ledger")
		app.end_session()
		app.queue_free()
		await process_frame
	print("Story menus, touch and effects in three languages ",checks," checks / ",failed," failures")
	quit(1 if failed else 0)
