extends Node3D
## Procedural geometry and shaders in world space. The host supplies the event times.
const Rule=preload("res://simulation.gd")
var model
var disk_shader=Shader.new()
var glow_shader=Shader.new()
var portal_shader=Shader.new()
var plane=QuadMesh.new()
var gate
var gate_radius=.001
var gate_goal=0.
var omen
var light
var last_strike=-1
var last_wave=-1
var old_blast=0.
var age=0.
var debris=[]
var tiny=false
var rng=RandomNumberGenerator.new()
var visual_slow=0.0
const SUMMON=Vector3(0,4.45,-23.8)

func setup(factory):
	model=factory
	rng.seed=7395
	tiny=OS.has_feature("mobile")
	disk_shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform vec4 tint : source_color;
uniform float mark=0.;
uniform float counter=0.;
uniform float intensity=1.;
float line(float x,float d){return 1.-smoothstep(d,d+max(.003,fwidth(x)),abs(x));}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float a=atan(p.y,p.x);
	float turns=a+TIME*(.57-.4*mark);
	float star=abs(cos(turns*2.));
	float orbit=abs(sin(8.*turns));
	float cut=abs(sin(12.*turns));
	float rune=line(r-.907,.009)+line(r-.855,.004);
	rune+=line(r-.655,.005)+line(r-(.686+.113*orbit),.009);
	rune+=line(r-.814,.018)*smoothstep(.86,.96,cut);
	rune+=line(r-(.363+.243*star),.011)+line(r-.269,.006);
	float small=abs(sin(a*36.-TIME*4.));
	rune+=line(r-.933,.012)*smoothstep(.8,.9,small);
	float edge=exp(-abs(r-.88)*19.)*.39;
	float warn=mark*(line(r-(.94-.88*counter),.014)+.34+.19*counter);
	float v=rune+edge+warn;
	float opacity=clamp(v,0.,1.)*intensity*(1.-smoothstep(.95,1.,r));
	ALBEDO=mix(tint.rgb,vec3(1.),clamp(rune*.45,0.,.88));
	ALPHA=opacity;
}"""
	glow_shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform vec3 hue : source_color;
uniform float brightness=1.;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float g=max(0.,1.-length(p));
	ALBEDO=hue;
	ALPHA=g*g*brightness;
}"""
	portal_shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float a=atan(p.y,p.x);
	float swirl=a*5.+5.8*r+TIME*2.1;
	float ed=.689+.024*sin(swirl)+.012*sin(17.*a-3.5*TIME)+.013*sin(28.*a+TIME);
	float d=abs(r-ed);
	float m=sin(34.*r+2.*cos(swirl)-5.*TIME)*.5+.5;
	float hot=exp(-d*24.);
	float v=sin(12.*a-5.*r-3.4*TIME)*.5+.5;
	vec3 ink=mix(vec3(.023,.007,.065),vec3(.24,.057,.56),m*r*r*1.47);
	ink+=vec3(.66,.23,1.)*(hot+smoothstep(.16,.86,r)*v*.63);
	ink+=vec3(.76,.89,1.)*exp(-d*113.);
	float arc=(1.-smoothstep(.001,.009,abs(r-.822)))*smoothstep(.02,.15,cos(6.*a+TIME));
	arc+=(1.-smoothstep(.001,.006,abs(r-.864)))*smoothstep(.16,.23,sin(3.*a-1.4*TIME));
	arc+=step(.78,cos(39.*a-TIME*1.4))*(1.-smoothstep(.002,.021,abs(r-.799)));
	ALBEDO=ink+vec3(.72,.67,.94)*arc;
	ALPHA=clamp(1.-smoothstep(ed,ed+.21,r)+arc,0.,1.);
}"""
	gate=model.group(self,SUMMON)
	gate.visible=false
	var sky_surface=sheet(gate,portal_shader,Vector3.ZERO,15.4)
	sky_surface.scale.x*=.72
	var ring=model.part(gate,"ring","ba8efe",Vector3.ZERO,Vector3(8.75,.3,12.06),Vector3(PI/2.,0,0),true)
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 22:
		var rock=model.part(gate,"gem","4b2465",Vector3.ZERO,Vector3.ONE*rng.randf_range(.28,.82))
		debris.append(rock)
		rock.scale.y*=1.72
		model.part(rock,"gem","cf8cff",Vector3(0,.18,.16),Vector3(.108,.73,.72),Vector3(.0,.1,-.08),true)
	light=OmniLight3D.new()
	gate.add_child(light)
	light.position=Vector3(0,-1.7,2.)
	light.light_color=Color("a467ff")
	light.omni_range=21
	light.shadow_enabled=false
	omen=disc(self,Vector3(0,.134,0),Rule.Battle.RADIUS*2./.915,Color("ff1b32"),true)
	omen.visible=false

func sheet(parent,shader,pos,diameter):
	var n=MeshInstance3D.new()
	n.mesh=plane
	var m=ShaderMaterial.new()
	m.shader=shader
	n.material_override=m
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	n.position=pos
	n.scale=Vector3.ONE*diameter
	return n

func glow(parent,pos,diameter,hue,intensity=.9):
	var n=sheet(parent,glow_shader,pos,diameter)
	n.material_override.set_shader_parameter("hue",Color(hue))
	n.material_override.set_shader_parameter("brightness",intensity)
	return n

func disc(parent,pos,diameter,hue,warning=false):
	var n=sheet(parent,disk_shader,pos,diameter)
	n.rotation.x=-PI*.5
	n.material_override.set_shader_parameter("tint",Color(hue))
	n.material_override.set_shader_parameter("mark",1. if warning else 0.)
	return n

func update_event(data,zone):
	var present=data.zone==zone
	var fighting=present and data.phase in ["warning","rest","assault"]
	gate_goal=1.0 if fighting else 0.
	omen.visible=present and data.fuse>0.
	if omen.visible:
		omen.position=Vector3(data.marker.x,.13,data.marker.y)
		omen.material_override.set_shader_parameter("counter",1.-data.fuse/Rule.Battle.FUSE)
	if present and data.shock>0. and data.attack_id!=last_strike:
		last_strike=data.attack_id
		impact(Vector3(data.marker.x,.11,data.marker.y),Color("ff3655"),8.2,1)
	if fighting and data.wave!=last_wave:
		last_wave=data.wave
		if data.wave>0: impact(Vector3(0,.15,-20.8),Color("bc65ff"),10.,1)
	if present and data.phase=="won" and last_wave!=-2:
		last_wave=-2
		impact(Vector3(0,.14,-2.3),Color("ffda6d"),11.,7)

func _process(dt):
	age+=dt
	var was=gate_radius
	gate_radius=move_toward(gate_radius,gate_goal,dt*.92)
	gate.visible=gate_radius>.004
	if not gate.visible: return
	if was!=gate_radius: gate.scale=Vector3.ONE*maxf(.001,smoothstep(0.,1.,gate_radius))
	light.light_energy=.6+.13*sin(age*6.)
	for i in debris.size():
		var p=debris[i]
		p.visible=not tiny or i<10
		if not p.visible: continue
		var a=float(i)*2.4+age*(.12+.03*(i%4))
		var r=1.+(i%4)*.075+.02*sin(age*3.4+i)
		p.position=Vector3(4.85*cos(a)*r,6.36*sin(a)*r,1.17+sin(a*3.7+i))
		p.rotation=Vector3(age*.72-2*i,age*.58,a-1.26)

func ray(root,start,end,width,hue):
	if start.distance_to(end)<.01: return
	var beam=model.part(root,"box",hue,(start+end)*.5,Vector3(width,width,start.distance_to(end)),Vector3.ZERO,true)
	var normal=Vector3.UP
	if absf(start.direction_to(end).dot(normal))>.99: normal=Vector3.LEFT
	beam.look_at(root.to_global(end),normal)
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t=beam.create_tween().set_parallel()
	t.tween_property(beam,"scale:x",.001,.29)
	t.tween_property(beam,"scale:y",.001,.29)

func fork(root,start,end,hue,seed_side:float):
	var at=start
	for i in range(1,10):
		var d=start.lerp(end,i/9.)
		if i!=9: d+=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.59,.64),rng.randf_range(-.31,.34))*seed_side
		ray(root,at,d,.074*seed_side,hue)
		ray(root,at,d,.035*seed_side,Color("fffaff"))
		at=d

func cast(origin,dest,school,signature):
	var root=model.group(self)
	var start=Vector3(origin.x,1.28,origin.y)
	var end=Vector3(dest.x,1.13,dest.y)
	var hue=Color(Rule.SPELL_COLORS[school])
	var t=root.create_tween().set_parallel()
	var seal=disc(root,Vector3(origin.x,.097,origin.y),1.06,hue)
	t.tween_property(seal,"scale",Vector3.ONE*3.8,.31).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_method(func(v): seal.material_override.set_shader_parameter("intensity",v),1.,0.,.45).set_delay(.38)
	var halo=glow(root,start,2.52,hue)
	t.tween_property(halo,"scale",Vector3.ONE*.02,.65)
	if start.distance_to(end)>.4:
		var bolt=glow(root,start,2.93,hue,1.47)
		t.tween_property(bolt,"position",end,.2)
		t.tween_property(bolt,"scale",Vector3.ONE*.01,.4).set_delay(.2)
		for k in 3:
			var pt=start.lerp(end,.33+.11*k)+Vector3((k-1)*.98,.71+sin(k*3.),.13)
			if school==2:
				fork(root,start,end,hue,1.14)
			else:
				ray(root,start,pt,.047,hue)
				ray(root,pt,end,.058,hue)
	impact(end-Vector3.UP*.93,hue,5.1 if signature else 3.51,school)
	t.chain().tween_callback(root.queue_free)

func impact(pos,hue,diam,school):
	var root=model.group(self,pos)
	var tiles=disc(root,Vector3.ZERO,diam*.35,hue)
	var t=root.create_tween().set_parallel()
	t.tween_property(tiles,"scale",Vector3.ONE*diam,.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_method(func(v): tiles.material_override.set_shader_parameter("intensity",v),1.,0.,.44).set_delay(.44)
	var glow1=glow(root,Vector3.UP*1.12,diam*1.55,hue,1.14)
	t.tween_property(glow1,"scale",Vector3.ONE*.03,.63).set_delay(.1)
	var mat=Color(hue).lerp(Color.WHITE,.42)
	for i in (10 if tiny else 16):
		var ca=i*2.399963
		var dir=Vector3(cos(ca),0,sin(ca))
		var h=rng.randf_range(.2,.56)*diam
		var is_shard=school in [1,4]
		var m=model.part(root,"gem" if not is_shard else "cone",mat if i%2 else hue,dir*.05,Vector3.ONE*.05,Vector3(.28*sin(ca),0,-.28*cos(ca)),true)
		var width=.42 if is_shard else .11
		var place=dir*rng.randf_range(.11,.43)*diam+Vector3.UP*(.18*h if is_shard else .39*h)
		t.tween_property(m,"position",place,rng.randf_range(.23,.58)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		t.tween_property(m,"scale",Vector3(width,h*(.86 if is_shard else .48),width),.24)
		t.tween_property(m,"scale",Vector3.ONE*.002,.35).set_delay(.35)
	if school==2:
		for k in 3: fork(root,Vector3(k-1.,7.2,.29*k),Vector3.ZERO,hue,1.)
	if school in [3,5,6]:
		for j in 3:
			var spiral=model.part(root,"ring",hue,Vector3.UP*.06,Vector3(1,.65,1),Vector3(.3*j-.31,0,.18*j),true)
			t.tween_property(spiral,"scale",Vector3(diam,.03,diam),.53)
			t.tween_property(spiral,"position:y",.22+j*.89,.49)
			t.tween_property(spiral,"scale",Vector3.ONE*.005,.24).set_delay(.53)
	t.chain().tween_callback(root.queue_free)

func absorb(pos,loc,k):
	var root=model.group(self)
	var hue=Color(Rule.SPELL_COLORS[Rule.Book.element(k)])
	var begin=Vector3(pos.x,1.,pos.y)
	var end=Vector3(loc.x,1.25,loc.y)
	var t=root.create_tween().set_parallel()
	for i in 6:
		var a=i*TAU/6.
		var mid=end.lerp(begin,.57)+Vector3(cos(a)*1.67,1.2+sin(a),.21*i)
		var bead=glow(root,begin,1.38,hue,1.54)
		model.part(bead,"gem","fffade",Vector3.ZERO,Vector3(.064,.103,.064),Vector3.ZERO,true)
		t.tween_property(bead,"position",mid,.31).set_delay(.034*i)
		t.tween_property(bead,"position",end,.36).set_delay(.31+.034*i).set_trans(Tween.TRANS_QUAD)
		t.tween_property(bead,"scale",Vector3.ONE*.01,.15).set_delay(.68+.034*i)
	t.chain().tween_callback(root.queue_free)

func link(point,a,b):
	var center=Vector3(point.x,.165,point.y)
	impact(center,Color(Rule.SPELL_COLORS[a]),10.5,2)
	impact(center+Vector3.UP*.083,Color(Rule.SPELL_COLORS[b]),7.2,3)
