extends Node3D
const Rules=preload("res://simulation.gd")
const PALETTE=[
	["56975b","c4ad90","16614d","efc996","146873","515886","abc4eb"],
	["c4d7e2","9caebb","39596a","98a7ba","43649c","53688c","c7ddea"],
	["884937","ba815c","865231","b76353","7e3042","6e4550","f0ad8e"]
]
var model
var zone:int
var r:int
var district:int
var rng=RandomNumberGenerator.new()
var ground:Color
var path:Color
var tree:Color
var wall:Color
var roof:Color
var rock:Color
var haze:Color
var env
var particles
var flag_color
var sky_material
var sun
var dusk=0.0
var gate_open=false
const sky_art=preload("res://assets/horizon.png")
var storm_tint=Color("5d4e94")
var sunlight=Color.WHITE
func randf2(a,b): return rng.randf_range(a,b)
func tint(c:Color, strength=0.13):
	return c.lerp(Color.WHITE,randf2(0,0.07)).darkened(randf2(0,strength))
func at(x,y,z): return Vector3(x,y,z)
func put(kind,col,p,sz,rot=Vector3.ZERO): model.put(kind,col,p,sz,rot)
func box(col,p,sz,rot=Vector3.ZERO): put("box",col,p,sz,rot)

func build(index:int, models):
	model=models
	zone=index
	r=index%3
	district=floori(index/3.0)
	rng.seed=23107+index*403
	var c=PALETTE[r]
	ground=Color(c[0]).lerp([Color(c[0]),Color("91a28e"),Color("93a387"),Color("927191")][district],0.22)
	path=Color(c[1])
	tree=Color(c[2])
	wall=Color(c[3])
	roof=Color(c[4]).lerp([Color(c[4]),Color("bf824a"),Color("328279"),Color("654885")][district],0.51)
	rock=Color(c[5])
	haze=Color(c[6])
	flag_color=["175655","263f78","8a3024","713854"][district]
	sky_and_sun()
	land()
	border_walls()
	neighborhoods()
	guild()
	groves()
	if zone==0: bridge()
	if zone in [0,3]: guild_door()
	model.flush(self)
	weather()

func sky_and_sun():
	env=WorldEnvironment.new()
	var e=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=haze
	var dome=MeshInstance3D.new()
	var globe=SphereMesh.new()
	globe.radius=160
	globe.height=320
	dome.mesh=globe
	var shade=Shader.new()
	shade.code="""shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;
uniform sampler2D horizon : source_color, filter_linear, repeat_disable;
uniform vec3 sky_tone : source_color;
uniform float offset;
uniform float night=0.;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 vec3 a=normalize(p);
 float u=atan(a.x,-a.z)/3.14159265;
 u=1.-abs(mod(u+.637+offset,2.)-1.);
 float v=.846-asin(clamp(a.y,-1.,1.))*1.65;
 vec3 day=texture(horizon,vec2(u,clamp(v,0.001,.999))).rgb * sky_tone;
 day=mix(day,vec3(.075,.25,.55),smoothstep(0.0,.16,-v));
 vec3 storm=day*vec3(.24,.12,.46)+vec3(.043,.021,.12);
 float shine=max(0.,dot(a,normalize(vec3(.0,.23,-1.))));
 storm+=vec3(.29,.045,.29)*pow(shine,7.);
 ALBEDO=mix(day,storm,night);
}"""
	sky_material=ShaderMaterial.new()
	sky_material.shader=shade
	sky_material.set_shader_parameter("horizon",sky_art)
	sky_material.set_shader_parameter("sky_tone",[Color("fffafa"),Color("dcefff"),Color("ffb78a")][r])
	sky_material.set_shader_parameter("offset",.082*r-.022*district)
	dome.material_override=sky_material
	dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("b8c8f9") if r!=2 else Color("efb1ae")
	e.ambient_light_energy=.39
	e.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure=1.0
	e.fog_enabled=true
	e.fog_light_color=haze
	e.fog_light_energy=.7
	e.fog_density=.0068 if r==1 else .004
	e.fog_sky_affect=0.0
	env.environment=e
	add_child(env)
	sun=DirectionalLight3D.new()
	sunlight=[Color("ffe2ae"),Color("fef5ff"),Color("ffb473")][r]
	sun.light_energy=.53 if r!=1 else .47
	sun.light_color=sunlight
	sun.rotation_degrees=Vector3(-31-3*r,-40+district*17,0)
	sun.shadow_enabled=not RenderingServer.get_video_adapter_name().to_lower().contains("swiftshader")
	sun.directional_shadow_max_distance=40
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias=.11
	add_child(sun)

