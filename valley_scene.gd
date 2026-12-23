extends "res://scenery.gd"
## The walking route, chamber and interiors are built from shared static batches.
## Water, treasure, furnace and motes animate independently of the simulation.
const V=preload("res://valley.gd")
var place=0
var fx
var lid
var core
var opened=false
var fires=[]
var lamp
var elapsed=0.0
var crystal_shader=Shader.new()
var crystal_mat={}

func explore(where,z,models,magic,owned):
	zone=z
	place=where
	model=models
	fx=magic
	r=0
	district=0
	rng.seed=1287+where*73
	ground=Color("559059")
	haze=Color("a0cadd")
	sky_and_sun()
	weather()
	particles.gravity=Vector3(.07,.17,-.02)
	particles.direction=Vector3(.26,1.,-.18)
	particles.scale_amount_min=.015
	particles.scale_amount_max=.048
	particles.emission_box_extents=Vector3(11,4,13)
	var e=env.environment
	if place==V.WOODS:
		e.ambient_light_color=Color("b5d4ff")
		e.ambient_light_energy=.6
		sun.rotation_degrees=Vector3(-39,-32,0)
		sun.light_color=Color("ffdfaa")
		sun.light_energy=.86
		e.fog_density=.009
		particles.material_override=model.mat("ffed7d",true)
		glen()
	elif place==V.CAVE:
		e.ambient_light_color=Color("7386d4")
		e.ambient_light_energy=.48
		e.fog_light_color=Color("42417f")
		e.fog_light_energy=.73
		e.fog_density=.028
		sun.rotation_degrees=Vector3(-52,64,0)
		sun.light_color=Color("77c6ff")
		sun.light_energy=.45
		particles.material_override=model.mat("8bf6ff",true)
		cavern(owned)
	else:
		e.ambient_light_color=Color("f7caad")
		e.ambient_light_energy=.48
		e.fog_light_color=Color("be773c")
		e.fog_density=.006
		sun.rotation_degrees=Vector3(-34,-32,0)
		sun.light_color=Color("ffdd96")
		sun.light_energy=.59
		particles.material_override=model.mat("ffdb7c",true)
		interior()
	model.flush(self)

func _process(delta):
	elapsed+=delta
	if core and lid:
		lid.rotation.x=lerpf(lid.rotation.x,-1.21 if opened else 0.,1.-exp(-6.*delta))
		core.visible=not opened
		core.rotation.y=elapsed*1.82
		core.position.y=1.48+.12*sin(elapsed*2.8)
	if lamp: lamp.light_energy=2.45+.16*cos(4.*elapsed)+.08*sin(13.*elapsed)
	for i in fires.size():
		fires[i].scale.y=.68+.35*sin(elapsed*6.5+i*1.78)+.2*sin(elapsed*15.1+i)

func light_at(p,hue,reach):
	lamp=OmniLight3D.new()
	lamp.light_color=Color(hue)
	lamp.omni_range=reach
	lamp.omni_attenuation=1.
	lamp.position=p
	add_child(lamp)

func plane_surface(width,depth,y,code):
	var mesh=PlaneMesh.new()
	mesh.size=Vector2(width,depth)
	var floor_node=MeshInstance3D.new()
	floor_node.mesh=mesh
	floor_node.position.y=y
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=code
	floor_node.material_override=mat
	floor_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_node)
	return floor_node

