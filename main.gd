extends Node
const Network=preload("res://session.gd")
const Sim=preload("res://simulation.gd")
const V=preload("res://valley.gd")
const World=preload("res://world.gd")
const Language=preload("res://language.gd")
const Kit=preload("res://ui.gd")
const Tones=preload("res://sound.gd")
const portraits=preload("res://assets/mages.png")
var selected=0
var pending_mode="offline"
var book_city=-1
var shutting_down=false
var walkthrough=true
var light_mode=false
var monitor=preload("res://performance.gd").new()
var foreground=true
var beat=0.0
var notification_time=0.
var rescue_refs=[]
var net=Network.new()
var lang=Language.new()
var ui=Kit.new()
var sound=Tones.new()
var layer=CanvasLayer.new()
var hud=Control.new()
var menu=Control.new()
var pop=Control.new()
var state="start"
var W=1280.0
var H=720.0
var nick="Arslan"
var address=""
var world
var dedicated=false
var profile={}
var hud_refs={}
var touch_buttons=[]
var touch_ids={}
var stick=Vector2.ZERO
var view_finger=-1
var stick_finger=-1
var aiming=false
var chopping=false
var talktopic="hello"
var answer
var prompt
var speaking=false
var popup_time=0.0
var hit_timer=0.0
var gui_key=""
var test_folder=""
const Invite=preload("res://invitation.gd")
const PrivateServer=preload("res://private_server.gd")
var internet_mode=false
var internet_addr=""
var invite_code=""
var recent_private={}
var server_field
var code_field
var retry_reason=""
var retry_left=0.
var retry_number=0
var auto_retry=false
var retry_text
var recent_room={}
var team_key=""
var team_status

func t(key,args=[]): return lang.t(key,args)
func item(key,id): return lang.item(key,id)
func _ready():
	net.name="Session"
	add_child(net)
	if test_folder!="": net.save_dir=test_folder
	if "--eldoria-private" in OS.get_cmdline_user_args():
		dedicated=true
		var cloud=PrivateServer.new()
		add_child(cloud)
		var err=cloud.launch()
		if err!=OK:
			push_error("Eldoria room server unavailable (%d)"%err)
			get_tree().quit(2)
		return
	dedicated="--eldoria-server" in OS.get_cmdline_user_args()
	if dedicated:
		net.issue.connect(func(err): push_error(err);get_tree().quit(2))
		net.play("server","")
		print("Eldoria session • UDP ",Network.PORT)
		return
	add_child(sound)
	add_child(layer)
	for c in [hud,menu,pop]:
		layer.add_child(c)
		c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	light_mode=bool(net.read_data("visuals").get("light",OS.has_feature("mobile")))
	monitor.load_record(net.read_data("fps_test"))
	sound.enabled=bool(net.read_data("score").get("on",true))
	var user_data=net.read_data("identity")
	recent_room=net.read_data("recent_room")
	recent_private=net.read_data("last_private")
	internet_addr=Invite.address(str(recent_private.get("url","")))
	nick=str(user_data.get("name",nick))
	address=str(user_data.get("address",""))
	selected=clampi(int(user_data.get("school",0)),0,7)
	lang.lang=clampi(int(net.read_data("settings").get("language",0)),0,2)
	net.changed.connect(_receive)
	net.notice.connect(_notice)
	net.issue.connect(_error)
	get_viewport().size_changed.connect(_resize)
	get_tree().set_quit_on_go_back(false)
	get_tree().set_auto_accept_quit(false)
	_resize()

func _resize():
	if dedicated: return
	var size=get_viewport().get_visible_rect().size
	W=size.x
	H=size.y
	for c in [hud,menu,pop]: ui.rect(c,0,0,W,H)
	if world: build_hud()
	if state!="game": display(state)
func no_input():
	stick=Vector2.ZERO
	net.input_dir=Vector2.ZERO
	stick_finger=-1
	view_finger=-1
	chopping=false
	aiming=false
	touch_ids.clear()

func _receive(data):
	var first=not world
	var prev=profile
	profile=data.me
	if first:
		reset_retry()
		if net.mode=="internet":
			invite_code=net.private_link.code
			internet_addr=net.private_link.url
			selected=profile.school
			recent_private={"url":internet_addr,"code":invite_code,"school":selected,"name":profile.nick}
			if not net.write_data("last_private",recent_private): toast(t("save_error"))
			elif pending_mode=="private_new": toast(t("invite_ready"))
			pending_mode="private_join"
		if net.mode=="join":
			selected=profile.school
			recent_room={"ip":address,"school":selected}
			net.write_data("recent_room",recent_room)
		walkthrough=data.war.phase=="waiting" if net.mode=="offline" else not bool(net.read_data("guide_choice").get("skip",false)) and profile.rescues==0 and (profile.level=="1" or profile.echo<0 or not profile.awakened)
		world=World.new()
		world.lang=lang
		add_child(world)
		world.set_quality(light_mode)
		state="game"
		ui.clear_all(menu)
		hud.visible=true
		build_hud()
	if not prev.is_empty() and prev.level!=profile.level:
		sound.play_cue("prize")
	world.refresh(data)
	sound.combat=profile.place==0 and profile.zone==data.war.zone and data.war.phase in ["warning","rest","assault"]
	update_hud()
	if state=="team":
		if team_key!=roster_key(): display("team")
		else: team_status.text=lang.status(data.war)
	if state in ["quest","trade","bag","talk","guide","rescue","ranks","story"]:
		var key=signature()
		if gui_key!=key:
			display(state)
		elif state=="rescue": update_rescue()
	if state=="game" and profile.place==0 and profile.quest[profile.zone]==Sim.quest_size(profile,profile.zone):
		hud_refs.info.add_theme_color_override("font_color",ui.jade)
func signature():
	var d=net.snapshot.war
	return str([profile.place,profile.relic,profile.zone,profile.quest,profile.bag,profile.done,profile.gold,profile.level,profile.xp,profile.pending,d.zone if state=="rescue" else -1,d.phase if state=="rescue" else "",d.joined,near_keeper(),profile.chapters,profile.towns,profile.contracts,profile.seen,profile.echo])
func reset_retry():
	retry_number=0
	retry_left=0.
	auto_retry=false

func _error(key):
	end_session()
	if key=="host_error":
		display("online")
		toast(t(key))
		return
	if key=="link_down":
		auto_retry=true
		retry_number=0
	if key not in ["join_error","link_down","seat_busy"]: reset_retry()
	retry_reason="link_down" if auto_retry and key=="join_error" else key
	if internet_mode and retry_reason in ["join_error","link_down"]:
		retry_reason="private_down" if auto_retry else "private_error"
	retry_left=[1.5,3.,5.][retry_number] if auto_retry and retry_number<3 else 0.
	display("interrupted")

func retry_now():
	retry_left=0.
	if auto_retry: retry_number+=1
	begin(pending_mode if internet_mode else "join")

func change_ip():
	reset_retry()
	display("internet" if internet_mode else "online")

func rejoin_last():
	reset_retry()
	address=str(recent_room.ip)
	selected=clampi(int(recent_room.school),0,7)
	begin("join")
func end_session():
	if net.mode=="host" and net.snapshot.get("count",1)>1:
		if net.closing: return
		net.announce_close()
		no_input()
		# Keep polling until guests receive the close notice or the grace period ends.
		await net.finish_notice()
	elif net.mode=="host": net.announce_close()
	if monitor.running: stop_meter()
	sound.combat=false
	net.stop()
	no_input()
	if world:
		world.queue_free()
		world=null
	profile={}
	hud.visible=false
	ui.clear_all(hud)
	hud_refs={}
	touch_buttons=[]
	display("start")
func _notice(key,args):
	var msg=lang.format_event(key,args)
	if key=="step_aside":
		sound.play_cue("alarm")
		return
	if key in ["link","team_link"]: sound.play_cue("combo")
	if key=="wave_start": sound.play_cue("alarm")
	if key=="range" and not net.snapshot.is_empty() and net.snapshot.war.joined: return
	if notification_time>0 and key in ["range","drop","wave_start","link","team_link"]: return
	if key in ["learned","link","team_link","town_saved","collected","dodge","ward"]: notification_time=1.25
	if key in ["sold","claimed"]:
		sound.play_cue("prize")
		msg+="    •    "+t("level")+" "+ui.short(profile.level)
	if key in ["drop","learned"]: sound.play_cue("loot")
	if key in ["town_saved","collected","found_stone","made_charm","chapter_paid","caravan_paid","fixed"]: sound.play_cue("prize")
	toast(msg)
func toast(msg):
	ui.clear_all(pop)
	var y=95 if state=="game" else H-62
	var width=clampf(ui.bold.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+68,240,W-60)
	var bg=ui.panel(pop,(W-width)/2,y,width,48,Color("0a1429f4"),ui.gold,7)
	ui.label(bg,msg,7,1,width-14,46,19,ui.parchment,1,ui.bold)
	popup_time=1.77

func set_language(i):
	lang.lang=i
	net.write_data("settings",{"language":i})
	if world:
		build_hud()
		world.refresh(net.snapshot)
		update_hud()
	display(state)

func language_bar(parent,x,y):
	for i in 3:
		ui.button(parent,["UZ","RU","EN"][i],x+75*i,y,66,48,set_language.bind(i),"gold" if lang.lang==i else "glass",18)
func display(page):
	if page!="game":
		monitor.suspend()
		if page=="pause" and state!="pause":
			net.checkpoint()
			if monitor.running: save_meter()
	if page!="game" and state!=page:
		ui.clear_all(pop)
		popup_time=0
	if speaking and state in ["talk","guide"]:
		speaking=false
		DisplayServer.tts_stop()
	ui.clear_all(menu)
	no_input()
	if page=="magic" and state!="magic": book_city=profile.zone
	state=page
	if page in ["online","internet"]: internet_mode=page=="internet"
	team_status=null
	retry_text=null
	net.freeze=page=="pause" or (page=="story" and net.mode=="offline")
	menu.visible=true
	hud.visible=page=="game"
	if not profile.is_empty(): gui_key=signature()
	match page:
		"start","online","wait": start_screen()
		"internet": internet_screen()
		"team": party_screen()
		"interrupted": interrupted_screen()
		"game": menu.visible=false;update_hud()
		"pause": pause_screen()
		"travel": travel_screen()
		"valley": valley_screen()
		"story": story_screen()
		"forge": forge_screen()
		"magic": magic_screen()
		"talk","quest","trade","guide","bag","ranks","rescue": guild_screen()
		"choose": choose_screen()