func _process(delta):
	var next=move_toward(dusk,1.0 if gate_open else 0.,delta*.8)
	if next==dusk: return
	dusk=next
	sky_material.set_shader_parameter("night",dusk)
	env.environment.fog_light_color=haze.lerp(storm_tint,dusk)
	env.environment.fog_density=lerpf(.0068 if r==1 else .004,.009,dusk)
	env.environment.ambient_light_color=(Color("b8c8f9") if r!=2 else Color("efb1ae")).lerp(Color("938add"),dusk)
	env.environment.ambient_light_energy=.39-dusk*.06
	sun.light_color=sunlight.lerp(Color("c0adff"),dusk)
	sun.light_energy=(.53 if r!=1 else .47)-.19*dusk

func border_walls():
	for i in 4:
		var dir=Rules.GATES[i].normalized()
		var across=at(-dir.y,0,dir.x)
		for k in [-1,1]:
			var base=at(dir.x*36.5,0,dir.y*36.5)+across*k*21.
			var a=atan2(dir.x,dir.y)
			box(rock,base+at(0,.74,0),at(35,1.48,1.2),at(0,a,0))
			box(rock.darkened(.18),base+at(0,1.56,0),at(35,.26,1.39),at(0,a,0))
			for t in 21:
				var p=base+across*(t*1.73-17)
				box(rock,p+at(0,2.,0),at(.98,.8,1.22),at(0,a,0))
	for i in 16:
		var side=1 if i%2==0 else -1
		var p=at(side*(10.3+randf2(0,2.4)),0,-22.5+6.28*floori(i/2.))
		if absf(p.z)<8. or absf(p.z+10.5)<3.: continue
		var h=randf2(3.6,5.2)
		put("coat","48343c",p+at(0,h*.43,0),at(.42,h*.87,.45),at(.06,0,.07*side))
		for k in 4:
			var a=k*1.57+i
			var branch=p+at(cos(a)*.76,h*.68,sin(a)*.76)
			put("coat","523137",branch,at(.21,1.9,.21),at(.74*sin(a),0,-.74*cos(a)))
		var bloom=Color(["d98088","92bed3","c43845"][r]).lerp(tree,.84 if i%3==0 else .03)
		for k in 17:
			var a=k*2.4
			var radius=sqrt(float(k)/17.)*1.93
			var point=p+at(cos(a)*radius,h+1.08-radius*.6+randf2(-.3,.23),sin(a)*radius)
			var col=tint(bloom.lerp(Color("fff3d6"),randf2(.03,.37)),.11)
			put("gem",col,point,at(2.1,1.53,2.3),at(.23,a,.19))
			put("gem",col.lightened(.14),point+at(.2,.6,.17),at(1.6,.61,1.2))