func forest_floor():
	plane_surface(142,142,-.035,"""shader_type spatial;
varying vec2 v;
float h(vec2 p){return fract(sin(dot(p,vec2(71.3,93.9)))*4375.4);}
float grain(vec2 p){
 vec2 a=floor(p);vec2 b=fract(p);b=b*b*(3.-2.*b);
 return mix(mix(h(a),h(a+vec2(1,0)),b.x),mix(h(a+vec2(0,1)),h(a+1.),b.x),b.y);
}
void vertex(){v=VERTEX.xz;}
void fragment(){
 float n=grain(v*.49)*.52+grain(v*2.)*.24+grain(v*7.)*.15+grain(v*31.)*.09;
 float a=abs(v.y);
 float track=min(abs(v.x+.32*sin(v.y*.55)),length(vec2(v.x+clamp((28.-a)*1.05,0.,15.),max(a-29.,0.)))+.68);
 float mask=smoothstep(1.05,2.54,track+(n-.5)*2.6);
 vec3 road=mix(vec3(.27,.154,.08),vec3(.83,.65,.35),n);
 vec3 grass=mix(vec3(.025,.12,.106),vec3(.35,.53,.068),smoothstep(.24,.77,n));
 vec3 soil=mix(road,grass,mask);
 float dapple=grain(v*.29+vec2(sin(TIME*.4)*.08,0.))*.6+grain(v*1.4)*.4;
 soil*=.68+.42*smoothstep(.35,.70,dapple);
 ALBEDO=mix(soil,vec3(.11,.175,.16),1.-smoothstep(6.1,6.85,a));
 ROUGHNESS=.89;
}""")
	plane_surface(105.,12.29,-.009,"""shader_type spatial;
varying vec2 pos;
void vertex(){pos=VERTEX.xz;}
void fragment(){
 vec2 p=pos*vec2(.93,3.);
 float t=TIME*.84;
 float a=sin(p.x*2.+p.y*2.+t+sin(p.x*.93+t)*2.)+.57*sin(p.y*5.5-p.x+t*2.);
 float b=sin(p.x*.96+p.y*4.2+sin(p.x*2.1-t)*1.68+t);
 float caustic=smoothstep(1.53,2.36,a+b);
 float foam=smoothstep(5.68,6.2,abs(pos.y)+.16*b);
 float rim=smoothstep(.87,.999,b)*smoothstep(.37,1.,a);
 vec3 tint=mix(vec3(.021,.19,.29),vec3(.048,.54,.46),abs(pos.y)/6.2+.095*a);
 ALBEDO=tint; EMISSION=.38*caustic*vec3(.38,.87,.92)+vec3(.68,.97,.93)*(.46*rim+.64*foam);
 NORMAL=normalize(NORMAL+vec3(.07*a,.022*b,.065*b));
 ROUGHNESS=.22;SPECULAR=.46;
}""")

func glen():
	forest_floor()
	for s in [-1,1]:
		for j in 56:
			var angle=randf2(0,6.)
			var x=randf2(-45,45)
			var z=randf2(24,54)*s
			if j%2:
				x=randf2(32.,52.)*s
				z=randf2(-55.,55.)
			if absf(x)<19. and absf(z)<38.: z=s*randf2(39.,54.)
			var h=randf2(15,44)
			put("gem",tint(Color("547a87")),at(x,0,z*1.54),at(19.,h,23.),at(.13,angle,.15))
			if h>30: put("gem","cbe5df",at(x,3.9,z*1.54),at(12.8,h*.81,15.7),at(.13,angle,.15))
		for j in 68:
			var x=randf2(-38.,38.)
			var z=s*randf2(7.8,46.)
			if j<26: x=randf2(18.,33.)*(-1 if j%2 else 1)
			if absf(x)<5.4 or absf(x+clampf((28.-absf(z))*1.05,0.,15.))<4.2: continue
			if absf(x+15.)<6.6 and absf(z)<19.: continue
			wood(at(x,0,z),randf2(4.8,11.7),j)
		for j in 60:
			var u=randf2(-34,34)
			if absf(u)<3.55: continue
			var w=randf2(.56,2.15)
			put("gem",tint(Color("697376")),at(u,0,s*randf2(5.59,6.85)),at(w*1.58,w*.8,w),at(.1,randf2(-3.,3.),.34))
		for x in [-3.98,3.98]:
			for d in [13.,20.,30.]:
				post(at(x,0,d*s),1.96)
		arch(at(0,0,37*s),false)
		cave_mouth(s)
		for j in 270:
			var x=randf2(-23.,23.)
			var z=s*randf2(6.4,38.)
			if absf(x)<2.1 or absf(x+clampf((28.-absf(z))*1.05,0.,15.))<1.34: continue
			var c=tint(Color(["4e963e","b4c649","218465","90b949"][j%4]))
			var flower=["fbac6f","fff6d1","a396e9","ffbada"][j%4]
			for n in 5:
				var q=at(x+randf2(-.59,.59),0,z+randf2(-.54,.54))
				var h=randf2(.29,.72)
				put("grass",c,q+at(0,h*.34,0),at(.145,h,.17),at(.13,randf2(-3.,3.),randf2(-.56,.56)))
				if n<2: put("gem",flower,q+at(0,.72*h,0),at(.16,.11,.15))
		for i in 65:
			var p=at(randf2(-2,2),-.021,(7+i*.42)*s)
			put("gem",tint(Color("cfb288")),p,at(.36,.045,.23))
		cascade(s)
	long_bridge()

