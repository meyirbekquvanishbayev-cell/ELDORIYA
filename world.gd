extends Node3D
const Models=preload("res://models.gd")
const Terrain=preload("res://scenery.gd")
const Outpost=preload("res://valley_scene.gd")
const V=preload("res://valley.gd")
const Actor=preload("res://actor.gd")
const Rules=preload("res://simulation.gd")
const Arcana=preload("res://arcana.gd")
var model=Models.new()
var magic
var learned_timer=0.
var bursts={}
var effects={}
var shop
var status=0
var zoom_in=0.
var kick=0.
var intro=0.
var boss_view=false
var actors={}
var age=0.0
var place=-1
var follow_trail=false
var free_look=false
var zone=-1
var camera=Camera3D.new()
var town
var heading=0.0
var tilt=0.19
var near_id=-1
var nearest_distance=1000.0
var flash=0.0
var relic
var has_charm=false
var shard
var lang
var low=false
var legacy_gl=false
var houses=[]
var zoom=1.0
func _ready():
	legacy_gl=RenderingServer.get_video_adapter_name().to_lower().contains("swiftshader")
	add_child(camera)
	camera.current=true
	camera.near=.16
	camera.far=230
	camera.fov=59
	low=OS.has_feature("mobile")
func set_quality(light:bool):
	low=light
	get_viewport().scaling_3d_scale=.72 if low and not legacy_gl and DisplayServer.window_get_size().y>540 else 1.0
	if town:
		town.sun.shadow_enabled=not low and not legacy_gl
		town.particles.amount=(42 if town.r==1 else 20) if low else (180 if town.r==1 else 72)
	if magic:
		magic.tiny=low
		magic.light.visible=not low

func rebuild(z:int,site:int=0,bearing:int=-1,owned:bool=false):
	if town:
		remove_child(town)
		town.queue_free()
	actors.clear()
	effects.clear()
	shop=null
	status=0
	relic=null
	shard=null
	zone=z
	place=site
	free_look=false
	town=Terrain.new() if place==0 else Outpost.new()
	add_child(town)
	magic=Arcana.new()
	town.add_child(magic)
	magic.setup(model)
	if place==0: town.build(z,model)
	else: town.explore(place,z,model,magic,owned)
	set_quality(low)
	learned_timer=0.
	bursts.clear()
	intro=1.12 if not place else 0.
	houses=Rules.houses(z) if not place else []
	if not place and z in [0,3]: houses.append([V.DOOR-Vector2(0,1.62),Vector2(4.6,2.57)])
	if place==0:
		actor("keeper","keeper",Rules.KEEPER)
		actor("guide","guide",Rules.RANGER)
	elif place in [V.HALL,V.SMITHY]:
		actor("keeper","keeper" if place==V.HALL else "smith",V.NPC)
	zoom=1.0
	heading=0. if bearing<0 else PI
	tilt=.25 if place in [V.CAVE,V.WOODS] else .19

func actor(key,kind:String,where:Vector2,species:int=-1):
	if not actors.has(key):
		var a=Actor.new()
		town.add_child(a)
		a.build(model,kind,zone if species<0 else species,where)
		actors[key]=a
	return actors[key]

func hero(key,loc,ang,hp,swing,aim,damage,cast,eff,origin,shield,person_name,school,impact,aim2,echo_fx):
	var a=actor(key,"hero" if key=="me" else "ally",loc)
	a.update_motion(loc,ang,damage)
	if key=="me":
		a.charm.visible=has_charm
	a.hp=hp
	a.school_color(school)
	if impact>a.last_impact+.1 and echo_fx>=0:
		blast(loc,aim2,16+echo_fx)
	a.last_impact=impact
	a.aura.visible=shield>0
	a.name_text=person_name
	if cast>a.last_cast+.1 and eff>=0:
		blast(origin,aim,eff)
	if swing>a.swing+.1:
		blast(loc,aim,-1)
	a.last_cast=cast
	a.swing=swing