func bridge():
	# The spawn point of the first pack sits on this shallow ford.
	var mid=at(0,.015,-8)
	var water=MeshInstance3D.new()
	var stream=PlaneMesh.new()
	stream.size=Vector2(22.6,3.8)
	water.mesh=stream
	water.position=mid
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface=ShaderMaterial.new()
	surface.shader=Shader.new()
	surface.shader.code="""shader_type spatial;
	void fragment() {
		vec2 p=UV*vec2(21.,9.);
		float ripples=sin(p.y*8. + sin(p.x*1.8-TIME*1.4)*1.8 + TIME);
		float shine=smoothstep(.94,1.,ripples)*smoothstep(.2,.94,sin(p.x*3.2+TIME));
		float bank=smoothstep(.25,.5,abs(UV.y-.5));
		ALBEDO=mix(vec3(.036,.27,.36),vec3(.095,.49,.48),bank+.09*ripples);
		EMISSION=.31*shine*vec3(.59,.94,1.);
		ROUGHNESS=.47;
	}"""
	water.material_override=surface
	add_child(water)
	for i in 15:
		box(["835337","946547","a3744c","916042"][i%4],mid+at(0,.023,(i-7)*.33),at(7.9,.083,.32))
	for side in [-1,1]:
		for i in 21:
			var x=(4.3+.35*i)*side
			for bank in [-1,1]:
				put("gem","69777b" if i%2 else "7c8584",mid+at(x,.055,bank*1.93),at(.61,.29+.08*sin(i),.53))
		for n in [-2.25,0.,2.25]:
			var c=mid+at(side*3.95,0,n)
			box("593534",c+at(0,.53,0),at(.22,1.06,.22))
			box("dbac59",c+at(0,1.05,0),at(.27,.105,.27))
			put("gem","63d6d6",c+at(0,1.19,0),at(.2,.27,.2))
		for y in [.38,.8]:
			box("825335",mid+at(side*3.95,y,0),at(.15,.12,4.58))

func land():
	var mesh=PlaneMesh.new()
	mesh.size=Vector2(138,138)
	var floor_mesh=MeshInstance3D.new()
	floor_mesh.mesh=mesh
	var shade=Shader.new()
	shade.code="""shader_type spatial;
uniform vec3 soil : source_color;
uniform vec3 road : source_color;
varying vec2 spot;
float hash(vec2 p) {return fract(sin(dot(p, vec2(42.37,91.453))) * 43755.82);}
float noise(vec2 p) {
 vec2 a=floor(p), b=fract(p);
 b=b*b*(3.0-2.0*b);
 return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+vec2(1,1)),b.x),b.y);
}
void vertex(){spot=VERTEX.xz;}
void fragment(){
 vec2 p=spot;
 float n=0.49*noise(p*0.48)+0.27*noise(p*2.1)+0.17*noise(p*7.0)+0.07*noise(p*26.0);
 float dist=min(abs(p.x-1.7*sin(p.y*.21)-1.4),abs(p.y-2.0*sin(.24*p.x)-1.0));
 dist=min(dist,length(p-vec2(-1.,0.))-2.2);
 float mask=smoothstep(0.8,2.2,dist+2.2*n-1.);
 vec2 q=p*vec2(.95,1.42)+.07*n;
 q.x+=floor(q.y)*.5;
 vec2 d=abs(fract(q)-.5);
 float edge=smoothstep(.418,.49,max(d.x,d.y)+.14*(n-.5));
 float tile=hash(floor(q));
 vec3 stone=mix(road,vec3(.24,.29,.39),.34*tile);
 stone=mix(stone,vec3(.22,.21,.245),.38*edge);
 vec3 turf=soil*(.76+.37*smoothstep(.2,.65,n)+.09*floor(n*4.));
 ALBEDO=mix(stone,turf,mask)*(.74+.47*n);
 ROUGHNESS=.94;
}"""
	var material=ShaderMaterial.new()
	material.shader=shade
	material.set_shader_parameter("soil",ground)
	material.set_shader_parameter("road",path)
	floor_mesh.material_override=material
	floor_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	for i in 590:
		var p=Vector2(randf2(-35,35),randf2(-35,35))
		if zone==0 and absf(p.x)<12.8 and absf(p.y+8.)<3.55: continue
		var d=minf(absf(p.x-1.7*sin(p.y*.21)-1.4),absf(p.y-2*sin(p.x*.24)-1))
		if d<1.65 or p.length()<4.0: continue
		var col=tint(ground,.2)
		for j in 7:
			var pt=at(p.x+randf2(-1.7,1.7),0,p.y+randf2(-1.7,1.7))
			var sc=randf2(.13,.52)
			if r==1: sc*=.63
			put("grass",col,pt+Vector3.UP*sc*.42,at(.11,sc,.10),at(0,randf2(0,6.2),randf2(-.47,.47)))
			if j==0 and r!=1:
				put("gem",["ef7743","fdd993","fee7bd","bc83b0"][i%4],pt+Vector3.UP*sc*.85,at(.125,.09,.12))
			if j==1: put("gem",tint(rock,.3),pt,at(sc,.65*sc,sc*1.3))
	for i in 80:
		var p=at(randf2(-33,33),0,randf2(-31,31))
		put("gem",tint(path,.35),p,at(.48,.12,.36))