func wood(p,h,j):
	var angle=randf2(0,TAU)
	put("coat","563936",p+at(0,h*.36,0),at(h*.092,h*.79,h*.092),at(.025,angle,.04))
	var c=Color(["489669","28775c","96b64f","de8369","e59399","498e56","277e71","b9b640"][j%8])
	if j%5==0:
		for k in 4:
			var w=h*(.64-.095*k)
			put("cone",tint(Color("337860")).lightened(.04*k),p+at(0,h*(.45+.16*k),0),at(w,h*.49,w))
		return
	for k in 5:
		var a=angle+2.4*k
		var branch=at(sin(a),0,cos(a))
		put("coat","654139",p+branch*h*.106+at(0,h*.587,0),at(.27,h*.425,.27),at(.63*cos(a),0,-.63*sin(a)))
		var center=p+branch*h*.218+at(0,h*(.76+k*.045),0)
		var radius=h*randf2(.36,.59)
		put("gem",tint(c),center,at(radius,radius*.71,radius),at(.24,a,.16))
		put("gem",tint(c.lightened(.16)),center+at(.3,.206*radius,0),at(radius*.84,radius*.42,radius*.9),at(.12,a,.16))

func post(base,h):
	put("cyl","5d3525",base+at(0,h*.5,0),at(.28,h,.28))
	for v in [.1,h-.09,h+.44]: put("cyl","e9ad58",base+at(0,v,0),at(.45,.117,.45))
	model.part(self,"coat","ffdc86",base+at(0,h+.18,0),at(.37,.47,.37),Vector3.ZERO,true)
	put("cone","254854",base+at(0,h+.63,0),at(.79,.44,.79))
	fx.glow(self,base+at(0,h+.21,0),1.68,"ffaf49",.65)

func arch(pt,underground):
	var dark="383457" if underground else "4c3235"
	var edge="90edff" if underground else "f0b66b"
	for s in [-1,1]:
		var p=pt+at(3.22*s,0,0)
		put("cyl",dark,p+at(0,2.78,0),at(.67,5.56,.67))
		for h in [.26,.73,3.6,4.77,5.32]:
			put("cyl",edge,p+at(0,h,0),at(.89,.16,.89))
		box("d78246" if not underground else "453ba1",p+at(.52*s,3.39,0),at(.91,2.74,.094))
		box(edge,p+at(.52*s,3.4,0),at(.42,.42,.13),at(0,0,PI*.25))
		box(dark,p+at(.64*s,5.13,0),at(2.49,.39,1.56),at(0,0,s*.23))
	box(dark,pt+at(0,4.27,0),at(9.1,.32,.68))
	box("27605f" if not underground else "2d3464",pt+at(0,5.18,0),at(7.1,.57,1.62))
	box(edge,pt+at(0,4.82,0),at(7.19,.11,1.65))
	box(edge,pt+at(0,4.73,0),at(.85,.85,.81),at(0,0,PI*.25))