func refresh(data:Dictionary):
	var p=data.me
	if zone!=p.zone or place!=p.place:
		rebuild(p.zone,p.place,p.look,p.relic>0)
	follow_trail=place==V.WOODS and p.auto_walk!=0
	if place==V.CAVE: town.set_open(p.relic>0)
	has_charm=p.relic==2
	hero("me",p.pos,p.face,p.hp,p.swing,p.aim,p.flash,p.cast,p.effect,p.origin,p.shield,p.nick,p.school,p.impact,p.echo_aim,p.echo_fx)
	show_powers("me",p.mist,p.frost,p.ice_spot,p.ice_n,p.ember,p.fire_spot)
	if not place: set_siege(data.war)
	magic.update_event(data.war,zone if not place else -1)
	town.gate_open=not place and zone==data.war.zone and data.war.phase in ["warning","rest","assault"]
	boss_view=not place and zone==data.war.zone and data.war.boss>=0
	if p.learn_fx>learned_timer+.12 and p.new_kind>=0: magic.absorb(p.learn_at,p.pos,p.new_kind)
	learned_timer=p.learn_fx
	see_dash("me",p.dash,p.from_step,p.pos)
	check_link("me",p.burst,p.point,p.link_color,p.last_element)
	var present={"me":true,"keeper":true,"guide":true}
	if place==0 and zone>=3:
		market(p.towns[zone-3])
		if status>0:
			present["trader"]=true
			actor("trader","trader",Rules.Story.MERCHANT).name_text=lang.t("merchant")
	if actors.has("keeper"): actors.keeper.name_text=lang.t("smith_name") if place==V.SMITHY else lang.item("keeper",zone%3)
	if actors.has("guide"): actors.guide.name_text=lang.item("guide",zone%3)
	for h in data.allies:
		var key="p"+str(h[0])
		hero(key,h[2],h[3],h[4],h[6],h[7],h[8],h[9],h[10],h[11],h[12],h[1],h[13],h[14],h[15],h[16])
		show_powers(key,h[23],h[24],h[25],h[26],h[27],h[28])
		see_dash(key,h[21],h[22],h[2])
		check_link(key,h[17],h[18],h[19],h[20])
		present[key]=true
	near_id=-1
	nearest_distance=1000.0
	var best=INF
	for b in data.mobs:
		var a=actor(b[0],"sentinel" if b[9] else Rules.Book.SHAPES[b[6]],b[1],b[6])
		a.max_life=b[7]
		if b[9]:
			a.scale=Vector3.ONE*1.16
			a.windup=1.-data.war.fuse/Rules.Battle.FUSE if data.war.fuse>0. else 0.
			a.slam=data.war.shock
		if b[8] and not a.has_meta("invasion"):
			a.set_meta("invasion",true)
			magic.glow(a,Vector3(0,.74,.0),2.28,"b34fff",.66)
			a.ring.material_override=model.mat("ff4779",true)
			model.part(a,"ring","d580ff",Vector3(0,.083,0),Vector3(1.61,.54,1.61),Vector3.ZERO,true)
		a.update_motion(b[1],b[2],b[4])
		a.ice.visible=b[5]>0
		a.hp=b[3]
		a.name_text=lang.t("warden") if b[9] else ("◆ " if b[8] else "")+lang.item("monster",b[6])
		present[b[0]]=true
		if b[6]>=48:
			if b[11]>a.last_cast+.1:
				var hue=Rules.SPELL_COLORS[Rules.Book.element(b[6])]
				var impact=b[1] if b[6] in [48,51] else b[12]
				magic.impact(Vector3(impact.x,.12,impact.y),Color(hue),4.1,Rules.Book.element(b[6]))
				magic.cast(b[1],b[12],Rules.Book.element(b[6]),false)
			a.last_cast=b[11]
			a.visible=b[10]<=0.
			if not a.visible: continue
		var d=p.pos.distance_to(b[1])
		var score=Rules.score(d,b[8],data.war.joined)
		if b[0]==p.mark and d<=Rules.REACH and not data.war.joined: score-=19.
		if score<best:
			best=score
			near_id=b[0]
			nearest_distance=d
	for k in actors.keys():
		if not present.has(k):
			if effects.has(k): clear_powers(k)
			actors[k].queue_free()
			actors.erase(k)
		elif k is int: actors[k].ring.visible=k==near_id and nearest_distance<=Rules.REACH
	flash=p.flash