func guild():
	var center=at(Rules.KEEPER.x-.45,0,-.88)
	var gold=Color("e3b266")
	put("cyl",path.lightened(.13),center,at(5.45,.14,5.45))
	put("ring",gold,center+at(0,.085,0),at(4.6,.9,4.6))
	for i in [-1,1]:
		for j in [-1,1]:
			var p=center+at(i*1.94,0,j*1.48)
			put("cyl","755340",p+at(0,1.7,0),at(.17,3.4,.17))
			for y in [.32,2.87,3.33]:
				put("cyl",gold,p+at(0,y,0),at(.29,.18,.29))
			put("oval",gold,p+at(0,2.71,0),at(.32,.32,.32))
		box("754427",center+at(1.94*i,3.2,0),at(.19,.25,3.25))
		box(flag_color,center+at(i*1.5,2.2,-1.42),at(.67,1.9,.08))
		box(gold,center+at(i*1.5,2.26,-1.36),at(.33,.33,.05),at(0,0,PI*.25))
	box("5b4030",center+at(0,3.23,1.48),at(4.28,.24,.19))
	put("tent",flag_color,center+at(0,3.79,0),at(6.1,1.28,5))
	put("cyl",gold,center+at(0,3.18,0),at(6.06,.09,5.08))
	for n in 8:
		var ang=n*TAU/8.
		put("oval",gold,center+at(2.81*sin(ang),3.08,2.32*cos(ang)),at(.119,.45,.119))
	put("cone",gold,center+at(0,4.74,0),at(.43,1.12,.43))
	box(gold,center+at(0,3.29,1.63),at(.49,.49,.09),at(0,0,PI*.25))
	for i in 3:
		var p=center+at(-1.42+(.54 if i==2 else 0.),.39 if i!=1 else 1.16,-.35 if i!=2 else .72)
		box("885933",p,at(.78,.76,.72))
		for y in [-.29,.29]: box("4c3d33",p+at(0,y,0),at(.82,.065,.75))
	for side in [-1,1]:
		for k in range(3):
			var pos=at(2.0+side*4.2,0,-10-9*k)
			put("cyl","594237",pos+at(0,1.1,0),at(.13,2.2,.13))
			put("cyl",gold,pos+at(0,2.32,0),at(.43,.50,.43))
			put("cone",roof,pos+at(0,2.77,0),at(.73,.44,.73))