func long_bridge():
	for j in 36:
		var p=at(0,.014,(j-17.5)*.37)
		box(["ae6c40","965335","8b4e34","b77849"][j%4],p,at(6.1,.086,.356))
		for s in [-1,1]: put("cyl","583728",p+at(s*2.37,.05,0),at(.082,.02,.082))
	for s in [-1,1]:
		for z in [-6.34,-3.17,0.,3.17,6.34]:
			post(at(2.87*s,0,z),1.07 if absf(z)<6. else 1.6)
		for y in [.21,.9]:
			box("882f2d",at(2.87*s,y,0),at(.19,.21,13.09))
			box("ffbd59",at(2.87*s,y+.11,0),at(.213,.044,13.19))
		for j in 26:
			box("a5392e",at(2.87*s,.56,(j-12.5)*.49),at(.127,.69,.104),at((.48 if j%2 else -.48),0,0))
	for s in [-1,1]: arch(at(0,0,s*7.4),false)

func cascade(s):
	var x=27*s
	for i in 13:
		var z=randf2(-11.,11.)
		put("gem","475869",at(x+s*randf2(.4,5.),0,z),at(9,randf2(12,31),7),at(.18,.18,.15))
	var falls=plane_surface(9.,11.,5.38,"""shader_type spatial;
render_mode cull_disabled;
void fragment(){
 float w=sin(UV.x*86. + sin(UV.x*124.+TIME*.4)+UV.y*2.);
 float glint=sin(UV.y*76.-TIME*9.+sin(UV.x*12.)*3.+w);
 float col=.42+.22*w+.08*glint+.45*smoothstep(.84,.99,UV.y);
 ALBEDO=mix(vec3(.07,.38,.52),vec3(.74,1.,.96),col);
 EMISSION=vec3(.12,.34,.52)*col;
}""")
	falls.rotation=at(PI/2.,PI/2.*s,0)
	falls.position.x=x-s*4.67
	for i in 16: put("gem","b2e8ec",at(x-s*5.4,.04,randf2(-4.7,4.7)),at(1.5,randf2(.4,1.7),1.82))

func cave_mouth(s):
	var pt=at(V.MOUTH_X,0,10.3*s)
	put("gem","263349",pt-at(0,0,3*s),at(13,12,9))
	put("oval","15132e",pt,at(6.31,8.71,2.5))
	for j in 13:
		var a=PI*j/12
		var p=pt+at(3.89*cos(a),4.6*sin(a),.11*s)
		put("gem",tint(Color("636582")),p,at(2.5,3.4,2.77),at(.0,0,a-PI/2))
		if j%3==0: jewel(p+at(0,-.15,1.5*s),.49,a-.5*PI,j)
	model.part(self,"ring","7febf5",pt+at(0,.09,s*1.9),at(3.23,.65,3.23),Vector3.ZERO,true)
	fx.glow(self,pt+at(0,1.78,1.55*s),5.67,"5a54ff",.61)