func press_page(page):
	sound.play_cue("press")
	display(page)
func begin(kind):
	if nick.strip_edges().is_empty(): nick="Arslan"
	sound.play_cue("prize")
	internet_mode=kind in ["private_join","private_new"]
	if internet_mode:
		display("wait")
		net.play_private(internet_addr,nick,selected,invite_code if kind=="private_join" else "")
		return
	if kind=="join": display("wait")
	net.play(kind,nick,address,"",selected)
func cancel_wait():
	reset_retry()
	net.stop()
	display("internet" if internet_mode else "online")
func music_switch():
	sound.enabled=not sound.enabled
	net.write_data("score",{"on":sound.enabled})
	display(state)
func start_screen():
	ui.pic(menu,ui.dawn,0,0,W,H)
	ui.gradient(menu,0,0,W*.72,H,Color("071125ee"),Color("070e2200"))
	ui.gradient(menu,0,H*.74,W,H*.26,Color("00111900"),Color("061419ba"),true)
	language_bar(menu,W-258,26)
	ui.button(menu,t("music_on" if sound.enabled else "music_off"),W-447,26,175,48,music_switch,"glass",17)
	var x=74
	var y=(H-644)/2
	var title=ui.label(menu,"ELDORIA",x-3,y+30,560,112,104,ui.parchment,0,ui.title)
	title.add_theme_color_override("font_shadow_color",Color("122321"))
	title.add_theme_constant_override("shadow_offset_y",3)
	ui.fill(menu,x,y+163,44,2,ui.gold)
	ui.label(menu,t("title").to_upper(),x+60,y+144,449,40,23,ui.gold,0,ui.bold)
	if state!="wait":
		ui.label(menu,t("player_name"),x,y+224,450,34,20,ui.parchment,0,ui.bold)
		var name_field=ui.field(menu,nick,t("player_name"),x,y+266,419,57,16)
		name_field.text_changed.connect(func(s): nick=s)
	match state:
		"start":
			ui.button(menu,t("offline"),x,y+355,419,72,choose_game.bind("offline"),"gold",25)
			ui.button(menu,t("wifi_play"),x,y+442,419,72,press_page.bind("online"),"glass",24)
			ui.button(menu,t("private_play")+"    ›",x,y+529,419,72,press_page.bind("internet"),"active",25)
		"online":
			var ip=ui.field(menu,address,t("address"),x,y+334,419,57,45)
			ip.text_changed.connect(func(s): address=s)
			ip.text_submitted.connect(func(_v): choose_game("join"))
			ui.button(menu,t("host"),x,y+408,207,62,choose_game.bind("host"),"gold",19)
			ui.button(menu,t("join"),x+216,y+408,203,62,choose_game.bind("join"),"active",19)
			ui.label(menu,t("net_info"),x,y+478,437,99,19,ui.parchment,0,ui.regular,true)
			ui.button(menu,t("back"),x,y+583,136,51,press_page.bind("start"),"glass",18)
			if recent_room.has_all(["ip","school"]) and str(recent_room.ip).is_valid_ip_address():
				ui.button(menu,t("last_session"),x+146,y+583,273,51,rejoin_last,"active",17)
		"wait":
			ui.label(menu,t("private_joining" if internet_mode else "connecting"),x,y+290,500,60,28,ui.parchment,0,ui.bold)
			ui.button(menu,t("back"),x,y+383,285,63,cancel_wait,"glass",20)
	ui.label(menu,"0.9.0   /   ELDORIA",W-254,H-65,217,31,15,ui.parchment,2,ui.bold)

func window_panel(w,h):
	ui.fill(menu,0,0,W,H,Color("040b1296"))
	var q=ui.panel(menu,(W-w)/2,(H-h)/2,w,h,ui.dark,ui.line,18)
	ui.button(q,"×",w-68,15,51,50,press_page.bind("game"),"glass",31)
	return q
func save_meter():
	if not net.write_data("fps_test",monitor.record()): toast(t("save_error"))

func stop_meter():
	monitor.running=false
	monitor.suspend()
	save_meter()

func toggle_quality():
	if monitor.running: return
	light_mode=not light_mode
	net.write_data("visuals",{"light":light_mode})
	world.set_quality(light_mode)
	display("pause")

func toggle_meter():
	if monitor.running:
		stop_meter()
		display("pause")
	else:
		monitor.begin(light_mode)
		display("game")

func pause_screen():
	var q=window_panel(860,626)
	ui.label(q,t("pause"),35,14,444,72,49,ui.parchment,0,ui.title)
	language_bar(q,534,22)
	ui.button(q,t("music_on" if sound.enabled else "music_off"),337,22,181,48,music_switch,"glass",16)
	var mode=t("offline") if net.mode=="offline" else t("online")+"   ·   "+str(net.snapshot.count)+" / 8"
	if net.mode=="internet": mode=t("private_hall")+"    ·    "+Invite.pretty(invite_code)+"    ·    "+str(net.snapshot.count)+" / 8"
	if net.mode=="host" and not net.listen_ip.is_empty(): mode+="   ·   IP  "+net.listen_ip
	ui.label(q,mode,40,106,770,40,24,ui.jade,0,ui.bold)
	ui.label(q,t("mobile_help" if OS.has_feature("mobile") else "help"),40,149,775,100,19,ui.text,0,ui.regular,true)
	var rank=Sim.rank(profile.level)
	if rank=="∞": rank=t("infinity")+"  ∞"
	ui.label(q,t("rank")+"  "+rank+"     /     "+t("level")+"  "+ui.short(profile.level,15),40,248,773,48,22,ui.gold,0,ui.bold)
	ui.fill(q,40,306,780,1,ui.line)
	var qual=ui.button(q,t("quality_low" if light_mode else "quality_full"),40,329,375,62,toggle_quality,"active",20)
	qual.disabled=monitor.running
	ui.button(q,t("perf_end" if monitor.running else "perf_go"),432,329,388,62,toggle_meter,"glass",20)
	if monitor.values.is_empty() and not monitor.running:
		ui.label(q,t("perf_tip"),42,408,773,79,19,ui.dim,0,ui.regular,true)
	else:
		var caption=t("perf_live" if monitor.running else "perf_last")
		if monitor.values.size()==monitor.LENGTH: caption=t("perf_done_ok" if monitor.record()["pass"] else "perf_done_low")
		ui.label(q,caption+"    /    "+t("quality_low" if monitor.quality else "quality_full"),42,405,770,32,18,ui.dim,0,ui.bold)
		ui.label(q,t("perf_stats",monitor.stats()),42,446,772,35,21,ui.jade,0,ui.bold)
	ui.button(q,t("leave"),40,514,375,74,end_session,"red",21)
	ui.button(q,t("resume"),432,514,388,74,press_page.bind("game"),"gold",22)

func travel_screen():
	var q=window_panel(1178,636)
	ui.label(q,t("choose"),31,9,904,73,49,ui.parchment,0,ui.title)
	for realm in 3:
		var col=ui.panel(q,25+realm*380,92,366,517,Color("172c33"),Color("495e60"),13)
		ui.portrait(col,realm,2,2,362,129)
		ui.gradient(col,2,28,362,104,ui.clear,Color("071418fa"),true)
		ui.label(col,item("realm",realm),16,75,334,55,36,ui.parchment,0,ui.title)
		for i in 4:
			var z=realm+i*3
			var here=profile.zone==z
			var y=141+93*i
			var b=ui.button(col,"",9,y,348,84,travel.bind(z),"active" if here else "glass")
			ui.label(b,item("city",z),15,5,276,39,23,ui.jade if here else ui.gold,0,ui.bold)
			ui.label(b,item("guild",z),15,43,296,31,18,ui.dim)
			ui.label(b,"◆" if here else "›",302,12,33,58,22 if here else 35,ui.jade if here else ui.gold,1,ui.bold)
func travel(z):
	net.action("travel",z)
	sound.play_cue("magic")
	display("game")

func choose_game(kind):
	pending_mode=kind
	book_city=-1
	press_page("choose")

func choose_school(i):
	selected=i
	press_page("choose")

func mage_image(parent,i,x,y,w,h):
	var tex=AtlasTexture.new()
	tex.atlas=portraits
	var width=portraits.get_width()/4.0
	var height=portraits.get_height()/3.0
	var fh=minf(height-12,(width-12)*h/w)
	tex.region=Rect2(width*(i%4)+6,height*(i/4)+6+(height-12-fh)*.27,width-12,fh)
	return ui.pic(parent,tex,x,y,w,h)