func see_dash(id,timer,source,dest):
	var token="move_"+str(id)
	if timer>3.03 and bursts.get(token,0.)<1.0:
		var trails=model.group(town)
		var a=Vector3(source.x,.67,source.y)
		var b=Vector3(dest.x,.67,dest.y)
		for n in 6:
			var drift=Vector3(0,.163*n,.17*sin(n))
			magic.ray(trails,a+drift,b+drift,.038 if n%2 else .078,"7ae8fc" if n%2 else "ddfbff")
		magic.glow(trails,a,2.45,"73c5ff")
		var timer1=trails.create_tween()
		timer1.tween_interval(.3)
		timer1.tween_callback(trails.queue_free)
	bursts[token]=timer

func check_link(id,timer,pos,first,second):
	if timer>bursts.get(id,0.)+.15 and first>=0 and second>=0:
		magic.link(pos,first,second)
		if id=="me":
			kick=.37
			zoom_in=.81
	bursts[id]=timer

func set_siege(data):
	var show_crystal=zone==data.zone and data.phase in ["warning","assault","rest"]
	if relic: relic.visible=show_crystal
	if not show_crystal: return
	if not relic:
		var spot=Rules.Battle.CRYSTAL
		relic=model.group(town,Vector3(spot.x,0,spot.y))
		model.part(relic,"cyl","5c5451",Vector3(0,.16,0),Vector3(1.71,.32,1.71))
		model.part(relic,"ring","ffd87f",Vector3(0,.36,0),Vector3(1.58,1.22,1.58),Vector3.ZERO,true)
		magic.glow(relic,Vector3.UP*1.37,3.2,"3bdefa",.71)
		magic.disc(relic,Vector3.UP*.164,3.29,"4efcff")
		shard=model.part(relic,"gem","84f4fc",Vector3(0,1.06,0),Vector3(.71,1.4,.71),Vector3.ZERO,true)
	shard.material_override=model.mat("fe8261" if data.hp<65 else "84f4fc",true)

func blast(origin:Vector2,dest:Vector2,magic:int):
	var color="ffe79a"
	if magic>=16: color=Rules.SPELL_COLORS[Rules.Book.element(magic-16)]
	elif magic>=0: color=Rules.SPELL_COLORS[magic/2]
	if magic>=0:
		self.magic.cast(origin,dest,Rules.Book.element(magic-16) if magic>=16 else magic/2,magic>=16 or magic%2==1)
		if actors.has("me") and actors.me.position.distance_to(Vector3(origin.x,0,origin.y))<.7:
			zoom_in=.57
		return
	var start=Vector3(origin.x,1.34,origin.y)
	var end=Vector3(dest.x,1.08,dest.y)
	var root=model.group(town)
	var t=root.create_tween().set_parallel(true)
	if start.distance_to(end)>.18:
		var path=model.part(root,"oval",color,start,Vector3.ONE*(.24 if magic!=-1 else .115),Vector3.ZERO,true)
		t.tween_property(path,"position",end,.18)
		var beam=model.part(root,"box",color,(start+end)*.5,Vector3(.035,.035,start.distance_to(end)),Vector3.ZERO,true)
		beam.look_at(end,Vector3.LEFT if absf(start.direction_to(end).y)>.99 else Vector3.UP)
		t.tween_property(beam,"scale:x",.005,.24)
		t.tween_property(beam,"scale:y",.005,.24)
	var halo=model.part(root,"ring",color,Vector3(end.x,.13,end.z),Vector3(.3,.67,.3),Vector3.ZERO,true)
	var diameter=4.2 if magic>=0 else 1.55
	if magic in [1,3,5,9,11,15]: diameter=10.2
	t.tween_property(halo,"scale",Vector3(diameter,.005,diameter),.38)
	var count=(7 if low else 12) if magic>=0 else (3 if low else 5)
	for i in count:
		var angle=TAU*i/count
		var pt=model.part(root,"gem",color,end,Vector3(.092,.228,.09),Vector3(.2,angle,.4),true)
		var aim=end+Vector3(sin(angle),sin(5*angle)+.35,cos(angle))*1.24
		t.tween_property(pt,"position",aim,.36).set_delay(.13)
		t.tween_property(pt,"scale",Vector3.ONE*.005,.33).set_delay(.14)
	t.chain().tween_callback(root.queue_free)