func jewel(p,h,angle,index):
	if crystal_mat.is_empty():
		crystal_shader.code="""shader_type spatial;
render_mode unshaded;
uniform vec3 hue : source_color;
varying float height;
void vertex(){height=VERTEX.y+.5;}
void fragment(){
 float f=pow(1.-max(0.,dot(VIEW,NORMAL)),1.5);
 float pulse=.86+.14*sin(TIME*1.6+height*5.);
 float edge=pow(max(0.,dot(NORMAL,normalize(vec3(.72,.51,.24)))),3.);
 ALBEDO=hue*(.22+.45*height+.27*f+edge)*pulse+vec3(.52,.91,1.)*pow(height,5.)+.18*f;
}"""
		for color in ["43b7ff","5ef1e7","9e78ff"]:
			var mat=ShaderMaterial.new()
			mat.shader=crystal_shader
			mat.set_shader_parameter("hue",Color(color))
			crystal_mat[crystal_mat.size()]=mat
	var node=model.part(self,"gem","ffffff",p,at(h*.32,h,h*.32),at(.1+.073*(index%4),index*.12,angle))
	node.material_override=crystal_mat[index%3]
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func cavern(owned):
	light_at(at(3.25,3.28,1.5),"39eaf5",11.)
	box("1e2039",at(0,12,0),at(34,4,70))
	plane_surface(39,66,-.027,"""shader_type spatial;
varying vec2 loc;
void vertex(){loc=VERTEX.xz;}
void fragment(){
 vec2 p=loc*vec2(.66,1.);
 p.x+=.5*floor(p.y);
 float t=fract(sin(dot(floor(p),vec2(43.92,17.42)))*4289.);
 vec2 edge=abs(fract(p)-.5);
 float grout=smoothstep(.446,.5,max(edge.x,edge.y));
 float ring=length(loc-vec2(4.,0.));
 float pulse=.28+.16*sin(ring*4.-TIME*2.);
 ALBEDO=mix(vec3(.09,.13,.24),vec3(.22,.26,.39),t)*(.94-.7*grout);
 EMISSION=vec3(.05,.58,.74)*grout*pulse*(1.-smoothstep(2.,8.,ring));
 ROUGHNESS=.42;
}""")
	for s in [-1,1]:
		var gate=at(0,0,s*16.8)
		arch(gate,true)
		box("121335",gate+at(0,5,2*s),at(34.,12.,2.8))
		model.part(self,"oval","6c50c7",gate+at(0,0,.64*s),at(5.37,8.2,1.1),Vector3.ZERO,true)
		fx.glow(self,gate+at(0,1.02,-.088*s),6.24,"836aff",.66)
		fx.glow(self,gate+at(0,1.12,-.1*s),4.47,"e9faff",.78)
		for j in 26:
			var z=(j-12.5)*1.53
			var x=s*(10.6 if absf(z)<13. else 7.7)
			var h=randf2(9.,16.)
			var a=randf2(-.2,.2)
			put("gem",tint(Color("414475")),at(x,4.,z),at(6.18,h,randf2(6.1,9.8)),at(a,randf2(-.5,.5),-a))
			put("gem","3e3962",at(x*.72,10.8,z),at(9.,8.,8.),at(.452,a,.24))
			put("cone","484777",at(randf2(-7.,7.),8.9,z),at(1.44,randf2(2.4,6.),1.44),at(PI,.1,.1))
			if j%3==0:
				var c=at(x-s*2.55,0,z)
				for i in 4:
					jewel(c+at(randf2(-.66,.66),.68,randf2(-.69,.72)),randf2(1.9,4.74),s*(.24*i-.17),i+j)
				fx.glow(self,c+at(-.92*s,1.71,0),6.1,"305cfd" if j%2 else "18bcff",.6)
			for k in 5:
				var stone=at(x-s*2.4,.15,z+randf2(-1.,1.))
				put("gem",tint(Color("525680")),stone,at(1.6,randf2(.67,2.6),2.6),at(.26,.48,.26))
		for j in 72:
			var x=randf2(-6.3,6.3)
			var z=randf2(.4,14.)*s
			put("gem","4e6191",at(x,-.003,z),at(.25,.053,.192))
		for j in 5:
			var pos=at(-2.5,.045,(2.5+j*2.12)*s)
			model.part(self,"box","7bc8ec",pos,at(.22,.043,.22),at(0,.78,0),true)
	for j in [-1,1]:
		for i in range(5):
			jewel(at(5.79+.47*i,.55,j*(1.52+.18*i)),1.34+i*.83,-j*.13*i,i)
	var pt=at(V.CHEST.x,0,V.CHEST.y)
	put("cyl","584571",pt,at(3.86,.19,3.86))
	put("ring","f7b352",pt+at(0,.14,0),at(3.31,.91,3.31))
	fx.disc(self,pt+at(0,.152,0),3.34,"72f9ff")
	box("652828",pt+at(0,.53,0),at(1.99,.78,1.16))
	lid=model.group(self,pt+at(0,.88,-.57))
	model.part(lid,"box","873b32",at(0,.176,.57),at(2.06,.38,1.19))
	for side in [-1,1]:
		for i in [-.78,0,.78]:
			box("f9bc58",pt+at(i,.54,.582*side),at(.121,.8,.067))
			model.part(lid,"box","ffbf55",at(i,.181,.57),at(.143,.41,1.25))
		box("ffd986",pt+at(0,.76,.64*side),at(.33,.33,.13),at(0,0,PI/4))
		for y in [.24,.87]: box("f0b559",pt+at(0,y,.59*side),at(2.06,.088,.087))
	core=model.group(self,pt+at(0,1.55,0))
	model.part(core,"gem","76fff6",Vector3.ZERO,at(.34,.68,.34),Vector3.ZERO,true)
	fx.glow(core,Vector3.ZERO,2.88,"14edff",.9)
	model.part(core,"ring","ffd588",Vector3.ZERO,at(.94,.48,.93),at(.64,0,.15),true)
	opened=owned
	if owned: lid.rotation.x=-1.21