func groves():
	for i in 169:
		var side=i%4
		var x=randf2(-44,44)
		var z=randf2(-40,45)
		if side<2: x=(1 if side==0 else -1)*randf2(34.9,48)
		if side==2: z=randf2(35,44)
		if side==3: z=randf2(-39,-35)
		if side==3 and absf(x)<14: continue
		var pos=at(x,0,z)
		var h=randf2(2,7)
		if i%4==0 or r==2 and i%2==0:
			var rot=at(randf2(-.32,.32),randf2(0,6.2),randf2(-.32,.32))
			put("gem",tint(rock),pos,at(h*.94,h*1.4,h*.89),rot)
			if r==2:
				put("cone",tint(Color("ce542c")),pos+at(0,.52*h,0),at(h*.32,h*.84,h*.32),rot)
			continue
		put("cyl","593d32",pos+at(0,h*.3,0),at(h*.076,h*.64,h*.076))
		var c=tint(tree,.25)
		for k in 3:
			var d=h*(.55-k*.089)
			var p=pos+at(0,h*(.42+k*.216),0)
			put("cone",c.lightened(k*.04),p,at(d,h*.57,d))
			if r==1: put("cone","e6f5ff",p+at(0,h*.08,0),at(d*.95,h*.5,d*.95))
	for i in 55:
		var a=TAU*i/55
		var p=at(34.8*cos(a),.26,34.8*sin(a))/maxf(absf(cos(a)),absf(sin(a)))
		if absf(p.x)<3.4 or absf(p.z)<3.4: continue
		put("gem",tint(rock),p,at(randf2(1.2,3.9),randf2(1.4,3.4),2.25))

func weather():
	particles=CPUParticles3D.new()
	particles.amount=180 if r==1 else 72
	particles.lifetime=6
	particles.visibility_aabb=AABB(Vector3(-17,-12,-17),Vector3(34,24,34))
	particles.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents=Vector3(13,3,14)
	particles.direction=Vector3(.2,-1.0,0.1) if r!=2 else Vector3(.42,1,.12)
	particles.gravity=Vector3(0,-.20 if r!=2 else .18,0)
	particles.initial_velocity_min=1.3
	particles.initial_velocity_max=2.5
	particles.scale_amount_min=.016
	particles.scale_amount_max=.054
	particles.mesh=model.shape("gem")
	particles.material_override=model.mat(["fff3b3","ffffff","ffaf55"][r],true)
	particles.preprocess=3.5
	add_child(particles)