func orbit(delta:Vector2):
	free_look=true
	heading=wrapf(heading-.0052*delta.x,-PI,PI)
	tilt=clampf(tilt+.0035*delta.y,.09,.93)
func input_world(move:Vector2):
	return move.rotated(-heading)
func _process(delta):
	if not actors.has("me"): return
	age+=delta
	if shard and relic.visible:
		shard.rotation.y+=delta*1.78
		shard.position.y=1.31+.126*sin(age*2.7)
	var center=actors.me.position
	for key in actors:
		var a=actors[key]
		a.visible=a.goal.distance_to(center)<(26 if low else 34)
		if a.visible:
			a.animate(delta,age)
	intro=maxf(0.,intro-delta)
	zoom_in=maxf(0.,zoom_in-delta*1.45)
	kick=maxf(0.,kick-delta)
	var breeze=sin(age*1.53)*.014
	var target=actors.me.position+Vector3.UP*(2.08+breeze+.31*intro)
	camera.fov=lerpf(camera.fov,(63. if boss_view else 57.)-zoom_in*8.,minf(1.,delta*8.))
	if place in [V.HALL,V.SMITHY]: target.y-=.33
	if follow_trail and not free_look:
		heading=lerp_angle(heading,actors.me.yaw,1.-exp(-delta*3.8))
	var distance=4.41 if place in [V.HALL,V.SMITHY] else (4.95 if place==V.CAVE else 5.8)
	var offset=Vector3(0,0,distance+intro*1.62).rotated(Vector3.RIGHT,-tilt-intro*.073).rotated(Vector3.UP,heading+intro*.24)
	# Pull the camera toward the hero when a house would obscure the view.
	var factor=1.0
	var origin=Vector2(target.x,target.z)
	var ray=Vector2(offset.x,offset.z)
	for house in houses:
		if origin.distance_to(house[0])>12: continue
		var gap=house[0]-origin
		var half=house[1]*.5+Vector2(.16,.16)
		var dx=ray.x if absf(ray.x)>.0001 else .0001
		var dy=ray.y if absf(ray.y)>.0001 else .0001
		var t1=(gap.x-half.x)/dx
		var t2=(gap.x+half.x)/dx
		var t3=(gap.y-half.y)/dy
		var t4=(gap.y+half.y)/dy
		var enter=maxf(minf(t1,t2),minf(t3,t4))
		var leave=minf(maxf(t1,t2),maxf(t3,t4))
		if leave>=enter and enter>0 and enter<factor: factor=enter
	if place!=0:
		var bound=Vector2(7.45,8.83) if place in [V.HALL,V.SMITHY] else Vector2(8.2 if absf(origin.y)<10 else 4.14,15.87)
		if place==V.WOODS:
			bound=Vector2(22.,42.)
			if absf(origin.x-V.MOUTH_X)<5.76 and origin.y*ray.y<0. and absf(ray.y)>.0001:
				factor=minf(factor,clampf((absf(origin.y)-12.8)/absf(ray.y),.33,1.))
		for axis in 2:
			if absf(ray[axis])>.0001:
				factor=minf(factor,clampf((bound[axis]-origin[axis]*signf(ray[axis]))/absf(ray[axis]),.27,1.))
	zoom=minf(factor,lerpf(zoom,1.0,minf(delta*6,1.0)))
	camera.position=target+offset*zoom+Vector3.UP*(1-zoom)*4.2
	camera.position+=Vector3(sin(age*68.),cos(age*77.),0)*kick*.173
	camera.look_at(target-Vector3.UP*(1-zoom)*1.1)
	town.particles.position=target+Vector3(0,0. if place else (-1.2 if zone%3==2 else 5.5),-4)