func set_open(owned):
	if not lid or opened or not owned: return
	opened=true
	fx.impact(at(V.CHEST.x,1.3,0),Color("ffca6a"),3.9,7)

func hearth(pt):
	for side in [-1,1]:
		for i in 7:
			box("51444f",pt+at(1.14*side,i*.47+.25,0),at(.47,.44,1.95))
	box("372635",pt+at(0,3.24,0),at(2.99,.31,2.1))
	put("coat","633c2e",pt+at(0,4.8,0),at(2.86,2.8,2.03))
	put("cyl","702f1c",pt+at(0,.29,0),at(2.5,.48,2.38))
	for j in 10:
		var p=pt+at(randf2(-.8,.8),.81,randf2(.17,.84))
		var fire=model.part(self,"cone",["ffe291","ffac33","ff6432"][j%3],p,at(.38,1.3,.45),at(.24,.04,randf2(-.48,.48)),true)
		fires.append(fire)
	fx.glow(self,pt+at(0,1,1.1),4.96,"ff6221",.96)
	light_at(pt+at(0,1.85,1.84),"ff8c34",9.7)

func fabric(pt,hue):
	box("9a602e",pt+at(0,2.14,0),at(2.23,.134,.22))
	box(hue,pt,at(1.86,4.2,.068))
	for s in [-1,1]:
		box("f1b356",pt+at(.834*s,0,.061),at(.065,4.2,.06))
		box("f1b356",pt+at(.66*s,.15,.095),at(.07,1.,.06),at(0,0,-s*.62))
	box("fbcd6a",pt+at(0,.35,.095),at(.79,.79,.084),at(0,0,PI*.25))
	box(hue,pt+at(0,.35,.15),at(.57,.57,.08),at(0,0,PI*.25))
	put("ring","ffcf81",pt+at(0,.35,.22),at(.56,.79,.56),at(PI*.5,0,0))
	for k in range(4): box("ffcb7f",pt+at(0,-1.06-.28*k,.119),at(.136,.136,.082),at(0,0,PI*.25))

