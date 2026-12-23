extends RefCounted
const regular=preload("res://assets/Regular.ttf")
const bold=preload("res://assets/Bold.ttf")
const title=preload("res://assets/Display.ttf")
const gold=Color("ffd083")
const parchment=Color("fff1d6")
const ink=Color("151c35")
const text=Color("f5f1e9")
const dim=Color("bfcce0")
const jade=Color("66f0e5")
const line=Color("907553")
const dark=Color("0b152afa")
const shade=Color("0a1529e5")
const clear=Color(0,0,0,0)
const crest=preload("res://assets/crest.svg")
const dawn=preload("res://assets/dawn.png")
const profiles=preload("res://assets/mages.png")

func rect(n,x,y,w,h):
	n.position=Vector2(x,y)
	n.size=Vector2(w,h)
	return n
func control(parent,x,y,w,h):
	var n=Control.new()
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return rect(n,x,y,w,h)
func fill(parent,x,y,w,h,col):
	var c=ColorRect.new()
	c.color=col
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return rect(c,x,y,w,h)
func style(bg,border=clear,radius=8,stroke=1):
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(stroke)
	s.set_corner_radius_all(radius)
	return s
func panel(parent,x,y,w,h,bg=shade,border=line,radius=10):
	var q=Panel.new()
	q.add_theme_stylebox_override("panel",style(bg,border,radius))
	q.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(q)
	return rect(q,x,y,w,h)
func label(parent,s,x,y,w,h,fs=21,col=text,align=0,font=regular,wrap=false):
	var l=Label.new()
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.clip_text=true
	l.size=Vector2(w,h)
	l.add_theme_color_override("font_color",col)
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_constant_override("line_spacing",2)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:
		l.clip_text=true
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.text=s
	parent.add_child(l)
	return rect(l,x,y,w,h)
func button(parent,s,x,y,w,h,cb,kind="dark",fs=20):
	var b=Button.new()
	var base=Color("172740f5")
	var edge=Color("455e7a")
	var fg=text
	match kind:
		"gold": base=gold;edge=parchment;fg=ink
		"active":base=Color("17435a");edge=jade;fg=jade
		"bronze":base=Color("24253ff5");edge=line;fg=gold
		"glass":base=Color("081429d9");edge=Color("7488a2");fg=parchment
		"flat":base=clear;edge=clear;fg=dim
		"red":base=Color("4e2a26");edge=Color("bf7e63");fg=Color("ffdab9")
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",fs)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,fg)
	b.add_theme_color_override("font_disabled_color",Color("9ba7a6"))
	b.add_theme_stylebox_override("normal",style(base,edge,6))
	b.add_theme_stylebox_override("hover",style(base.lightened(.09),gold,6,2))
	b.add_theme_stylebox_override("pressed",style(base.darkened(.11),gold,9,2))
	b.add_theme_stylebox_override("disabled",style(Color("1c3136"),Color("455253"),9))
	b.add_theme_stylebox_override("focus",style(clear,parchment,9,2))
	b.text=s
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.focus_mode=Control.FOCUS_NONE
	parent.add_child(b)
	if cb.is_valid(): b.pressed.connect(cb)
	return rect(b,x,y,w,h)

func field(parent,value,placeholder,x,y,w,h,maxlen=64):
	var line_edit=LineEdit.new()
	line_edit.max_length=maxlen
	line_edit.placeholder_text=placeholder
	line_edit.text=value
	line_edit.clear_button_enabled=true
	line_edit.add_theme_font_override("font",regular)
	line_edit.add_theme_font_size_override("font_size",22)
	line_edit.add_theme_color_override("font_color",text)
	line_edit.add_theme_color_override("caret_color",gold)
	line_edit.add_theme_color_override("font_placeholder_color",dim)
	for kind in ["normal","focus"]:
		var s=style(Color("0f192bf0"),gold if kind=="focus" else Color("718788"),9)
		s.content_margin_left=16
		s.content_margin_right=14
		line_edit.add_theme_stylebox_override(kind,s)
	parent.add_child(line_edit)
	return rect(line_edit,x,y,w,h)
func pic(parent,t,x,y,w,h,keep=true):
	var tr=TextureRect.new()
	tr.texture=t
	tr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if keep else TextureRect.STRETCH_SCALE
	tr.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return rect(tr,x,y,w,h)
func portrait(parent,id,x,y,w,h):
	var atlas=AtlasTexture.new()
	atlas.atlas=profiles
	var slice=profiles.get_width()/4.
	var height=profiles.get_height()/3.
	var rect=Rect2(slice*id+5,2*height+5,slice-10,height-10)
	if h<w:
		var hh=(slice-10)*h/w
		rect.position.y+=(rect.size.y-hh)*.45
		rect.size.y=hh
	atlas.region=rect
	if h>w*1.3:
		var backdrop=panel(parent,x,y,w,h,Color("0a1125"),line,8)
		pic(backdrop,atlas,0,0,w,w,false)
		gradient(backdrop,0,w-84,w,86,clear,Color("0a1125"),true)
		pic(backdrop,crest,w*.41,w+9,w*.18,w*.18)
		return backdrop
	return pic(parent,atlas,x,y,w,h,false)
func gradient(parent,x,y,w,h,col1,col2,vertical=false):
	var map=GradientTexture2D.new()
	map.gradient=Gradient.new()
	map.gradient.colors=PackedColorArray([col1,col2])
	map.fill_from=Vector2.ZERO
	map.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	map.width=8 if vertical else 512
	map.height=512 if vertical else 8
	return pic(parent,map,x,y,w,h,false)
func line_bar(parent,x,y,w,h,color):
	panel(parent,x,y,w,h,Color("060c18"),clear,h/2)
	return panel(parent,x,y,w,h,color,clear,h/2)
func clear_all(node):
	for obj in node.get_children():
		node.remove_child(obj)
		obj.queue_free()
func short(value:String, limit=8) -> String:
	if value.length()<=limit: return value
	return value.left(3)+"…"+value.right(3)
