extends RefCounted
# Unit primitives, shared by the static scene batches and articulated characters.
var meshes={}
var mats={}
var ink={}
var toon=Shader.new()
var batch={}
var surface=StandardMaterial3D.new()
func _init():
	toon.code="""shader_type spatial;
render_mode cull_back, ambient_light_disabled, specular_disabled;
uniform vec4 pigment : source_color;
void fragment(){
	float edge=1.-max(0.,dot(NORMAL,VIEW));
	ALBEDO=pigment.rgb;
	EMISSION=pigment.rgb*vec3(.27,.3,.45)+vec3(.04,.085,.15)*smoothstep(.66,.83,edge);
	if(edge>.92) EMISSION*=.35;
}
void light(){
	float nd=dot(NORMAL,LIGHT);
	float band=.16+.31*smoothstep(-.19,-.08,nd)+.33*smoothstep(.4,.47,nd);
	DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*band*ATTENUATION*.59;
}
"""
	surface.vertex_color_use_as_albedo=true
	surface.roughness=0.92
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED

func shape(kind:String):
	if meshes.has(kind): return meshes[kind]
	var m
	match kind:
		"box": m=BoxMesh.new()
		"oval","gem":
			m=SphereMesh.new()
			m.radial_segments=12 if kind=="oval" else 6
			m.rings=6 if kind=="oval" else 3
		"wing":
			m=PrismMesh.new()
			m.left_to_right=0.8
		"ring":
			m=TorusMesh.new()
			m.inner_radius=.46
			m.outer_radius=.5
			m.rings=32
			m.ring_segments=5
		_:
			m=CylinderMesh.new()
			m.height=1
			m.radial_segments=8
			m.bottom_radius=0.5
			m.top_radius=0.5
			match kind:
				"cone": m.top_radius=0.0
				"tent": m.top_radius=0.13
				"coat": m.top_radius=0.32
				"chest": m.bottom_radius=0.32
				"grass": m.top_radius=0.0; m.radial_segments=3
	meshes[kind]=m
	return m

func mat(color,bright=false) -> StandardMaterial3D:
	var key=str(color)+str(bright)
	if mats.has(key): return mats[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.roughness=0.89
	if bright:
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if Color(color).a<1.0:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mats[key]=m
	return m

func inked(col):
	var c=Color(col)
	if ink.has(c): return ink[c]
	var m=ShaderMaterial.new()
	m.shader=toon
	m.set_shader_parameter("pigment",c)
	ink[c]=m
	return m

func group(parent,pos=Vector3.ZERO) -> Node3D:
	var n=Node3D.new()
	parent.add_child(n)
	n.position=pos
	return n

func part(root,shape_name,color,pos,size,angles=Vector3.ZERO,bright=false) -> MeshInstance3D:
	var n=MeshInstance3D.new()
	n.mesh=shape(shape_name)
	n.material_override=mat(color,bright) if bright or Color(color).a<1. else inked(color)
	root.add_child(n)
	n.position=pos
	n.rotation=angles
	n.scale=size
	return n

func put(kind:String, color,pos:Vector3, size:Vector3, angles=Vector3.ZERO):
	if not batch.has(kind): batch[kind]=[]
	batch[kind].append([Transform3D(Basis.from_euler(angles).scaled_local(size),pos),Color(color)])

func flush(root):
	for kind in batch:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=shape(kind)
		mm.instance_count=batch[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,batch[kind][i][0])
			mm.set_instance_color(i,batch[kind][i][1])
		var inst=MultiMeshInstance3D.new()
		inst.multimesh=mm
		inst.material_override=surface
		if kind in ["grass","gem"]:
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(inst)
	batch.clear()