func interior():
	var smith=place==V.SMITHY
	var banner="962f28" if smith else "106568"
	var wood_tone=Color("814630")
	for j in 40:
		var y=(j-19.5)*.5
		box(tint(Color("874c36")),at(0,-.096,y),at(18,.181,.487))
	for s in [-1,1]:
		box("a06843",at(8.1*s,3.5,0),at(.42,8.6,19))
		box("c28760",at(0,3.5,9.45*s),at(16.7,8.6,.5))
		for j in 5:
			var z=-8+j*4.
			box("462a24",at(s*6.26,3.4,z),at(.65,7.8,.69))
			for y in [.29,1.18,5.,5.5]:
				box("ce9049",at(s*6.26,y,z),at(.85,.16,.9))
			if s>0: box("4c3026",at(0,6.03,z),at(16,.54,.56))
			if j<4:
				var a=at(7.82*s,3.14,z+1.97)
				model.part(self,"box","ffce81" if smith else "ffebaa",a,at(.15,3.5,2.55),Vector3.ZERO,true)
				for v in [-1.28,0,1.28]:
					box("553322",a-at(.12*s,0,v),at(.18,3.71,.14))
					box("553322",a-at(.12*s,v,0),at(.18,.123,2.65))
				fx.glow(self,a-at(.26*s,0,0),4.3,"ffcc68",.25)
	box("482829",at(0,7.7,0),at(19,.53,21))
	for x in [-6.3,-2.55,2.55,6.3]:
		box("4f2b24",at(x,3.24,-8.91),at(.45,7.28,.52))
	for s in [-1,1]:
		fabric(at(s*4.32,3.41,-8.78),banner)
		var p=at(s*3.57,3.7,-3.8)
		put("cyl","422629",p+at(0,1.56,0),at(.048,3.21,.048))
		model.part(self,"coat","ffdb85",p,at(.62,.97,.62),Vector3.ZERO,true)
		fx.glow(self,p,3.45,"ff9e42",.71)
		for v in [-.48,.45]: put("cyl","602d24",p+at(0,v,0),at(.76,.11,.76))
		for k in 5:
			box("61301e",at(s*6.47,.4+k*.79,-5.85),at(1.66,.12,4.3))
			for n in 11:
				box(tint(Color(["754034","b2863f","2e554e","ae3934"][n%4])),at(s*6.32,.79+k*.79,-7.59+.35*n),at(1.06,randf2(.55,.75),.31))
		box("f1bc61",at(1.69*s,.032,3.23),at(.069,.018,9.73))
	box(banner,at(0,.001,3.23),at(3.58,.048,9.8))
	for j in 7: box("f8be67",at(0,.043,1.23+j*.843),at(.32,.018,.32),at(0,.77,0))
	for i in 5:
		box(tint(wood_tone),at(0,.17+.19*i,-1.82),at(4.93,.185,.83))
	box("503031",at(0,1.09,-1.83),at(5.24,.18,1.05))
	box("e9b155",at(0,1.04,-1.3),at(5.14,.06,.04))
	for x in [-2.,-1.05,0.,1.05,2.]: box("db9b42",at(x,.62,-1.382),at(.16,.8,.067))
	if smith:
		hearth(at(-3.7,0,-5.5))
		for x in [1.,3.34]:
			var a=at(x,0,-5.7)
			put("coat","673c26",a+at(0,.64,0),at(1.26,1.28,1.33))
			put("chest","312b39",a+at(0,1.52,0),at(.97,.51,.98))
			box("655e6a",a+at(0,1.89,0),at(1.91,.39,.83))
		for j in 10:
			box("b6b8bc",at(1.45+.13*(j%3),1.21+.098*j,-1.81),at(.67,.092,.35))
		for i in 4: jewel(at(-.74+.21*i,1.42,-1.84),.61+.1*i,i*.27,i)
	else:
		fabric(at(0,3.16,-8.72),banner)
		fx.disc(self,at(0,.11,-5.61),5.36,"f8d67c")
		light_at(at(0,3.45,-3.9),"ffd997",11.)
		for i in 9:
			var p=at(-3.9+(i%3)*3.94,5.41-(i/3)*.7,-7.64)
			model.part(self,"gem","ffd364",p,at(.13,.27,.13),Vector3.ZERO,true)
			fx.glow(self,p,.94,"ffae37",.56)
		for j in 5:
			box(["704638","285c55"][j%2],at(1.37+.15*sin(j),1.247+j*.134,-1.85),at(.67,.13,.61),at(0,.13*j,0))
		box("f6d696",at(-1.1,1.191,-1.75),at(1.15,.028,.55),at(0,.13,0))
	model.part(self,"ring","ffd585",at(0,.076,7.7),at(3.92,1.1,3.92),Vector3.ZERO,true)