func neighborhoods():
	var wood=Color("49313a")
	var tiles=Color("30575c") if r==0 else Color("405781") if r==1 else Color("84353a")
	for site in Rules.houses(zone):
		var pos=at(site[0].x,0,site[0].y)
		var w=site[1].x
		var d=site[1].y
		var h=randf2(3.15,4.4)+[.8,.28,1.,.6][district]
		var plaster=tint(wall,.3)
		box(plaster,pos+at(0,h*.5,0),at(w,h,d))
		box(plaster.darkened(.25),pos+at(0,.38,0),at(w+.18,.76,d+.18))
		box(wood,pos+at(0,h,0),at(w+.36,.21,d+.36))
		box(wood,pos+at(0,h*.72,0),at(w+.15,.11,d+.15))
		for sx in [-1,1]:
			for sz in [-1,1]:
				box(wood,pos+at(sx*w*.49,h*.5,sz*d*.49),at(.23,h,.23))
				box(wood,pos+at(sx*w*.365,h*.85,sz*d*.506),at(.11,h*.44,.1),at(0,0,sx*1.0))
				box(wood,pos+at(sx*w*.506,h*.85,sz*d*.345),at(.12,h*.45,.11),at(-sz*1.03,0,0))
		for zz in [-1,1]:
			box(wood,pos+at(0,.74,zz*d*.506),at(w+.19,.114,.11))
			box(wood,pos+at(zz*w*.506,.74,0),at(.12,.11,d))
			box(wood,pos+at(zz*w*.503,h*.52,0),at(.21,h*.94,.16))
			for n in 6:
				box(wood,pos+at((n-2.5)*w*.17,h-.27,zz*(d*.5+.19)),at(.13,.59,.13),at(.63*zz,0,0))
		for k in [-1,1]:
			var face=pos+at(0,0,k*(d*.5+.07))
			box(wood,face+at(0,1.12,0),at(1.17,2.24,.16))
			put("oval",wood,face+at(0,2.22,0),at(1.16,1.03,.18))
			box(tiles,face+at(0,2.97,.27*k),at(2.5,.14,1.19),at(.33*k,0,0))
			for u in [-1,1]:
				var v=face+at(u*w*.32,h*.66,0)
				box(wood,v,at(.84,1.16,.22))
				box("f3bb73",v+at(0,0,.13*k),at(.56,.92,.06))
				box(wood,v+at(0,0,.179*k),at(.08,1.01,.04))
				var a=pos+at((w*.5+.07)*u,h*.58,d*.28*k)
				box(wood,a,at(.15,1.43,.92))
				box("e4b16d",a+at(.09*u,0,0),at(.11,1.17,.66))
				box(wood,a+at(.16*u,0,0),at(.04,1.2,.10))
		match district:
			0:
				put("tent",roof,pos+at(0,h+.75,0),at(w*1.54,1.56,d*1.5))
				put("cone",tiles,pos+at(0,h+1.86,0),at(.36,1.17,.36))
			1:
				for s in [-1,1]:
					box(tiles,pos+at(s*w*.267,h+.77,0),at(w*.71,.34,d+.98),at(0,0,-s*.55))
				box(wood,pos+at(.16*w,h+1.17,.23*d),at(.61,2.87,.69))
			2:
				put("oval",roof,pos+at(0,h,0),at(w*.91,w*.88,d*.91))
				put("cone","f5c36e",pos+at(0,h+w*.48,0),at(.43,1.33,.43))
			3:
				box(roof,pos+at(0,h+.4,0),at(w+.14,.63,d+.14))
				for s in [-1,1]:
					for i in 4:
						box(plaster,pos+at((i-1.5)*w*.25,h+.87,s*(d*.5-.26)),at(w*.14,.83,.54))
	for i in 4:
		var pt=at(Rules.GATES[i].x,0,Rules.GATES[i].y)
		var normal=pt.normalized()
		var across=normal.cross(Vector3.UP)
		var a=atan2(normal.x,normal.z)
		for side in [-1,1]:
			var base=pt+across*2.7*side
			put("cyl",wall,base+at(0,2.45,0),at(1.14,4.9,1.14))
			put("cone",roof,base+at(0,5.36,0),at(1.73,1.28,1.73))
			put("oval","f3c267",base+at(0,6.08,0),at(.42,.45,.42))
		box(tiles,pt+at(0,4.58,0),at(5.47,.84,.86),at(0,a,0))
		box("efc074",pt+at(0,4.58,0)-normal*.47,at(.86,.86,.12),at(0,a,PI*.25))
		put("ring","f6cd68",pt+at(0,.068,0),at(4.55,1.5,4.55))

func guild_door():
	var door=Rules.Valley.DOOR
	var p=at(door.x,0,door.y)
	var gold="e7b866"
	var wood="502c28"
	var teal="205a58" if zone==0 else "99442b"
	box(wood,p+at(0,1.66,-1.62),at(4.6,3.34,2.57))
	box(teal,p+at(0,1.39,-.27),at(2.45,2.78,.18))
	put("tent",teal,p+at(0,3.83,-1.66),at(7.69,1.4,5.24))
	put("cone",gold,p+at(0,4.94,-1.66),at(.42,1.29,.46))
	box(gold,p+at(0,1.38,-.157),at(.086,2.76,.095))
	for s in [-1,1]:
		box(gold,p+at(s*1.27,1.43,-.14),at(.15,2.91,.14))
		model.part(self,"oval","f9ac62",p+at(1.78*s,1.88,.05),at(.49,.84,.49),Vector3.ZERO,true)
		for h in [1.49,2.23]: put("cyl",wood,p+at(1.78*s,h,.05),at(.46,.09,.48))
	model.part(self,"ring","f8c474",p+at(0,.062,.71),at(2.76,1.09,2.76),Vector3.ZERO,true)
	box(gold,p+at(0,2.81,-.024),at(2.91,.21,.22))
	box(gold,p+at(0,2.94,.098),at(.66,.66,.16),at(0,0,PI/4))