func choose_screen():
	ui.pic(menu,ui.dawn,0,0,W,H)
	ui.fill(menu,0,0,W,H,Color("070e22e5"))
	var col=ui.control(menu,(W-1160)/2,(H-698)/2,1160,698)
	ui.label(col,t("selection"),0,0,946,68,49,ui.parchment,0,ui.title)
	ui.label(col,t("selection_hint"),1,66,1148,38,20,ui.dim)
	ui.button(col,"‹   "+t("back"),990,12,164,51,choose_back,"glass",20)
	for i in 8:
		var tint=Color(Sim.SPELL_COLORS[i])
		var x=(i%4)*290
		var y=(i/4)*237+113
		var current=i==selected
		var b=ui.button(col,"",x,y,276,222,choose_school.bind(i),"gold" if current else "dark")
		mage_image(b,i,4,4,268,182)
		ui.gradient(b,4,93,268,94,Color("07182100"),Color("071821ff"),true)
		ui.fill(b,4,183,268,35,Color("071821"))
		ui.label(b,item("school",i),17,144,243,44,24,tint,0,ui.bold)
		var pair=item("spell",i*2)+"  ·  "+item("spell",i*2+1)
		var pts=16
		while pts>12 and ui.regular.get_string_size(pair,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x>256:
			pts-=1
		ui.label(b,pair,12,182,256,31,pts,ui.text)
		if current:
			var pick=ui.panel(b,220,13,43,43,ui.gold,ui.parchment,21)
			ui.label(pick,"✓",0,0,43,43,26,ui.ink,1,ui.bold)
	var active=Color(Sim.SPELL_COLORS[selected])
	ui.label(col,item("class",selected),3,594,767,42,29,active,0,ui.bold)
	ui.label(col,item("desc",2*selected)+"   /   "+item("desc",2*selected+1),3,633,776,56,19,ui.text,0,ui.regular,true)
	ui.button(col,t("school_enter")+"   ›",810,606,334,70,begin.bind(pending_mode),"gold",23)

func choose_back():
	display("start" if pending_mode=="offline" else ("internet" if internet_mode else "online"))

func magic_screen():
	var p=profile
	var i=p.school
	if book_city<0: book_city=p.zone
	var q=window_panel(1176,647)
	var color=Color(Sim.SPELL_COLORS[i])
	ui.label(q,t("grimoire"),31,7,996,69,46,ui.parchment,0,ui.title)
	ui.fill(q,29,78,1116,1,Color("8b745802").lerp(ui.line,.65))
	mage_image(q,i,31,100,133,133)
	ui.label(q,item("class",i),179,96,350,48,24,color,0,ui.bold)
	ui.label(q,t("practice")+"  "+str(Sim.mastery(p)),179,149,318,31,19,ui.text,0,ui.bold)
	var val=int(p.practice[i])%100
	var bar=ui.line_bar(q,180,200,164,10,color)
	bar.size.x=164.0*val/100
	ui.label(q,str(val)+" / 100",357,183,133,42,18,ui.dim,0,ui.bold)
	for j in 2:
		var n=i*2+j
		var b=ui.button(q,"",31,255+j*100,450,92,equip.bind(n),"active" if p.spell==n else "dark")
		ui.label(b,("✓   " if p.spell==n else "")+item("spell",n),18,6,400,39,22,color,0,ui.bold)
		ui.label(b,item("desc",n),18,42,407,42,18,ui.dim,0,ui.regular,true)
	ui.label(q,t("practice_help"),32,469,449,127,19,ui.dim,0,ui.regular,true)
	ui.fill(q,506,103,1,512,Color("3d575a"))
	var learned=Sim.Book.COUNT-p.seen.count(0)
	ui.label(q,t("echoes"),534,90,479,55,26,ui.gold,0,ui.bold)
	ui.label(q,str(learned)+" / "+str(Sim.Book.COUNT),989,90,152,55,22,ui.jade,2,ui.bold)
	ui.button(q,"‹",530,155,64,51,browse.bind(-1),"glass",29)
	ui.label(q,item("city",book_city),602,150,467,57,24,ui.parchment,1,ui.bold)
	ui.button(q,"›",1084,155,64,51,browse.bind(1),"glass",29)
	for j in (5 if book_city<6 else 4):
		var k=book_city+j*12
		var known=p.seen[k]>0
		var primary=p.echo==k
		var e=Sim.Book.element(k)
		var b=ui.button(q,"",530,216+j*69,617,64,use_ability.bind(k),"active" if primary else "glass")
		b.disabled=not known
		ui.label(b,lang.power(k),16,1,418,33,19,Color(Sim.SPELL_COLORS[e]),0,ui.bold)
		ui.label(b,item("monster",k)+"  ·  "+(item("sp_detail",k-48) if k>=48 else item("fx",e)),16,30,586,32,16,ui.dim)
		var mark=t("equipped") if primary else (t("bind") if known else t("locked"))
		ui.label(b,mark,443,6,159,35,16,ui.jade if known else ui.dim,2,ui.bold)
	ui.label(q,t("link_tip"),532,565,612,68,16,ui.dim,0,ui.regular,true)

func browse(step):
	book_city=posmod(book_city+step,Sim.CITIES)
	press_page("magic")
func use_ability(k):
	net.action("bind",k)
	sound.play_cue("magic")
	display("game")
func cast_beast():
	if profile.place: return
	if profile.echo<0: press_page("magic");return
	if profile.echo_cd<=.04:
		sound.play_cue("magic")
		net.action("echo")

func ranks_view(q):
	var now=Sim.rank(profile.level)
	ui.label(q,t("ranks"),390,157,501,52,31,ui.parchment,0,ui.bold)
	ui.label(q,t("level")+" "+ui.short(profile.level),863,158,222,49,21,ui.jade,2,ui.bold)
	for i in 9:
		var first=Sim.THRESHOLDS[i]
		var limits=str(first)+"–"+str(Sim.THRESHOLDS[i+1]-1) if i<8 else "100+"
		var active=now==Sim.TITLES[i]
		var b=ui.panel(q,390+(i%3)*234,222+(i/3)*67,223,56,Color("1c514c") if active else Color("162e33"),ui.jade if active else Color("3b585a"))
		ui.label(b,Sim.TITLES[i],17,2,85,51,25,ui.jade if active else ui.gold,0,ui.bold)
		ui.label(b,limits,86,2,115,51,20,ui.text,2,ui.bold)
	ui.label(q,t("rank_tip"),391,422,674,83,20,ui.dim,0,ui.regular,true)
	ui.label(q,t("rescues")+"   "+str(profile.rescues)+"      ·      "+t("links")+"   "+str(profile.links),391,522,688,43,19,ui.gold,0,ui.bold)

func rescue_view(q):
	var info=net.snapshot.war
	var payout=profile.pending>=3
	var retry=info.retryable and profile.zone==info.zone
	var town=profile.pending if payout else info.zone
	var at_hall=near_keeper()
	ui.label(q,t("rescue"),390,157,688,48,29,ui.parchment,0,ui.bold)
	ui.label(q,item("city",town),390,210,335,46,24,ui.gold,0,ui.bold)
	var status=ui.label(q,"",686,208,402,46,19,ui.jade,2,ui.bold)
	var line=ui.line_bar(q,392,268,691,11,Color("55cdb4"))
	var condition=ui.label(q,"",390,283,690,35,18,ui.dim,0,ui.bold)
	rescue_refs=[status,line,condition]
	update_rescue()
	var story="first_defend" if info.phase=="waiting" else "defend_detail"
	if retry and info.phase=="lost": story="retry_hint"
	ui.label(q,t("town_saved") if payout else t(story),390,319,692,99,20,ui.text,0,ui.regular,true)
	ui.label(q,"180 "+t("gold")+"   ·   200 XP   ·   +100 "+t("practice"),390,420,694,57,21,ui.gold,0,ui.bold)
	if payout:
		ui.button(q,t("claim") if at_hall else t("guild_go"),390,495,389,72,collect if at_hall else guild_for_defense,"gold",21)
		ui.button(q,t("new_hunt"),791,495,295,72,go_hunt,"active",21)
	elif retry:
		ui.button(q,t("try_again"),390,495,696,72,retry_defense,"gold",21)
	elif info.phase in ["won","lost"]:
		ui.button(q,t("back"),390,495,696,72,press_page.bind("game"),"dark",21)
	elif info.joined and town==profile.zone:
		ui.button(q,t("fight"),390,495,696,72,press_page.bind("game"),"gold",21)
	elif not at_hall:
		ui.button(q,t("guild_go"),390,495,696,72,guild_for_defense,"gold",21)
	else:
		ui.button(q,t("defend_go"),390,495,696,72,defend,"gold",21)

func update_rescue():
	if state!="rescue" or rescue_refs.size()!=3 or not is_instance_valid(rescue_refs[0]): return
	var d=net.snapshot.war
	var payout=profile.pending>=3
	var status=t("ready_prize") if payout else lang.status(d)
	rescue_refs[0].text=status
	rescue_refs[1].visible=not payout
	rescue_refs[1].size.x=691.0*d.hp/Sim.Battle.WALL
	rescue_refs[2].text=t("crystal")+"   %d / %d     ·     "%[d.hp,Sim.Battle.WALL]+t("party")+"   "+str(d.count)
	if d.phase in ["won","lost"]: rescue_refs[2].text=t("retry",[d.time])
	if payout: rescue_refs[2].text=t("reward")
func guild_for_defense():
	net.action("home")
	display("rescue")
func collect():
	display("game")
	net.action("collect")
func retry_defense():
	if not net.snapshot.war.retryable or profile.zone!=net.snapshot.war.zone: return
	world.heading=0.
	world.tilt=.18
	press_page("game")
	net.action("retry")
func payout_or_hunt():
	if profile.pending>=3:
		press_page("rescue")
	elif net.snapshot.war.retryable:
		retry_defense()
func defend():
	walkthrough=false
	display("game")
	world.heading=0
	world.tilt=.18
	net.action("defend")

func equip(n):
	net.action("equip",n)
	sound.play_cue("magic")
	display("game")

func guild_screen():
	var q=window_panel(1124,616)
	var z=profile.zone
	var r=z%3
	var guide=state=="guide"
	var in_bag=state=="bag"
	if not guide and not in_bag:
		ui.portrait(q,r,12,12,344,592)
		ui.gradient(q,12,340,344,264,ui.clear,Color("0a1125fb"),true)
	else:
		ui.pic(q,ui.crest,60,115,238,238)
	var heading=t("bag") if in_bag else item("guide" if guide else "keeper",r)
	ui.label(q,heading,32,449,310,67,51,ui.parchment,0,ui.title)
	ui.label(q,item("city",z) if in_bag else t("guard" if guide else "keep"),35,519,304,63,20,ui.gold,0,ui.bold,true)
	ui.label(q,item("city",z)+"     /     "+item("guild",z),389,17,638,59,27,ui.gold,0,ui.bold)
	if not guide and not in_bag:
		ui.button(q,t("story")+"    ›",34,31,177,50,open_story,"gold",18)
		var tabs=["talk","quest","trade","rescue","ranks"]
		for i in tabs.size():
			var key=tabs[i]
			var label=t("save_short") if key=="rescue" else (t("rank") if key=="ranks" else t(key))
			var tab=ui.button(q,label,390+141*i,90,133,54,press_page.bind(key),"gold" if state==key else "dark",18)
			if not near_keeper() and key in ["quest","trade","talk"]: tab.disabled=true
	else:
		ui.label(q,t("inventory") if in_bag else t("talk"),390,83,677,60,38,ui.parchment,0,ui.title)
	match state:
		"guide","talk": talk_view(q)
		"quest": quest_view(q,z)
		"ranks": ranks_view(q)
		"rescue": rescue_view(q)
		"bag","trade": trade_view(q,in_bag)

func talk_view(q):
	var dialog=ui.panel(q,390,163,696,177,Color("172f35"),Color("354f53"),12)
	answer=ui.label(dialog,lang.answer(talktopic,profile,state=="guide"),19,6,655,158,22,ui.text,0,ui.regular,true)
	var texts=["q_task","q_rank","q_shop","q_city"]
	var actions=["quest","rank","trade","city"]
	for i in 4:
		ui.button(q,t(texts[i]),390+353*(i%2),356+62*(i/2),343,53,reply.bind(actions[i]),"dark",18)
	prompt=ui.field(q,"",t("prompt"),390,498,418,67,120)
	prompt.text_submitted.connect(ask)
	ui.button(q,t("send"),820,498,142,67,ask_from_field,"gold",18)
	ui.button(q,t("speak"),973,498,112,67,narrate,"glass",18)
func reply(topic):
	talktopic=topic
	answer.text=lang.answer(topic,profile,state=="guide")
	sound.play_cue("press")
func ask_from_field():
	ask(prompt.text)
func ask(s):
	if s.strip_edges().is_empty(): return
	reply(lang.identify(s))
	prompt.clear()
	prompt.release_focus()
func narrate():
	if OS.get_name()!="Linux" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices=DisplayServer.tts_get_voices_for_language(Language.CODES[lang.lang])
		if not voices.is_empty():
			speaking=true
			DisplayServer.tts_speak(answer.text,voices[0],73,1,1,1,true)
			return
	toast(t("no_voice"))
func quest_view(q,z):
	var current=profile.quest[z]
	var goal=Sim.quest_size(profile,z)
	var ready=current>=goal
	var new=current<0
	var progress=item("monster",z)+"     "+str(maxi(current,0))+" / "+str(goal)
	ui.label(q,item("contract",goal-1),391,166,688,82,22,ui.text,0,ui.regular,true)
	ui.label(q,progress,391,258,689,57,31,ui.parchment,0,ui.bold)
	var bar=ui.line_bar(q,392,328,683,10,ui.jade)
	bar.size.x=683*maxf(0,current)/goal
	ui.label(q,t("reward"),391,365,328,38,21,ui.dim)
	ui.label(q,str(Sim.prize(profile,z))+" "+t("gold")+"    +"+str(Sim.reward(profile,z))+" XP",391,409,677,42,27,ui.gold,0,ui.bold)
	if ready:
		ui.button(q,t("claim"),390,498,695,67,task_action.bind("claim"),"gold",23)
	elif new:
		ui.button(q,t("accept"),390,498,695,67,task_action.bind("accept"),"gold",23)
	else:
		ui.button(q,t("hunt"),390,498,695,67,go_hunt,"gold",23)

func task_action(cmd):
	net.action(cmd)
	if cmd=="claim": display("trade")
	else: display("game")

func trade_view(q,bag_only):
	var cash=Sim.sale(profile)
	var row=0
	if cash[0]==0:
		ui.label(q,t("empty"),390,177,684,128,24,ui.text,0,ui.regular,true)
	else:
		var sc=ScrollContainer.new()
		q.add_child(sc)
		ui.rect(sc,390,165,696,215)
		sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		var inner=ui.control(sc,0,0,661,30)
		for z in Sim.Book.COUNT:
			if profile.bag[z]==0: continue
			var card=ui.panel(inner,0,row*65,663,60,Color("162e33"),Color("355154"),9)
			ui.label(card,item("loot",z),16,3,336,53,20,ui.parchment,0,ui.bold)
			ui.label(card,t("price",[profile.bag[z],Sim.Book.price(Sim.PRICES[z%12],z)]),358,3,287,53,19,ui.dim,2)
			row+=1
		inner.custom_minimum_size=Vector2(664,65*row)
	ui.label(q,t("sell_hint"),390,385,690,46,18,ui.dim,0,ui.regular,true)
	ui.label(q,"+ "+str(cash[0])+" "+t("gold")+"      + "+str(cash[1])+" XP",390,432,680,41,24,ui.gold,0,ui.bold)
	if bag_only:
		if profile.relic:
			ui.label(q,item("relic",profile.relic)+("   +8" if profile.relic==2 else ""),24,393,320,52,22,ui.jade,1,ui.bold)
		ui.button(q,t("home"),390,498,695,67,return_guild,"gold",21)
	elif cash[0]>0:
		ui.button(q,t("sell"),390,498,695,67,sell,"gold",21)
	else: ui.button(q,t("quest"),390,498,695,67,press_page.bind("quest"),"dark",22)
func sell():
	net.action("sell")
func open_guild(initial="talk"):
	if not near_keeper():
		return_guild()
		return
	talktopic="hello"
	press_page(initial)
func near_keeper():
	if profile.place: return profile.place==V.HALL and V.near_master(profile)
	return profile.pos.distance_to(Sim.KEEPER)<=Sim.TALK_RANGE
func near_guide(): return profile.place==0 and profile.pos.distance_to(Sim.RANGER)<3.5
func interact():
	if profile.place!=0:
		place_action()
	elif V.near_door(profile):
		enter_interior()
	elif near_merchant():
		open_story(2)
	elif near_guide():
		talktopic="hello"
		press_page("guide")
	else: open_guild()
func return_guild():
	net.action("home")
	world.heading=0.0
	world.tilt=.19
	display("game")
func go_hunt():
	if profile.place!=0: net.action("home")
	world.heading=0.0
	world.tilt=.27
	net.action("hunt")
	display("game")
func attack():
	if profile.is_empty() or profile.place or profile.cd>.02: return
	sound.play_cue("hit")
	net.action("attack")
func cast_spell():
	if profile.is_empty() or profile.place or profile.magic>.04: return
	sound.play_cue("magic")
	net.action("spell")

func game_button(s,x,y,w,h,callback,kind="glass",fs=19):
	var b=ui.button(hud,s,x,y,w,h,callback,kind,fs)
	touch_buttons.append([b,callback])
	return b

func build_hud():
	ui.clear_all(hud)
	hud_refs={}
	touch_buttons.clear()
	ui.gradient(hud,0,0,W,157,Color("070d20bd"),ui.clear,true)
	ui.gradient(hud,0,H-151,W,151,ui.clear,Color("070c1b8c"),true)
	var info=ui.panel(hud,18,16,319,89,ui.shade,Color("ac956d"),8)
	mage_image(info,profile.school,5,5,79,79)
	hud_refs.name=ui.label(info,"",95,4,130,32,19,ui.parchment,0,ui.bold)
	hud_refs.level=ui.label(info,"",212,4,93,32,16,ui.gold,2,ui.bold)
	hud_refs.hp=ui.line_bar(info,96,42,128,9,Color("fd766c"))
	hud_refs.xp=ui.line_bar(info,96,67,128,7,Color("6af1dd"))
	hud_refs.hp_txt=ui.label(info,"",221,32,90,26,14,ui.text,2,ui.bold)
	hud_refs.xp_txt=ui.label(info,"",221,56,90,26,14,ui.text,2,ui.bold)
	var banner=ui.panel(hud,W/2-156,15,312,66,Color("0a152acc"),Color("cca57399"),7)
	hud_refs.banner=banner
	hud_refs.city=ui.label(banner,"",7,-2,298,44,33,ui.parchment,1,ui.title)
	hud_refs.realm=ui.label(banner,"",7,37,298,24,14,ui.gold,1,ui.bold)
	var leader=ui.panel(hud,W/2-192,14,384,72,Color("19132deb"),Color("bd8ffb"),7)
	hud_refs.leader=leader
	ui.portrait(leader,3,4,4,64,64)
	ui.label(leader,t("warden"),78,5,220,31,19,ui.parchment,0,ui.bold)
	hud_refs.enemy_hp=ui.label(leader,"",275,6,99,30,15,ui.text,2,ui.bold)
	hud_refs.enemy_bar=ui.line_bar(leader,80,42,290,11,Color("e56893"))
	game_button(t("travel"),W-416,17,133,51,press_page.bind("travel"),"glass",17)
	game_button(t("magic"),W-274,17,107,51,press_page.bind("magic"),"glass",17)
	game_button(t("bag"),W-158,17,77,51,press_page.bind("bag"),"glass",17)
	game_button("Ⅱ",W-74,15,57,56,press_page.bind("pause"),"glass",23)
	hud_refs.money=game_button("",W-253,76,234,42,press_page.bind("ranks"),"glass",16)
	hud_refs.gold=ui.label(hud_refs.money,"",8,0,218,42,18,ui.gold,1,ui.bold)
	var job=game_button("",18,116,304,71,open_guild.bind("quest"),"glass",21)
	hud_refs.mission=job
	hud_refs.job=ui.label(job,"",13,5,281,27,15,ui.gold,0,ui.bold)
	hud_refs.info=ui.label(job,"",13,30,281,33,18,ui.text,0,ui.bold)
	var save=game_button("",18,196,304,75,press_page.bind("rescue"),"glass",18)
	hud_refs.defense=save
	hud_refs.save=ui.label(save,"",13,4,283,29,16,ui.gold,0,ui.bold)
	hud_refs.battle=ui.label(save,"",13,30,283,29,17,ui.jade,0,ui.bold)
	hud_refs.wall=ui.line_bar(save,14,61,276,6,ui.jade)
	hud_refs.tutorial=game_button("",18,118,312,98,lesson_action,"active",18)
	hud_refs.step=ui.label(hud_refs.tutorial,"",13,6,282,23,15,ui.jade,0,ui.bold)
	hud_refs.tip=ui.label(hud_refs.tutorial,"",13,30,286,35,20,ui.parchment,0,ui.bold)
	hud_refs.guide_text=ui.label(hud_refs.tutorial,t("beginner")+"   ›",13,63,283,27,15,ui.gold,0,ui.bold)
	hud_refs.mentor=ui.panel(hud,18,225,312,159,Color("0c182bea"),ui.line,9)
	ui.portrait(hud_refs.mentor,0,10,10,50,50)
	ui.label(hud_refs.mentor,item("keeper",0),72,10,222,46,23,ui.gold,0,ui.bold)
	hud_refs.speech=ui.label(hud_refs.mentor,"",13,58,288,96,17,ui.text,0,ui.regular,true)
	hud_refs.skip=game_button(t("skip")+"   ×",18,393,190,52,skip_intro,"glass",17)
	hud_refs.decision=game_button("",18,282,304,63,payout_or_hunt,"gold",19)
	hud_refs.story=game_button("",W-291,245,272,56,open_story,"gold",19)
	hud_refs.fps=ui.label(hud,"",W-284,304,262,30,17,ui.jade,2,ui.bold)
	hud_refs.valley=game_button(t("valley")+"    ›",W-291,179,272,58,press_page.bind("valley"),"active",19)
	hud_refs.journal=ui.panel(hud,18,119,302,148,ui.shade,ui.line,10)
	hud_refs.objective=ui.label(hud_refs.journal,"",14,9,276,32,19,ui.gold,0,ui.bold)
	hud_refs.detail=ui.label(hud_refs.journal,"",14,44,276,94,17,ui.text,0,ui.regular,true)
	hud_refs.path_hint=ui.panel(hud,W/2-224,H-155,448,44,ui.shade,Color("67dbd8a5"),7)
	hud_refs.destination=ui.label(hud_refs.path_hint,"",6,1,436,42,17,ui.jade,1,ui.bold)
	hud_refs.target=ui.panel(hud,0,0,208,43,Color("100d20db"),Color("d6ac74"),5)
	hud_refs.mob=ui.label(hud_refs.target,"",6,1,196,26,16,ui.parchment,1,ui.bold)
	hud_refs.life=ui.line_bar(hud_refs.target,12,31,184,5,Color("ff8673"))
	hud_refs.friends=[]
	for i in 7:
		var k=ui.panel(hud,0,0,165,35,ui.shade,ui.jade,6)
		var txt=ui.label(k,"",4,0,157,34,16,ui.jade,1,ui.bold)
		k.visible=false
		hud_refs.friends.append([k,txt])
	var joystick=ui.panel(hud,52,H-212,166,166,Color("0a1b245c"),Color("f6e3bda6"),83)
	hud_refs.knob=ui.panel(joystick,48,48,70,70,Color("11213ad2"),Color("f8e4c5bc"),35)
	hud_refs.center=Vector2(135,H-129)
	if net.mode=="offline":
		hud_refs.link=ui.label(hud,"",18,H-43,254,33,16,ui.text,1,ui.bold)
	else:
		hud_refs.link=game_button("",20,H-47,245,44,press_page.bind("team"),"active",17)
	hud_refs.talk=game_button("",W/2-225,H-94,236,65,interact,"gold",19)
	hud_refs.seek=game_button(t("hunt"),W/2+23,H-94,175,65,secondary_action,"glass",18)
	hud_refs.hit=game_button(t("attack"),W-161,H-120,142,91,attack,"bronze",22)
	hud_refs.dash=game_button(t("roll"),W-304,H-104,133,75,dash,"glass",17)
	hud_refs.spell=game_button("",W-294,H-197,275,65,cast_spell,"active",18)
	hud_refs.echo=game_button("",W-294,H-273,275,64,cast_beast,"glass",18)
	hud_refs.badge=ui.panel(hud,W-291,126,272,42,ui.shade,Color("907553bb"),7)
	hud_refs.school=ui.label(hud_refs.badge,"",7,0,258,42,16,ui.parchment,1,ui.bold)
	hud_refs.help=ui.label(hud,"",W-302,H-27,281,25,14,ui.text,1,ui.bold)
	hud_refs.chain=ui.panel(hud,W-294,H-319,275,39,ui.shade,ui.jade,7)
	hud_refs.combo=ui.label(hud_refs.chain,"",7,0,261,37,16,ui.jade,1,ui.bold)
	hud_refs.alert=ui.panel(hud,W/2-212,H-167,424,58,Color("510f2ef1"),Color("ff8876"),7)
	hud_refs.alarm=ui.label(hud_refs.alert,"",10,3,404,51,19,ui.parchment,1,ui.bold)
	if not profile.is_empty(): update_hud()

func dash():
	if profile.is_empty() or profile.place or profile.dash>.04: return
	net.action("dash")
	sound.play_cue("dash")

func skip_intro():
	walkthrough=false
	net.write_data("guide_choice",{"skip":true})
	net.skip_first_defense()
	update_hud()

func lesson_action():
	if not walkthrough: return
	sound.play_cue("press")
	var w=net.snapshot.war
	if profile.awakened:
		if w.phase in ["won","lost"]: skip_intro()
		elif not near_keeper(): guild_for_defense()
		else: press_page("rescue")
		return
	if profile.zone==0 and profile.echo<0 and profile.quest[0]<0 and near_keeper():
		net.action("accept")
	if world.nearest_distance>18.9 or (profile.echo<0 and world.nearest_distance>13.93):
		go_hunt()
	elif profile.echo>=0:
		cast_beast()
	elif profile.school==4 or profile.magic>0:
		attack()
	else: cast_spell()

func refresh_guidance(p,d,ref):
	var teaching=walkthrough and p.mark<0 and p.chapters[0]==0 and p.place==0 and p.zone==0 and p.rescues==0 and p.pending<0 and not d.joined
	ref.mission.visible=not teaching
	ref.defense.visible=not teaching
	ref.skip.visible=teaching
	ref.tutorial.visible=teaching
	ref.mentor.visible=teaching
	ref.decision.visible=not teaching and (p.pending>=3 or (d.retryable and p.zone==d.zone))
	if ref.decision.visible:
		ref.decision.text=t("claim") if p.pending>=3 else t("try_again")+("   ·   %d s"%d.time if d.phase=="lost" else "")
	if teaching:
		var step=0 if p.echo<0 else (1 if not p.awakened else 2)
		var cue=["mentor_wolf","mentor_pair","mentor_go"][step]
		if step==2 and p.links>0: cue="mentor_combo"
		ref.speech.text=t(cue)
		ref.step.text=str(step+1)+" / 3     "+t(["first_name","first_learn","first_rescue"][step])
		var action="first_hit" if p.school==4 or p.magic>0. else "first_spell"
		if step==1: action="echo_try"
		if world.nearest_distance>18.9 or (p.echo<0 and world.nearest_distance>13.93): action="first_hunt"
		if step==2: action="first_join" if d.phase not in ["won","lost"] else "skip"
		ref.tip.text=t(action)
		ref.guide_text.text=t("beginner")+"   ›" if step<2 else item("city",d.zone)+"    ·    "+lang.status(d)
	var boss=p.place==0 and d.boss>=0 and d.zone==p.zone
	ref.leader.visible=boss
	ref.banner.visible=not boss
	if boss:
		ref.enemy_hp.text="%d / %d"%[d.life,d.maxlife]
		ref.enemy_bar.size.x=290.*d.life/maxf(1.,d.maxlife)
	var threatened=boss and d.fuse>.01 and p.pos.distance_to(d.marker)<=Sim.Battle.RADIUS
	ref.alert.visible=threatened
	if threatened: ref.alarm.text=t("step_aside")+"    %.1f s"%d.fuse
	ref.chain.visible=p.echo>=0 and p.link_time>0
	if ref.chain.visible:
		ref.combo.text=t("combo_ready")+"   %.1f s"%p.link_time
	ref.dash.disabled=p.dash>.05
	ref.dash.text=t("roll")+(" %.1f"%p.dash if p.dash>.05 else "")
	ref.seek.visible=not (d.zone==p.zone and d.joined)
	ref.seek.text=t("new_hunt" if p.pending>=3 else "hunt")
	ref.talk.position.x=W/2-225 if ref.seek.visible else W/2-118
	refresh_journey(p,d,ref)

func update_hud():
	if hud_refs.is_empty() or profile.is_empty(): return
	var p=profile
	var z=p.zone
	var ref=hud_refs
	ref.name.text=p.nick
	ref.level.text=t("level")+" "+ui.short(p.level,5)
	ref.hp.size.x=128.0*p.hp/Sim.maxhp(p.level)
	ref.xp.size.x=128.0*p.xp/Sim.need(p.level)
	ref.hp_txt.text="%d / %d"%[p.hp,Sim.maxhp(p.level)]
	ref.xp_txt.text="%d / %d"%[p.xp,Sim.need(p.level)]
	ref.realm.text=item("realm",z%3).to_upper()
	ref.city.text=item("city",z)
	var gate=Sim.gate_near(p.pos,12)
	if gate>=0 and p.place==0:
		ref.realm.text=ref.city.text
		ref.city.text="→  "+item("city",Sim.neighbor(z,gate))
	ref.gold.text="◆  "+ui.short(p.gold)+" "+t("gold")+"    ·    "+Sim.rank(p.level)
	ref.job.text=item("guild",z)
	ref.info.text=t("new") if p.quest[z]<0 else (t("complete") if p.quest[z]==Sim.quest_size(p,z) else t("objective",[item("monster",z),p.quest[z],Sim.quest_size(p,z)]))
	ref.info.add_theme_color_override("font_color",ui.jade if p.quest[z]==Sim.quest_size(p,z) else ui.text)
	ref.link.text=t("offline") if net.mode=="offline" else t("party_title")+"   ·   "+str(net.snapshot.count)+" / 8    ›"
	ref.talk.text=t("talk")+"  ·  "+item("guide",z%3) if near_guide() else (t("guild")+"  ·  "+item("keeper",z%3) if near_keeper() else t("home"))
	ref.spell.text=item("spell",p.spell)+("   %.1f"%p.magic if p.magic>.05 else "")
	ref.spell.disabled=p.magic>.05
	ref.spell.add_theme_color_override("font_color",Color(Sim.SPELL_COLORS[p.spell/2]))
	ref.hit.disabled=p.cd>.01
	ref.echo.text=lang.power(p.echo)+("   %.1f"%p.echo_cd if p.echo_cd>.05 else "")
	ref.echo.disabled=p.echo_cd>.05
	var hue=Color(Sim.SPELL_COLORS[p.school])
	ref.echo.add_theme_color_override("font_color",Color(Sim.SPELL_COLORS[Sim.Book.element(p.echo)]) if p.echo>=0 else ui.dim)
	ref.school.text=item("school",p.school)+"    ·    "+t("practice")+" "+str(Sim.mastery(p))
	ref.school.add_theme_color_override("font_color",hue)
	var d=net.snapshot.war
	var ready=p.pending>=3
	ref.save.text=t("save_short")+"   ·   "+item("city",p.pending if ready else d.zone)
	ref.battle.text=t("ready_prize") if ready else lang.status(d)
	ref.wall.size.x=276.0*d.hp/Sim.Battle.WALL
	ref.wall.visible=not ready and d.phase in ["assault","rest"]
	ref.help.text="" if OS.has_feature("mobile") else "F    /    Q    /    SHIFT    /    SPACE"
	refresh_guidance(p,d,ref)
func tags():
	if not world or profile.is_empty() or hud_refs.is_empty(): return
	var target=hud_refs.target
	var aid=world.near_id
	var cam=world.camera
	target.visible=false
	if world.actors.has(aid) and world.nearest_distance<=19 and world.actors[aid].style!="sentinel":
		var a=world.actors[aid]
		var point=a.position+Vector3.UP*a.height
		if not cam.is_position_behind(point):
			var xy=cam.unproject_position(point)
			if xy.y>140 and xy.x>110 and xy.x<W-110:
				target.visible=true
				target.position=xy-Vector2(104,48)
				hud_refs.mob.text=a.name_text
				hud_refs.life.size.x=184.0*a.hp/a.max_life
	var n=0
	for tag in hud_refs.friends: tag[0].visible=false
	for k in world.actors:
		var actor=world.actors[k]
		if actor.style!="ally" or n>=7: continue
		var pos=actor.position+Vector3.UP*2.25
		if actor.visible and not cam.is_position_behind(pos):
			var tag=hud_refs.friends[n]
			tag[0].visible=true
			tag[0].position=cam.unproject_position(pos)-Vector2(82,30)
			tag[1].text=actor.name_text
			n+=1

func _process(dt):
	if dedicated: return
	if state=="interrupted" and retry_left>0. and foreground:
		retry_left-=dt
		if retry_left<=0.:
			retry_now()
			return
		if retry_text: retry_text.text=t("retry_in",[retry_number+1,ceili(retry_left)])
	notification_time=maxf(0.,notification_time-dt)
	beat+=dt
	if popup_time>0:
		popup_time-=dt
		if popup_time<=0: ui.clear_all(pop)
	if not world or not is_instance_valid(world) or state!="game" or not foreground:
		net.input_dir=Vector2.ZERO
		return
	hud_refs.fps.visible=monitor.running
	if monitor.frame(Time.get_ticks_usec()):
		hud_refs.fps.text="%d FPS    ·    %d / 900 s"%[monitor.values.back(),monitor.values.size()]
		if not monitor.running:
			save_meter()
			toast(t("perf_done"))
		elif monitor.values.size()%15==0: save_meter()
	var move=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if stick.length()>.105: move=stick
	net.input_dir=world.input_world(move.limit_length())
	if hud_refs.tutorial.visible:
		hud_refs.tutorial.modulate=Color.WHITE.lerp(Color("92b9e2"),.40+.34*sin(beat*4.))
	if hud_refs.alert.visible:
		hud_refs.alert.modulate.a=.91+.09*cos(beat*10.)
	hud_refs.knob.position=Vector2(48,48)+stick*44
	tags()
	hit_timer-=dt
	if (Input.is_key_pressed(KEY_SPACE) or chopping) and hit_timer<=0:
		attack()
		hit_timer=.18

func _input(event):
	if dedicated: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			go_back()
			get_viewport().set_input_as_handled()
			return
		if state=="game":
			match event.keycode:
				KEY_E: interact()
				KEY_P:
					if net.mode!="offline": press_page("team")
				KEY_J:
					if hud_refs.story.visible: open_story()
				KEY_T:
					if hud_refs.valley.visible: press_page("valley")
				KEY_H: go_hunt()
				KEY_M: press_page("travel")
				KEY_B: press_page("magic")
				KEY_I: press_page("bag")
				KEY_Q: cast_spell()
				KEY_F: cast_beast()
				KEY_V: press_page("rescue")
				KEY_SHIFT: dash()
				KEY_SPACE: attack()
				KEY_G: return_guild()
				KEY_R: world.heading=0; world.tilt=.19
	if state!="game" or hud_refs.is_empty(): return
	if event is InputEventScreenTouch:
		if event.pressed:
			handle_press(event.index,event.position)
		else:
			handle_release(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		drag_move(event.index,event.position,event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			handle_press(-2,event.position)
		else:
			handle_release(-2)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:
		drag_move(-2,event.position,event.relative)

func handle_press(id,pos):
	for b in touch_buttons:
		if b[0].is_visible_in_tree() and b[0].get_global_rect().has_point(pos):
			if b[0]==hud_refs.hit:
				chopping=true
				touch_ids[id]="hit"
			if not b[0].disabled: b[1].call()
			return
	if pos.distance_to(hud_refs.center)<141 and stick_finger==-1:
		stick_finger=id
		stick=((pos-hud_refs.center)/67).limit_length()
	elif view_finger==-1:
		view_finger=id
func handle_release(id):
	if id==view_finger: view_finger=-1
	if id==stick_finger:
		stick_finger=-1
		stick=Vector2.ZERO
	if touch_ids.get(id,"")=="hit":
		chopping=false
		touch_ids.erase(id)
func drag_move(id,pos,delta):
	if id==stick_finger:
		stick=((pos-hud_refs.center)/67).limit_length()
	elif id==view_finger: world.orbit(delta)
func go_back():
	match state:
		"wait": cancel_wait()
		"interrupted": change_ip()
		"choose": choose_back()
		"start": close_game()
		"online","internet": display("start")
		"game": display("pause")
		_: display("game")
func close_game():
	if shutting_down: return
	shutting_down=true
	if monitor.running: stop_meter()
	net.checkpoint()
	net.announce_close()
	if net.closing: await net.finish_notice()
	sound.shutdown()
	# Give the audio mixer time to release its fading voices before engine shutdown.
	if DisplayServer.get_name()!="headless":
		await get_tree().create_timer(.14,true,false,true).timeout
	get_tree().quit()

func _notification(what):
	if dedicated: return
	if what==NOTIFICATION_WM_CLOSE_REQUEST: close_game()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: go_back()
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		no_input()
		foreground=false
		monitor.suspend()
		if net.active and net.mode=="offline" and state=="game":
			display("pause")
		elif net.active:
			net.checkpoint()
			if monitor.running: save_meter()
		if net.mode=="offline": net.freeze=true
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		foreground=true
		if net.active: net.freeze=state=="pause" or (state=="story" and net.mode=="offline")

# Valley route selection and place-specific touch controls
const CARDS=[preload("res://assets/trail.webp"),preload("res://assets/cavern.webp"),preload("res://assets/hall.webp"),preload("res://assets/forge.webp")]
func valley_screen():
	var q=window_panel(1130,616)
	var z=profile.zone
	var hall=z==0
	ui.label(q,t("valley").to_upper(),32,13,605,32,17,ui.gold,0,ui.bold)
	ui.label(q,t("road_head",[item("city",z),item("city",3-z)]),30,41,840,60,41,ui.parchment,0,ui.title)
	ui.label(q,item("relic",profile.relic)+("   +8" if profile.relic==2 else ""),664,45,355,38,18,ui.jade,2,ui.bold)
	for i in 3:
		var card=ui.panel(q,27+362*i,116,351,423,Color("14243a"),ui.line if i!=1 else ui.jade,9)
		var image_id=i+int(i==2 and not hall)
		var desc=["bridge_desc","cave_desc" if profile.relic==0 else "cave_after","hall_desc" if hall else "smith_desc"][i]
		var title=["bridge_short","cavern","hall" if hall else "smithy"][i]
		var command=["bridge_run","cave_run","enter_room"][i]
		ui.pic(card,CARDS[image_id],2,2,347,236)
		ui.gradient(card,2,149,347,90,ui.clear,Color("08152afa"),true)
		ui.label(card,t(title),15,179,318,59,34,ui.parchment,0,ui.title)
		ui.label(card,t(desc),18,247,315,87,18,ui.text,0,ui.regular,true)
		var callback=enter_interior if i==2 else start_path.bind(i+1)
		ui.button(card,t(command),14,344,323,64,callback,"gold" if i==1 else "active",19)
	ui.label(q,t("road_tip"),25,550,1080,45,18,ui.dim,1,ui.regular,true)

func start_path(route):
	display("game")
	sound.play_cue("magic")
	net.action("road",route)

func enter_interior():
	display("game")
	sound.play_cue("press")
	net.action("building")

func forge_screen():
	var q=window_panel(1024,503)
	var step=profile.relic
	ui.pic(q,CARDS[3],16,16,384,471)
	ui.gradient(q,16,283,384,204,ui.clear,Color("081324ef"),true)
	ui.label(q,t("smith_name"),34,372,348,62,39,ui.parchment,0,ui.title)
	ui.label(q,item("city",3)+"    /    "+t("smithy"),36,433,356,39,18,ui.gold,0,ui.bold)
	ui.label(q,t("relic2"),432,55,490,62,43,ui.parchment,0,ui.title)
	ui.label(q,item("craft",step),432,128,552,130,23,ui.text,0,ui.regular,true)
	var pane=ui.panel(q,432,279,552,68,Color("122e40"),ui.line,7)
	ui.label(pane,item("relic",step),17,2,338,62,20,ui.jade,0,ui.bold)
	ui.label(pane,"+8",364,2,158,62,23,ui.gold,2,ui.bold)
	ui.button(q,t(["valley","forge_action","exit_room"][step]),432,374,552,76,finish_forge,"gold",21)

func finish_forge():
	var step=profile.relic
	display("game")
	if step==1: net.action("craft")
	else:
		net.action("outside")
		if step==0: display("valley")

func place_action():
	if profile.place in [V.HALL,V.SMITHY]:
		if not V.near_master(profile): toast(t("room_hint"))
		elif profile.place==V.HALL: open_guild()
		else: press_page("forge")
	elif V.near_box(profile) and profile.relic==0:
		net.action("treasure")
	else: net.action("auto")

func secondary_action():
	if profile.place!=0: net.action("outside")
	else: go_hunt()

func refresh_journey(p,d,ref):
	var city=p.place==V.CITY
	var trail=p.place in [V.WOODS,V.CAVE]
	ref.valley.visible=city and p.zone in [0,3] and not (d.zone==p.zone and d.joined)
	ref.story.visible=(city or p.place==V.HALL) and not (d.zone==p.zone and d.joined)
	ref.story.position.y=245 if ref.valley.visible else 179
	var progress=p.chapters[p.zone%3]
	ref.story.text=t("story")+"    ·    "+(t("settled") if progress==9 else str(progress/3+1)+" / 3")+"    ›"
	ref.journal.visible=not city
	ref.path_hint.visible=trail
	for b in [ref.spell,ref.echo,ref.dash,ref.hit,ref.help]: b.visible=city
	ref.seek.position.x=W/2+23
	ref.seek.size.x=175 if city else 219
	ref.talk.size.x=236 if city else 283
	if city:
		if V.near_door(p): ref.talk.text=t("hall" if p.zone==0 else "smithy")
		elif near_merchant(): ref.talk.text=t("merchant")
		if p.mark>=0 and world.actors.has(p.mark):
			ref.job.text=t("track_it")
			ref.info.text=world.actors[p.mark].name_text
		elif progress in [2,5,8]: ref.story.text=t("go_report")+"    ›"
		return
	ref.mission.visible=false
	ref.defense.visible=false
	ref.decision.visible=false
	ref.seek.visible=true
	ref.chain.visible=false
	ref.seek.text=t("exit_room")
	ref.seek.position.x=W/2+36
	ref.talk.position.x=W/2-259
	ref.city.text=t(["","woods","cavern","hall","smithy"][p.place])
	ref.realm.text=item("realm",0).to_upper() if trail else item("city",p.zone).to_upper()
	ref.objective.text=item("relic",p.relic)
	ref.detail.text=item("journey",p.relic)
	if trail:
		var unopened=p.relic==0 and p.place==V.CAVE
		var at_box=unopened and V.near_box(p)
		var action="walk_pause" if p.auto_walk else "walk_on"
		if unopened and not p.auto_walk: action="open_box" if at_box else "look_chest"
		ref.talk.text=t(action)
		var dest=item("city",3-p.zone)
		if p.auto_walk==V.TUNNEL and p.place==V.WOODS and p.pos.y*V.dir(p)<0: dest=t("cavern")
		elif unopened: dest=t("relic0")
		ref.destination.text=t("walk_next",[dest]) if p.auto_walk or not at_box else t("chest_hint")
		ref.seek.text=item("city",p.zone)
	else:
		if p.place==V.HALL: ref.detail.text=t("hall_desc")
		ref.talk.text=t("smith_name") if p.place==V.SMITHY else t("guild")+"  ·  "+item("keeper",0)
		if not V.near_master(p): ref.detail.text=t("room_hint")

const Story=Sim.Story
const HUNT_ART=[
	preload("res://assets/rare0.webp"),preload("res://assets/rare1.webp"),
	preload("res://assets/rare2.webp"),preload("res://assets/rare3.webp"),
	preload("res://assets/rare4.webp"),preload("res://assets/rare5.webp")
]
var story_tab=0
var story_realm=0

func near_merchant():
	var p=profile
	return p.place==0 and p.zone>=3 and p.towns[p.zone-3]>0 and p.pos.distance_to(Story.MERCHANT)<2.75

func open_story(tab=0):
	if profile.place not in [0,V.HALL]: return
	story_realm=profile.zone%3
	story_switch(tab)

func story_switch(tab):
	story_tab=tab
	press_page("story")

func story_choose(r):
	story_realm=r
	story_switch(0)

func story_action(cmd,n):
	world.heading=0.
	world.tilt=.21
	display("game")
	net.action(cmd,n)

func story_screen():
	var q=window_panel(1160,662)
	ui.label(q,t("chapters"),30,7,464,66,34,ui.parchment,0,ui.title)
	for i in 3:
		var title=["story","rare_hunts","town_list"][i]
		ui.button(q,t(title),501+i*193,15,181,50,story_switch.bind(i),"gold" if i==story_tab else "glass",19)
	ui.fill(q,24,79,1110,1,ui.line)
	match story_tab:
		0: chapter_view(q)
		1: hunt_view(q)
		2: towns_view(q)

func chapter_view(q):
	var p=profile
	var r=story_realm
	var s=p.chapters[r]
	var c=mini(2,s/3)
	var done=s==9
	var turn_in=s in [2,5,8]
	var id=r+3*c
	var target=r+(3 if c==2 else 0)
	for i in 3:
		var info=item("realm",i)+"     ·     %d / 3"%(p.chapters[i]/3)
		ui.button(q,info,25+374*i,97,361,53,story_choose.bind(i),"active" if r==i else "glass",19)
	ui.portrait(q,r,26,171,344,463)
	ui.gradient(q,26,385,344,249,ui.clear,Color("071022fd"),true)
	ui.label(q,item("keeper",r),47,507,304,62,47,ui.parchment,0,ui.title)
	ui.label(q,item("guild",r),49,568,300,42,21,ui.gold,0,ui.bold)
	ui.label(q,t("settled") if done else t("book_num",[c+1]),401,164,446,47,20,ui.jade,0,ui.bold)
	for j in 3:
		ui.fill(q,874+j*87,186,77,5,ui.jade if s>=3*(j+1) else (ui.gold if j==c else ui.line))
	ui.label(q,item("title",id),399,204,736,63,43,ui.parchment,0,ui.title)
	ui.label(q,t("save_counted") if done else item("tale",id),403,271,714,127,22,ui.text,0,ui.regular,true)
	if done:
		ui.label(q,t("keep_going"),404,417,691,93,20,ui.dim,0,ui.regular,true)
		ui.button(q,t("town_list")+"    ›",405,553,715,64,story_switch.bind(2),"gold",21)
		return
	var label="go_report" if turn_in else ("story_start" if s%3==0 else "track_it")
	var subject=item("city",target)+"    ·    "+item("monster",target+48)
	var note=item("sp_detail",target)
	var icon=HUNT_ART[target]
	if c==1:
		icon=ui.crest
		var saved=Story.chosen(p,r,true)
		var ruins=Story.chosen(p,r,false)
		var zone=net.snapshot.war.zone
		if zone%3!=r: zone=r+3
		if saved>=3: zone=saved
		elif ruins>=3: zone=ruins
		subject=item("city",zone)+"    ·    "+t("save_short")
		note=t("take_first") if p.pending>=3 else t("rescue")
		if not turn_in:
			label="hold_city"
			if saved>=3: label="show_proof"
			elif ruins>=3:
				label="materials" if p.towns[ruins-3]==-1 else "restore_shop"
				note=t("town_quest" if label=="materials" else "town4")
	var card=ui.panel(q,401,407,727,114,Color("152a40"),ui.line,9)
	if c==1: ui.pic(card,icon,34,9,94,94)
	else: ui.pic(card,icon,5,5,179,104)
	ui.label(card,subject,201,8,514,45,22,ui.gold,0,ui.bold)
	ui.label(card,t("chapter_tip") if turn_in else note,201,49,509,58,18,ui.text,0,ui.regular,true)
	ui.label(q,"◆  +%d %s    ·    +%d XP"%[Story.CASH[c],t("gold"),Story.EXP[c]],402,536,359,41,20,ui.gold,0,ui.bold)
	ui.label(q,t("practice")+"  +"+str(Story.PRACTICE[c]),404,577,356,40,18,ui.jade,0,ui.bold)
	ui.button(q,t(label)+"    ›",770,552,359,65,story_action.bind("chapter",r*10+s),"gold",20)

func hunt_view(q):
	ui.label(q,t("trail_help"),27,82,1101,44,18,ui.dim,0,ui.regular)
	for i in 6:
		var k=48+i
		var known=profile.seen[k]>0
		var selected=profile.echo==k
		var box=ui.panel(q,25+i%3*374,130+i/3*259,361,249,Color("102238"),ui.jade if selected else ui.line,9)
		ui.pic(box,HUNT_ART[i],3,3,355,146)
		ui.gradient(box,3,70,355,80,ui.clear,Color("081021fc"),true)
		ui.label(box,item("monster",k),16,103,331,47,28,ui.parchment,0,ui.title)
		ui.label(box,lang.power(k),14,149,220,40,18,ui.jade,0,ui.bold)
		ui.label(box,item("city",i),201,149,144,40,16,ui.dim,2,ui.bold)
		ui.button(box,t("track_it"),11,191,167,48,story_action.bind("track",k),"gold",17)
		var name_key="equipped" if selected else ("bind" if known else "locked")
		var btn=ui.button(box,t(name_key),184,191,166,48,use_ability.bind(k),"active" if selected else "glass",17)
		btn.disabled=not known

func towns_view(q):
	ui.label(q,t("settled_towns"),28,84,1108,42,19,ui.dim)
	for i in 9:
		var z=i+3
		var state_id=profile.towns[i]
		var contract=profile.contracts[i]
		var box=ui.panel(q,24+i%3*374,136+i/3*169,361,158,Color("11253c"),ui.line,9)
		ui.label(box,item("city",z),13,3,183,43,25,ui.parchment,0,ui.title)
		var color=ui.jade if state_id>0 else (Color("ffab7a") if state_id<0 else ui.dim)
		var status=item("town",2-state_id if state_id<0 else state_id)
		ui.label(box,status,12,40,336,31,17,color,0,ui.bold)
		if state_id==0:
			ui.label(box,item("guild",z),12,69,336,30,16,ui.dim)
			ui.button(box,t("save_short")+"    ›",12,103,337,45,story_action.bind("town_guard",z),"glass",18)
		elif state_id>0:
			ui.label(box,item("monster",51+z%3)+"    ·    70 "+t("gold")+"  +85 XP",12,69,336,30,16,ui.gold)
			var btn=ui.button(box,item("caravan",contract),12,103,337,45,story_action.bind("caravan",z*10+contract),"gold" if contract==2 else "active",17)
			btn.disabled=contract==3
		else:
			ui.label(box,item("monster",z)+"   × 1" if state_id==-1 else t("town4"),12,69,336,30,16,ui.dim)
			ui.button(box,t("materials" if state_id==-1 else "restore_shop"),12,103,337,45,story_action.bind("city_work",z*10-state_id),"gold",17)

# Co-op overlay. The server supplies a compact public roster for every zone.
func roster_key():
	var f=net.snapshot
	return str([f.party,f.war.zone,f.war.phase,f.war.wave,f.war.joined,f.me.pending])

func party_screen():
	var data=net.snapshot
	var d=data.war
	team_key=roster_key()
	var q=window_panel(1162,650)
	var addr=net.listen_ip if net.mode=="host" else address
	ui.label(q,t("party_title"),28,8,327,65,46,ui.parchment,0,ui.title)
	ui.label(q,"%d / 8"%data.count,307,18,123,52,23,ui.jade,0,ui.bold)
	if net.mode=="internet":
		ui.label(q,Invite.pretty(invite_code),433,14,331,55,26,ui.gold,2,ui.bold)
		ui.button(q,t("copy_invite"),788,16,285,51,copy_ticket,"active",18)
	elif not addr.is_empty(): ui.label(q,"IP    "+addr,459,14,607,55,21,ui.gold,2,ui.bold)
	ui.fill(q,25,80,1112,1,ui.line)
	for i in 8:
		var x=25+(i%2)*562
		var y=98+(i/2)*101
		if i>=data.party.size():
			var empty=ui.panel(q,x,y,549,91,Color("101e3094"),Color("34465c"),8)
			ui.label(empty,"0"+str(i+1),23,3,80,82,26,Color("5d7689"),0,ui.title)
			ui.fill(empty,90,45,421,1,Color("304354"))
			continue
		var h=data.party[i]
		var me=h[0]==profile.id
		var accent=Color(Sim.SPELL_COLORS[h[2]])
		var card=ui.panel(q,x,y,549,91,Color("13293f") if me else Color("102034"),ui.gold if me else Color("425976"),8)
		mage_image(card,h[2],6,6,82,79)
		ui.fill(card,6,82,82,3,accent)
		var who=h[1]+("   ·   "+t("party_me") if me else "")
		ui.label(card,who,102,3,287,35,20,ui.parchment,0,ui.bold)
		var status=item("p_state",h[6])
		if h[6]==0 and h[0]==1: status=t("party_host")
		ui.label(card,status,362,4,173,32,16,ui.jade if h[6] in [2,3] else ui.gold,2,ui.bold)
		ui.label(card,item("school",h[2])+"   ·   "+ui.short(h[8],6)+"    /    "+item("city",h[3]),102,34,344,29,16,accent,0,ui.bold)
		if h[7]: ui.label(card,t("p_shield"),396,36,139,28,16,ui.jade,2,ui.bold)
		ui.line_bar(card,103,71,330,7,Color("ff8379")).size.x=330.*h[4]/maxf(1,h[5])
		ui.label(card,"%d / %d"%[h[4],h[5]],434,60,101,26,14,ui.text,2,ui.bold)
	ui.fill(q,25,506,1112,1,ui.line)
	ui.label(q,item("city",d.zone),28,512,242,44,26,ui.gold,0,ui.bold)
	team_status=ui.label(q,lang.status(d),259,512,544,44,20,ui.jade,0,ui.bold)
	ui.label(q,t("party_reward"),28,553,734,72,18,ui.dim,0,ui.regular,true)
	var active_here=d.joined and profile.zone==d.zone and profile.place==0
	var ready=profile.pending>=3
	var label="claim" if ready else ("p_back" if active_here else "party_join")
	ui.button(q,t(label)+"    ›",794,546,340,64,press_page.bind("game") if active_here and not ready else press_page.bind("rescue"),"gold",19)

func interrupted_screen():
	ui.pic(menu,ui.dawn,0,0,W,H)
	ui.fill(menu,0,0,W,H,Color("070e22bb"))
	var q=ui.panel(menu,(W-844)/2,(H-494)/2,844,494,ui.dark,ui.line,14)
	ui.pic(q,ui.crest,36,26,81,81)
	ui.label(q,t(retry_reason),135,20,671,95,41,ui.parchment,0,ui.title)
	ui.fill(q,36,120,774,1,ui.line)
	ui.label(q,t(retry_reason+"_help"),40,144,760,134,23,ui.text,0,ui.regular,true)
	ui.label(q,nick+"    /    "+(internet_addr if internet_mode else address),40,280,760,44,19,ui.gold,0,ui.bold)
	retry_text=ui.label(q,"",40,326,760,42,20,ui.jade,0,ui.bold)
	if retry_left>0.: retry_text.text=t("retry_in",[retry_number+1,ceili(retry_left)])
	ui.button(q,t("invite_label" if internet_mode else "change_ip"),37,389,370,67,change_ip,"glass",20)
	ui.button(q,t("rejoin"),429,389,377,67,retry_now,"gold",20).disabled=retry_reason=="version_mismatch"

func internet_screen():
	ui.pic(menu,ui.dawn,0,0,W,H)
	ui.fill(menu,0,0,W,H,Color("060f23bf"))
	var q=ui.panel(menu,(W-1134)/2,(H-642)/2,1134,642,ui.dark,ui.line,16)
	ui.pic(q,ui.dawn,12,12,404,618)
	ui.gradient(q,12,12,404,618,Color("07122204"),Color("071222ff"),true)
	ui.gradient(q,12,255,404,375,Color("08132200"),Color("081322fa"),true)
	ui.pic(q,ui.crest,39,286,82,82)
	ui.label(q,t("private_hall"),39,369,357,73,43,ui.parchment,0,ui.title)
	ui.fill(q,42,448,62,2,ui.gold)
	ui.label(q,t("private_note"),41,460,350,137,19,ui.text,0,ui.regular,true)
	var x=455
	ui.label(q,t("private_play"),x,15,370,71,50,ui.parchment,0,ui.title)
	ui.label(q,t("private_badge"),830,25,188,52,18,ui.jade,2,ui.bold)
	ui.button(q,"×",1043,23,53,52,press_page.bind("start"),"glass",30)
	ui.fill(q,x,91,641,1,ui.line)
	ui.label(q,t("private_hint"),x,97,640,79,19,ui.dim,0,ui.regular,true)
	ui.label(q,t("endpoint"),x,183,637,32,19,ui.gold,0,ui.bold)
	server_field=ui.field(q,internet_addr,"wss://…",x,222,641,57,225)
	server_field.text_changed.connect(func(s): internet_addr=s)
	ui.label(q,t("invite_label"),x,295,637,32,19,ui.gold,0,ui.bold)
	code_field=ui.field(q,Invite.pretty(invite_code) if Invite.valid(invite_code) else "",t("invite_code_hint"),x,334,380,57,225)
	ui.button(q,t("paste_invite"),x+393,334,248,57,paste_ticket,"glass",18)
	code_field.text_submitted.connect(func(_s): prepare_private(false))
	ui.button(q,t("private_new"),x,420,310,68,prepare_private.bind(true),"active",21)
	ui.button(q,t("private_join"),x+323,420,318,68,prepare_private.bind(false),"gold",21)
	ui.fill(q,x,516,641,1,ui.line)
	if recent_private.has_all(["url","code","school"]) and Invite.valid(str(recent_private.code)) and Invite.address(str(recent_private.url))!="":
		ui.label(q,str(recent_private.get("name",nick)),x,529,256,42,20,ui.parchment,0,ui.bold)
		ui.label(q,Invite.pretty(recent_private.code),x,565,256,42,18,ui.jade,0,ui.bold)
		ui.button(q,t("resume_private"),x+263,539,378,63,resume_private,"glass",18)
	else:
		ui.label(q,t("private_profile"),x,525,638,92,18,ui.jade,0,ui.regular,true)

func apply_invite(value:String) -> bool:
	var joined=Invite.parse(value)
	if joined.is_empty(): return false
	internet_addr=joined[0]
	invite_code=joined[1]
	server_field.text=internet_addr
	code_field.text=Invite.pretty(invite_code)
	return true

func paste_ticket():
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		var value=DisplayServer.clipboard_get()
		if apply_invite(value): return
		var code=Invite.clean(value)
		if Invite.valid(code):
			code_field.text=Invite.pretty(code)
			return
	toast(t("invite_bad"))

func copy_ticket():
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(Invite.ticket(internet_addr,invite_code))
		toast(t("invite_ok"))
	else: toast(t("invite_manual"))

func prepare_private(create:bool):
	if code_field.text.contains("#") or server_field.text.contains("#"):
		var raw=code_field.text if code_field.text.contains("#") else server_field.text
		if not apply_invite(raw):
			toast(t("invite_bad"))
			return
	var endpoint=Invite.address(server_field.text)
	var code=Invite.clean(code_field.text)
	if endpoint.is_empty():
		toast(t("bad_server_help"))
		return
	if not create and not Invite.valid(code):
		toast(t("room_unknown_help"))
		return
	internet_addr=endpoint
	invite_code="" if create else code
	reset_retry()
	choose_game("private_new" if create else "private_join")

func resume_private():
	reset_retry()
	internet_addr=Invite.address(str(recent_private.url))
	invite_code=str(recent_private.code)
	selected=clampi(int(recent_private.school),0,7)
	pending_mode="private_join"
	begin(pending_mode)