func clear_powers(key):
	for node in effects[key].values(): node.queue_free()
	effects.erase(key)

func show_powers(key,mist,frost,ice_spot,n,ember,fire_spot):
	var a=actors[key]
	a.body.visible=mist<=0.
	if mist<=0 and frost<=0 and ember<=0:
		if effects.has(key): clear_powers(key)
		return
	if not effects.has(key): effects[key]={}
	var fx=effects[key]
	for id in ["mist","ice","fire"]:
		var left=mist if id=="mist" else (frost if id=="ice" else ember)
		if left<=0.:
			if fx.has(id):
				fx[id].queue_free()
				fx.erase(id)
			continue
		if not fx.has(id):
			var node=model.group(town)
			fx[id]=node
			match id:
				"ice":
					for j in range(-4,5):
						var high=1.8+.48*cos(4*j)
						model.part(node,"tent","78ceffb0",Vector3(j*.791,high*.5,0),Vector3(1.14,high,.67),Vector3(0,0,-.065*j),true)
						model.part(node,"gem","defbffa2",Vector3(j*.79,high*.72,.09),Vector3(.26,high,.3),Vector3(0,0,-.09*j),true)
					magic.glow(node,Vector3.UP,5.8,"66d5ff",.82)
				"mist":
					model.part(node,"coat","61ffe54b",Vector3.UP*.79,Vector3(.83,1.47,.74),Vector3.ZERO,true)
					model.part(node,"oval","aefffc7a",Vector3.UP*1.712,Vector3(.45,.49,.465),Vector3.ZERO,true)
					magic.glow(node,Vector3.UP,3.9,"4efce2")
					magic.disc(node,Vector3.UP*.15,2.52,"38ebd9")
				"fire":
					magic.disc(node,Vector3.UP*.103,10.7,"ff6217",true)
					for j in 12:
						var pos=Vector3(4.3*cos(j*PI/6.),.46,4.3*sin(j*PI/6.))
						model.part(node,"gem","ff832cbd",pos,Vector3(.23,1.15+.63*cos(j),.29),Vector3(.31,0,.21),true)
						magic.glow(node,pos,1.82,"ff5b13")
		var e=fx[id]
		e.scale.y=minf(1.,left*3.)
		if id=="mist": e.position=a.goal
		if id=="ice":
			e.position=Vector3(ice_spot.x,.0,ice_spot.y)
			e.rotation.y=atan2(n.x,n.y)
		if id=="fire": e.position=Vector3(fire_spot.x,.0,fire_spot.y)

func market(condition):
	if status==condition: return
	status=condition
	if shop: shop.queue_free()
	if condition==0: return
	var pos=Rules.Story.MERCHANT
	shop=model.group(town,Vector3(pos.x,0,pos.y-.87))
	if condition<0:
		for j in 7:
			model.part(shop,"box","644338",Vector3(sin(j),.075+j*.086,cos(j)*.38),Vector3(1.23,.14,.27),Vector3(.12,j*1.7,.26))
		magic.glow(shop,Vector3.UP*.9,2.5,"ff8c39")
		return
	for side in [-1,1]:
		model.part(shop,"cyl","603932",Vector3(side*1.48,1.38,.21),Vector3(.11,2.8,.11))
		model.part(shop,"box","8c4f2b",Vector3(side*1.11,.43,.48),Vector3(.93,.86,1.08))
		for j in 3:
			model.part(shop,"gem",["ff6744","fbce62","5ddfb3"][j],Vector3(side*(.86+.21*j),.98,.77),Vector3(.23,.25,.26))
	for j in range(-4,5):
		var cloth="137773" if j%2 else "e4ba76"
		model.part(shop,"box",cloth,Vector3(j*.4,2.93,.13),Vector3(.41,.10,2.13),Vector3(.27,0,0))
		model.part(shop,"box",cloth,Vector3(j*.4,2.52,1.14),Vector3(.41,.33,.075))
