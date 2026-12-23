extends Node3D
const Rules=preload("res://simulation.gd")
var monster=false
var max_life=1
var last_impact=0.0
var profession=-1
var lib
var aura_trim=[]
var locks=[]
var scarves=[]
var standard=[]
var hair_pieces=[]
var body
var head
var legs=[]
var arms=[]
var wings=[]
var cape
var charm
var ring
var aura
var ice
var marker
var style=""
var windup=0.
var slam=0.
var phase=0.0
var foot=0.0
var goal=Vector3.ZERO
var yaw=0.0
var struck=0.0
var swing=0.0
var last_cast=0.0
var height=2.15
var hp=0
var name_text=""
var hit_color=Color.WHITE

func part(n,k,c,x,y,z,w,h,d,rot=Vector3.ZERO,lit=false):
	return lib.part(n,k,c,Vector3(x,y,z),Vector3(w,h,d),rot,lit)
func ball(n,c,x,y,z,w,h,d):
	return part(n,"oval",c,x,y,z,w,h,d)
func group(n,x,y,z):
	return lib.group(n,Vector3(x,y,z))
func build(models,type:String,variant:int,where:Vector2):
	lib=models
	style=type
	phase=(where.x+where.y)*.65
	position=Vector3(where.x,0,where.y)
	goal=position
	body=group(self,0,0,0)
	monster=style in Rules.Book.SHAPES or style=="sentinel"
	match style:
		"sentinel": sentinel()
		"lynx","icewing","cinder","stag","tempest","emberclaw": mythic(variant-48)
		"wolf","drake": beast(variant%12,style=="drake")
		"giant": giant(variant%12)
		"spider","scorpion","crab","beetle","owl","bat","moth","eye","wyrm","boar": exotic(variant)
		_: person(variant)
	if style in ["keeper","guide","smith","trader"]:
		yaw=PI
		rotation.y=yaw
		marker=part(body,"gem","ffdb88",0,2.55,0,.32,.57,.32,Vector3.ZERO,true)
	if monster:
		ice=part(self,"tent","95e9ff9b",0,.7,0,1.5,1.8,1.5,Vector3.ZERO,true)
		ice.visible=false
	else:
		aura=part(self,"oval","8edbfd52",0,1,0,1.7,2.4,1.7,Vector3.ZERO,true)
		aura.visible=false
	ring=part(self,"ring","f7c570",0,.064,0,1.45,.62,1.45,Vector3.ZERO,true)
	ring.visible=style in ["keeper","guide","smith","trader"]
	if style=="hero":
		ring.material_override=lib.mat("f1dda7",true)
		ring.visible=true
	if monster:
		ring.material_override=lib.mat("ff885d",true)

func school_color(i:int):
	if profession==i: return
	profession=i
	if cape:
		cape.material_override=lib.inked(Color("172241"))
	var tone=Color(["e24425","6cbdf1","11bbba","35d5bc","be843d","45ba6d","864fc7","ffca60"][i])
	for n in aura_trim: n.material_override=lib.inked(tone)
	for n in standard: n.material_override=lib.mat(Rules.SPELL_COLORS[i],true)
	var hairs=["763332","badafe","f4efff","322636","534038","764431","201831","ffdb95"]
	for k in hair_pieces.size(): hair_pieces[k].material_override=lib.inked(Color(hairs[i]).darkened((k%5)*.028))
	for k in locks.size(): locks[k].visible=i in [1,3,5,7]
	if ring and style=="hero": ring.material_override=lib.mat(Rules.SPELL_COLORS[i],true)

func person(v):
	var skin=Color("b77850")
	var leather=Color("2e2230")
	var trim=Color("ffbd62")
	var tunic=Color("19213c")
	var cloth=Color("a33125")
	if style=="keeper":
		tunic=Color(["08716e","2b4466","923a26"][v%3])
		cloth=Color(["c0a04b","9b988a","d99540"][v%3])
	elif style=="trader":
		tunic=Color("158e80")
		cloth=Color("ea7729")
	elif style=="smith":
		tunic=Color("793626")
		cloth=Color("efa845")
	elif style=="guide":
		tunic=Color("40725a")
		cloth=Color("e1ab5b")
	elif style=="ally":
		tunic=Color("336e80")
		cloth=Color("55baac")
	for s in [-1,1]:
		var leg=group(body,s*.145,.82,0)
		legs.append(leg)
		part(leg,"coat","3c3337",0,-.27,0,.24,.54,.25)
		part(leg,"chest",leather,0,-.57,0,.20,.42,.23)
		part(leg,"cyl",trim,0,-.43,0,.215,.047,.24)
		ball(leg,leather,0,-.735,-.055,.24,.18,.37)
		var arm=group(body,s*.305,1.39,0)
		arms.append(arm)
		arm.rotation.z=s*.12
		part(arm,"chest",tunic,0,-.19,0,.22,.39,.26)
		part(arm,"coat",leather,0,-.44,-.025,.17,.26,.22)
		part(arm,"cyl",trim,0,-.55,-.03,.18,.06,.23)
		ball(arm,skin,0,-.62,-.052,.154,.21,.18)
		part(arm,"coat",trim,0,-.03,0,.303,.192,.37)
		part(arm,"coat","343350",0,.015,0,.303,.175,.38)
	part(body,"chest",tunic,0,1.14,0,.68,.6,.4)
	part(body,"coat",tunic,0,.753,0,.705,.49,.53)
	part(body,"cyl",trim,0,.536,0,.701,.045,.54)
	part(body,"cyl",leather,0,.978,0,.55,.142,.42)
	part(body,"box",trim,0,.978,-.22,.115,.1,.052)
	part(body,"box",leather,.052,1.24,-.176,.105,.64,.063,Vector3(0,0,-.78))
	part(body,"box",leather,-.28,.91,.059,.22,.25,.3)
	aura_trim.append(ball(body,cloth,0,1.48,0,.69,.177,.47))
	cape=part(body,"coat",cloth,0,.964,.243,.75,1.084,.112,Vector3(-.23,0,0))
	part(cape,"box",trim,0,-.407,.48,.92,.035,.25)
	part(cape,"box",trim,0,.12,.476,.168,.125,.26,Vector3(0,0,PI/4))
	head=group(body,0,1.726,-.03)
	ball(head,skin,0,0,0,.335,.397,.348)
	var hero_hair=Color("332533")
	hair_pieces.append(ball(head,hero_hair,0,.036,.036,.378,.411,.36))
	for i in [-1,1]:
		ball(head,"382437",i*.073,.012,-.157,.064,.034,.029)
		part(head,"box","33222f",i*.07,.049,-.153,.067,.017,.026,Vector3(0,0,.16*i))
		ball(head,skin,i*.167,-.01,0,.047,.10,.076)
		part(head,"gem",trim,i*.17,-.081,0,.022,.09,.026,Vector3.ZERO,true)
	if style=="keeper" and v%3==1: ball(head,"483736",0,-.128,-.103,.28,.218,.19)
	if style in ["hero","ally"]:
		# Articulated locks, a compass brooch, two flowing wind ribbons and a lined coat.
		for n in 13:
			var a=TAU*n/13.
			var u=sin(a)
			var q=cos(a)
			var tip=Vector3(.132*u,.068+.028*sin(13*a+.7*n),.126*q)
			var r=Vector3(1.03*q,.0,-1.05*u-.26)
			hair_pieces.append(part(head,"cone",hero_hair,tip.x,tip.y,tip.z,.121,.305,.109,r))
			var shift=Vector3(.154*u,-.012+.03*sin(n*3.7),.143*q)
			hair_pieces.append(part(head,"cone",hero_hair,shift.x,shift.y,shift.z,.089,.251,.10,Vector3(.54*q,0,PI+.51*u+.34)))
		for n in 6:
			var lock_piece=part(head,"cone",hero_hair,(n-2.5)*.052,-.218,.149,.129,.65,.12,Vector3(PI-.14,.1*(n-3),.075*(n-3)))
			locks.append(lock_piece)
			hair_pieces.append(lock_piece)
		part(body,"coat","1b243c",0,1.49,.05,.55,.24,.43,Vector3(PI,0,0))
		for side in [-1,1]:
			var flap=part(body,"wing","1a2038",.225*side,.682,.144,.315,.847,.24,Vector3(-.22,0,.15*side))
			part(flap,"box",trim,.375*side,-.14,.53,.048,.71,.06)
			var scarf=group(body,side*.155,1.467,.21)
			scarves.append(scarf)
			var c=part(scarf,"box","4cd7da",0,-.25,.015,.123,.55,.024)
			aura_trim.append(c)
			var tail=group(scarf,0,-.5,.014)
			aura_trim.append(part(tail,"box","38cfed",0,-.21,.0,.118,.46,.023))
			part(tail,"box",trim,0,-.357,.0,.12,.02,.028)
			part(tail,"box",trim,0,-.411,.0,.12,.023,.028)
			part(cape,"box",trim,.348*side,-.036,.452,.027,.873,.039,Vector3(0,0,.141*side))
		part(cape,"ring",trim,0,.113,.51,.325,.35,.232,Vector3(PI/2,0,0))
		for n in 4:
			var a=TAU*n*.25
			part(cape,"gem",trim,-.116*sin(a),.113+.075*cos(a),.55,.098,.23,.185,Vector3(0,0,a))
		standard.append(part(cape,"gem","a2ecff",0,.113,.69,.087,.097,.2,Vector3.ZERO,true))
		if style=="hero":
			charm=group(cape,0,.11,.89)
			part(charm,"ring","ffdd80",0,0,0,.465,.34,.316,Vector3(PI/2,0,0),true)
			part(charm,"gem","69fff3",0,0,.09,.146,.225,.229,Vector3.ZERO,true)
			charm.visible=false
		var sword=group(arms[1],0,-.62,-.071)
		sword.rotation.x=-.31
		sword.rotation.y=-.62
		part(sword,"cyl",leather,0,0,-.053,.061,.36,.061,Vector3(PI/2,0,0))
		part(sword,"box",trim,0,0,-.208,.282,.075,.061)
		standard.append(part(sword,"tent","c4ecff",0,0,-.89,.117,1.42,.048,Vector3(-PI/2,0,0),true))
		part(sword,"tent","fafbff",0,.018,-.93,.035,1.51,.05,Vector3(-PI/2,0,0),true)
		part(sword,"gem",trim,0,0,.129,.095,.12,.112)
	else:
		part(head,"coat",tunic,0,.115,.025,.442,.155,.418)
		part(head,"cyl",trim,0,.061,.024,.431,.025,.414)
		part(head,"gem","75fdf5",0,.11,-.195,.076,.099,.077,Vector3.ZERO,true)
		if style=="smith":
			ball(head,"3a222c",0,.133,.19,.263,.26,.23)
			part(body,"box","8d4c2e",0,1.133,-.206,.414,.527,.067)
			part(arms[1],"cyl",leather,0,-.27,-.164,.068,.75,.076)
			part(arms[1],"box","827985",0,.11,-.164,.401,.198,.242)
			part(arms[1],"box",trim,0,.11,-.164,.082,.204,.248)
		else:
			part(arms[1],"cyl",leather,0,.021,-.117,.06,1.55,.06)
			part(arms[1],"gem","ffdb8d",0,.851,-.117,.18,.32,.18,Vector3.ZERO,true)

func beast(v,dragon):
	var c=["5d5a55","566b44","40616e","353344"][v/3] if not dragon else ["9c3c25","a94630","b66537","3a3042"][v/3]
	var under=Color(c).lightened(.33)
	var h=.72 if not dragon else .92
	height=1.85 if not dragon else 2.28
	ball(body,c,0,h,0,.79,.81,1.48)
	ball(body,under,0,h-.12,-.32,.725,.58,.82)
	head=group(body,0,h+.33,-.65)
	ball(head,c,0,0,0,.69,.66,.69)
	part(head,"box",under,0,-.10,-.349,.44,.25,.41)
	ball(head,"2c2228",0,-.056,-.55,.29,.17,.14)
	part(body,"cone",c,0,h+.137,.896,.31,.98,.28,Vector3(1.09,0,0))
	for s in [-1,1]:
		ball(head,"ffcb67",s*.205,.064,-.256,.13,.076,.109).material_override=lib.mat("ffb433",true)
		part(head,"cone","e1ceb2",s*.24,.402,.057,.16,.56,.175,Vector3(.51,0,-s*.33))
		part(head,"cone",c,s*.29,.215,.014,.238,.35,.23,Vector3(.25,0,-s*.7))
		for f in [-1,1]:
			var leg=group(body,s*.235,h-.047,f*.417)
			legs.append(leg)
			part(leg,"chest",c,0,-h*.45,0,.259,h,.24)
			ball(leg,"463337",0,-h+.113,-.074,.235,.135,.36)
		if dragon:
			var wing=group(body,s*.27,h+.23,.06)
			wings.append(wing)
			part(wing,"wing",c,s*.54,.35,.096,1.03,.88,.34,Vector3(0,.24*s,.25*s))
			part(wing,"cone","d08746",s*.56,.464,.0,.115,1.42,.18,Vector3(0,0,-.97*s))
			part(wing,"wing","cc6230",s*.95,.367,.365,.57,.74,.11,Vector3(.72,0,.72*s))
		else:
			part(body,"cone",under,s*.274,h+.17,-.398,.27,.592,.33,Vector3(.32,0,-s*.45))

func giant(v):
	var c=Color(["61a5bf","92b4cf","5387aa","737cb4"][v/3])
	var ice_color=c.lightened(.5)
	height=2.77
	for s in [-1,1]:
		var leg=group(body,s*.279,1.0,0)
		legs.append(leg)
		part(leg,"gem",c,0,-.41,0,.605,1.24,.637)
		part(leg,"box",ice_color,0,-.845,-.093,.46,.289,.61)
		var arm=group(body,s*.71,1.819,0)
		arms.append(arm)
		part(arm,"gem",c,0,-.4,0,.63,1.2,.56)
		part(arm,"gem",ice_color,s*.107,-.89,-.062,.57,.764,.56)
		part(arm,"cone",ice_color,s*.078,.15,0,.39,.84,.36,Vector3(0,0,-s*.452))
	part(body,"chest",c,0,1.437,0,1.4,1.188,.868)
	head=group(body,0,2.177,0)
	part(head,"gem",ice_color,0,0,0,.768,.82,.71)
	part(head,"box","194358",0,.01,-.304,.51,.135,.12)
	for s in [-1,1]: part(head,"box","b2fffe",s*.127,0,-.374,.12,.058,.043,Vector3.ZERO,true)
	part(body,"gem","d0fafa",0,1.595,-.431,.39,.557,.315,Vector3.ZERO,true)

func update_motion(pos:Vector2,ang:float,flash:float):
	goal=Vector3(pos.x,0,pos.y)
	yaw=ang
	struck=flash
	if position.distance_to(goal)>3.5: position=goal

func animate(dt,clock):
	var walking=goal.distance_to(position)>.058
	var f=1-exp(-18*dt)
	position=position.lerp(goal,f)
	rotation.y=lerp_angle(rotation.y,yaw,f)
	foot=lerpf(foot,1 if walking else 0, minf(1,dt*12))
	if walking: phase+=dt*12.3
	var wave=sin(phase)*foot
	body.position.y=sin(clock*2.63+phase*.08)*.017+absf(wave)*.064
	if style in ["owl","bat","moth","eye","icewing","tempest"]: body.position.y+=sin(clock*3.11+phase)*.15
	body.rotation.x=.124*foot+struck*.9
	for j in legs.size(): legs[j].rotation.x=.66*wave*(1 if j%2==0 else -1)
	for j in arms.size(): arms[j].rotation.x= -.51*wave*(1 if j%2==0 else -1)
	if swing>0 and arms.size()>1:
		arms[1].rotation.x=sin(swing*PI/.34)*1.7
		arms[1].rotation.z=sin(swing*PI/.34)*.8
		swing=maxf(0,swing-dt)
	if cape:
		cape.rotation.x=-.23-foot*.52+sin(clock*5.2)*.048+wave*.094
		cape.rotation.z=.065*wave+.029*sin(clock*3.15)
		cape.rotation.y=.05*wave
	if style in ["hero","ally"]:
		body.rotation.z=.035*wave
		body.rotation.y=.09*wave
		if swing>0: body.rotation.y+=.37*sin(swing*PI/.34)
	if not scarves.is_empty():
		for n in scarves.size():
			var scarf=scarves[n]
			var signx=1 if n==1 else -1
			scarf.rotation=Vector3(-.76-foot*.51+.17*cos(clock*4.+n),.17*signx,signx*(.46+.18*sin(clock*3.7+n))-.24)
			scarf.get_child(1).rotation=Vector3(.38*sin(clock*5+n)+.25,.16*signx,-.41+.33*sin(clock*4+n))
		if last_cast>.09 or last_impact>.13:
			arms[0].rotation.x=1.39+sin(clock*7.)*.16
			arms[0].rotation.z=-.34
		elif swing<=0:
			arms[0].rotation.z=-.1
			arms[1].rotation.z=.12
	if style=="sentinel":
		var charge=smoothstep(0.,.84,windup)
		var impact=sin(slam*PI/.7)
		body.position.y+=.14+.11*sin(clock*2.6)+charge*.45-impact*.21
		body.rotation.x+=-.16*charge+.42*impact
		for i in 2:
			arms[i].rotation.z=(1 if i==1 else -1)*(.27+.16*sin(clock*2.8)+charge*1.24)
			arms[i].rotation.x+=charge*1.86+impact*.86
	if marker:
		marker.rotation.y=clock*1.8
		marker.position.y=2.52+sin(clock*2.9)*.088
	if head: head.rotation.y=sin(clock*1.52+phase)*.097
	if wings:
		for i in wings.size(): wings[i].rotation.z=sin(clock*3.7+phase)*(.31 if i==0 else -.31)

func exotic(v:int):
	var shell=Color(["61725c","778ca1","8a4635"][v%3]).lerp(Color(species_color(v)),.25)
	var ink=shell.darkened(.55)
	var accent=shell.lightened(.46)
	var shine=species_color(v)
	height=1.85
	match style:
		"spider","scorpion","crab","beetle":
			ball(body,shell,0,.61,.1,1.15,.92,1.3)
			head=group(body,0,.59,-.49)
			ball(head,ink,0,0,0,.75,.56,.56)
			for s in [-1,1]:
				part(head,"gem",shine,s*.145,.055,-.275,.126,.115,.11,Vector3.ZERO,true)
				for j in (4 if style=="spider" else 3):
					var leg=group(body,s*.36,.58,-.41+j*.32)
					legs.append(leg)
					part(leg,"coat",ink,s*.28,-.065,0,.135,.72,.13,Vector3(0,0,-s*1.27))
					part(leg,"cone",shell,s*.69,-.234,0,.172,.89,.138,Vector3(0,0,PI+s*.31))
				if style in ["crab","scorpion"]:
					ball(body,shell,s*.65,.81,-.77,.57,.5,.77)
					part(body,"cone",accent,s*.64,.99,-1.16,.2,.56,.18,Vector3(-1.25,0,0))
				elif style=="beetle":
					part(head,"cone",accent,s*.16,.3,-.16,.18,.82,.2,Vector3(-.86,0,.23*s))
					ball(body,shell.lightened(.15),s*.26,.82,.20,.52,.49,1.19)
			if style=="scorpion":
				ball(body,ink,0,1.03,.84,.24,1.31,.26)
				ball(body,shell,0,1.61,.56,.35,.33,.79)
				part(body,"cone",shine,0,1.48,.11,.27,.61,.23,Vector3(-2.2,0,0))
		"owl","bat","moth","eye":
			height=2.19
			ball(body,shell,0,1.23,0,.82,.98,.76)
			head=group(body,0,1.63,-.16)
			if style=="eye":
				ball(head,ink,0,-.19,0,1.17,1.17,1.17)
				part(head,"oval",shine,0,-.19,-.5,.63,.66,.29,Vector3.ZERO,true)
				ball(head,ink,0,-.19,-.644,.18,.57,.083)
				part(head,"ring",shine,0,-.19,0,1.52,1.7,1.52,Vector3(1.38,0,.2),true)
			else:
				ball(head,accent,0,0,0,.75,.68,.69)
				for s in [-1,1]:
					ball(head,ink,s*.145,.045,-.28,.24,.24,.13)
					part(head,"oval",shine,s*.14,.039,-.342,.108,.107,.048,Vector3.ZERO,true)
					var wing=group(body,s*.30,1.34,0)
					wings.append(wing)
					if style=="moth":
						ball(wing,shell,s*.61,.24,0,1.23,1.09,.17)
						ball(wing,accent,s*.44,-.39,0,.7,.64,.14)
						part(wing,"gem",shine,s*.74,.24,-.1,.37,.41,.08,Vector3.ZERO,true)
					elif style=="bat":
						part(wing,"wing",ink,s*.59,.17,.09,1.23,1.08,.22,Vector3(.16,0,.38*s))
						part(wing,"cone",accent,s*.52,.48,0,.073,1.42,.13,Vector3(0,0,-.93*s))
					else:
						for j in 4:
							part(wing,"oval",shell.lerp(accent,.15*j),s*(.45+j*.11),.21-.142*j,.02,1.18-.12*j,.29,.3,Vector3(0,0,s*.28))
					part(head,"cone",ink,s*.25,.31,0,.16,.38,.19,Vector3(0,0,-s*.41))
				part(head,"cone","ebaf4a",0,-.08,-.4,.16,.36,.19,Vector3(-1.89,0,0))
		"wyrm":
			height=2.12
			for i in 8:
				ball(body,shell.lerp(ink,.05*i),.39*sin(i*.77),.17+i*.165,1.05-i*.20,.68,.56,.62)
			head=group(body,-.22,1.51,-.53)
			ball(head,shell,0,0,0,.76,.66,.92)
			for s in [-1,1]:
				part(body,"oval",accent,-.22+s*.3,1.18,-.23,.57,.98,.17,Vector3(0,0,-s*.54))
				part(head,"oval",shine,s*.24,.074,-.328,.09,.085,.115,Vector3.ZERO,true)
				part(head,"cone",accent,s*.155,-.21,-.38,.094,.39,.11,Vector3(PI,0,0))
		"boar":
			ball(body,shell,0,.73,0,1.27,1.19,1.71)
			head=group(body,0,.76,-.71)
			ball(head,ink,0,0,0,.98,.84,.84)
			ball(head,accent,0,-.078,-.4,.59,.36,.25)
			for s in [-1,1]:
				part(head,"cone","f4dfb4",s*.37,-.05,-.39,.17,.74,.16,Vector3(-.55,0,-s*.4))
				part(head,"gem",shine,s*.266,.082,-.323,.13,.084,.13,Vector3.ZERO,true)
				for u in [-1,1]:
					var leg=group(body,s*.34,.58,u*.51)
					legs.append(leg)
					part(leg,"chest",ink,0,-.25,0,.335,.63,.32)
	for side in [-1,1]:
		part(body,"gem",shine,side*.275,1.01,-.05,.113,.18,.13,Vector3.ZERO,true)
func species_color(index:int):
	return Rules.SPELL_COLORS[Rules.Book.element(index)]


func sentinel():
	# The Gate Warden stands twice as tall as a human mage.
	var dark="211a38"
	var steel="49346b"
	var gold="efb664"
	var eye="67fff9"
	height=4.75
	part(body,"coat",dark,0,.86,0,1.42,1.45,1.08)
	part(body,"chest",dark,0,2.04,0,1.92,1.46,1.03)
	part(body,"chest",steel,0,2.369,-.05,1.97,.58,1.04)
	part(body,"cyl",gold,0,1.52,0,1.39,.13,.912)
	head=group(body,0,3.02,-.14)
	part(head,"gem",steel,0,0,0,1.04,1.36,.92)
	part(head,"gem",dark,0,.01,-.16,.92,1.19,.87)
	for side in [-1,1]:
		var arm=group(body,side*.86,2.45,0)
		arms.append(arm)
		part(arm,"coat",dark,0,-.55,0,.67,1.35,.8)
		part(arm,"gem",steel,0,-1.23,-.14,.74,1.41,.86)
		part(arm,"cyl",gold,0,-.96,-.08,.719,.1,.82)
		part(arm,"gem",steel,0,.115,0,1.22,1.02,1.45)
		for i in 3:
			part(arm,"cone",steel,side*(.27+i*.14),.536-i*.13,0,.402,1.34,.49,Vector3(.0,.0,side*(-.48-i*.22)))
			part(arm,"cone","bb75ff",side*(.43+i*.14),.725-i*.156,0,.257,1.38,.28,Vector3(.0,.0,side*(-.48-i*.22)),true)
			part(arm,"cone",gold,side*(i-1)*.163,-1.86,-.35,.14,.66,.157,Vector3(PI+.47,0,0))
		part(head,"cone",gold,side*.43,.512,.01,.36,1.42,.35,Vector3(.45,.0,-side*.61))
		part(head,"cone",dark,side*.712,1.031,.19,.245,1.14,.241,Vector3(.08,.0,side*.22))
		part(head,"gem",eye,side*.204,.012,-.506,.421,.114,.14,Vector3(.0,.0,side*.37),true)
		part(head,"gem","ac6aff",side*.182,-.16,-.49,.267,.073,.11,Vector3(.0,.0,side*.37),true)
		part(body,"box",gold,side*.365,2.22,-.564,.113,.92,.11,Vector3(0,0,-side*1.03))
		part(body,"gem","aa63ff",side*.53,1.055,-.51,.109,1.687,.117,Vector3(.15,0,side*.31),true)
	part(body,"gem",gold,0,2.09,-.616,.56,.926,.236)
	part(body,"gem",eye,0,2.1,-.727,.314,.593,.16,Vector3.ZERO,true)
	part(head,"gem","dd8cff",0,.507,-.402,.235,.687,.211,Vector3.ZERO,true)
	part(body,"ring","ad72ff",0,2.911,.471,2.8,.63,2.8,Vector3(PI*.5,0,0),true)

# Each monster has its own animated skeleton, palette and silhouette.
func mythic(k:int):
	var dark=["152239","243c76","352036","56778b","262156","35172f"][k]
	var shell=["27777e","4a9cea","73403c","e2eee8","5248b2","a4301d"][k]
	var glow=["5fffe9","bfffff","ff862d","ffdc85","b594ff","ffb72c"][k]
	height=[2.65,3.35,3.65,3.7,3.38,2.74][k]
	if k in [0,3]:
		var deer=k==3
		var up=1.26 if deer else .91
		part(body,"oval",shell,0,up,0,1.,1.05,1.94)
		part(body,"oval",dark,0,up-.14,-.14,.94,.85,1.86)
		part(body,"coat",shell,0,up+.33,-.67,.94,1.35,.77,Vector3(-.38,0,0))
		head=group(body,0,up+(.99 if deer else .64),-1.02)
		ball(head,shell,0,0,0,.96,.85,.84)
		ball(head,"e5e9d3",0,-.12,-.37,.52,.39,.58)
		part(head,"gem",dark,0,-.07,-.63,.25,.16,.14)
		for s in [-1,1]:
			part(head,"gem",dark,.228*s,.016,-.345,.33,.212,.12,Vector3(0,0,s*.38))
			part(head,"gem",glow,.228*s,.03,-.406,.2,.085,.074,Vector3(0,0,s*.38),true)
			part(head,"cone",dark,s*.38,.38,.04,.33,.67,.29,Vector3(.22,0,s*(-1.13 if deer else -.38)))
			part(head,"gem",glow,s*.37,.393,-.044,.12,.27,.1,Vector3(.22,0,s*(-1.13 if deer else -.38)),true)
			for i in 3:
				part(body,"gem",glow,s*.45,up+.21,.07+i*.24,.086,.43,.078,Vector3(-.5,0,s*.25),true)
				if deer:
					part(head,"tent","c18039",s*(.34+.22*i),.5+i*.32,.09*i,.13,.51,.17,Vector3(.22,0,-s*.65))
					part(head,"cone",glow,s*(.39+i*.21),.78+i*.32,.09*i,.136,.54,.12,Vector3(-.29,0,s*.22),true)
				else:
					part(head,"cone",dark,s*(.42+.025*i),-.14+i*.126,0,.32,.59,.35,Vector3(.45,0,s*(2.4-i*.34)))
			for d in [-1,1]:
				var leg=group(body,.33*s,up-.06,.6*d)
				legs.append(leg)
				part(leg,"tent",shell,0,-up*.29,.06*d,.36,up*.76,.47,Vector3(-.18*d,0,0))
				part(leg,"chest",dark,0,-up*.69,0,.207,up*.52,.19)
				part(leg,"cyl",glow,0,-up*.75,0,.229,.084,.237,Vector3.ZERO,true)
				ball(leg,dark,0,.15-up,-.055,.3,.23,.42)
		if deer: part(head,"ring",glow,0,.88,0,.71,.92,.71,Vector3(PI/2,0,0),true)
		else: part(body,"gem",dark,0,up+.22,.95,.36,.95,.33,Vector3(.83,0,0))
	elif k==1:
		part(body,"gem",shell,0,1.58,0,.91,1.04,1.41,Vector3(.28,0,0))
		head=group(body,0,2.,-.62)
		ball(head,"bad8fc",0,0,0,.68,.67,.8)
		part(head,"cone",dark,0,-.07,-.43,.286,.5,.25,Vector3(-1.65,0,0))
		for s in [-1,1]:
			var wing=group(body,s*.4,1.69,.02)
			wings.append(wing)
			part(head,"gem",dark,s*.19,.04,-.307,.17,.11,.101,Vector3.ZERO)
			part(head,"cone",glow,s*.16,.42,.22,.14,.91,.18,Vector3(.71,0,-s*.29),true)
			for i in 7:
				var x=1.43-i*.19
				part(wing,"gem",[dark,shell,"84ceff"][i%3],x*s,.84-i*.19,.18*i,.43,2.16-i*.14,.32,Vector3(.21,0,-s*(.94+i*.15)))
				part(wing,"gem",glow,(x+.49)*s,.96-i*.235,.16*i-.107,.087,.88,.096,Vector3(.21,0,-s*(.94+i*.15)),true)
			for i in 3:
				part(body,"gem",shell,.16*s*i,1.2,1.27-.15*i,.25,2.16,.22,Vector3(1.91,s*.18*i,0))
	elif k==2:
		part(body,"chest",dark,0,1.62,0,1.91,1.71,1.22)
		head=group(body,0,2.61,-.12)
		part(head,"gem",shell,0,0,0,1.19,1.18,.98)
		part(head,"gem",dark,0,-.07,-.22,.99,.996,.78)
		part(body,"gem",glow,0,1.95,-.64,.52,.69,.19,Vector3.ZERO,true)
		for s in [-1,1]:
			part(head,"cone",dark,s*.46,.41,.08,.51,1.26,.47,Vector3(.39,0,-s*.59))
			part(head,"gem",glow,s*.21,0,-.545,.338,.103,.116,Vector3(0,0,s*.3),true)
			var arm=group(body,s*1.07,2.17,0)
			arms.append(arm)
			var leg=group(body,s*.461,1.11,0)
			legs.append(leg)
			part(leg,"coat",dark,0,-.558,0,.8,1.12,.89)
			part(arm,"gem",shell,0,.05,0,1.14,1.18,1.21)
			part(arm,"coat",dark,s*.113,-.84,-.07,.95,1.56,.98)
			for i in 3:
				part(arm,"cone",shell,s*(.07+i*.22),.41-i*.086,.08,.38,1.32,.46,Vector3(.14,0,-s*(.38+i*.29)))
				part(arm,"cyl",glow,s*.116,-.76-i*.24,-.07,.79+i*.067,.066,.84+i*.075,Vector3(0,0,s*(.18-.14*i)),true)
				part(body,"gem",shell,s*.5,2.13-i*.315,-.49,.89,.45,.29,Vector3(0,0,s*.25))
	elif k==4:
		for i in 36:
			var u=i/35.
			var r=.302+.48*u
			var pos=Vector3(cos(6.7*u-2.11)*(1.57-.75*u),.45+1.88*u,sin(6.7*u-2.11)*1.02)
			part(body,"oval",shell if i%5==1 else dark,pos.x,pos.y,pos.z,r,r,r*1.17)
			if i%3==1: part(body,"cone",glow,pos.x+.05,pos.y+r*.65,pos.z,.12,r*.91,.12,Vector3(.32,0,-.57),true)
		head=group(body,-.22,2.39,-1.36)
		part(head,"gem",dark,0,0,0,1.08,.91,1.21)
		ball(head,shell,0,-.13,-.31,.85,.5,.88)
		for s in [-1,1]:
			part(head,"gem",glow,s*.28,.006,-.436,.276,.139,.166,Vector3(0,0,s*.44),true)
			part(head,"cone",glow,s*.21,-.345,-.45,.106,.497,.12,Vector3(PI,0,0),true)
			for j in 5:
				part(head,"gem",shell if j%2 else glow,s*(.42+j*.11),.46-j*.132,.27,.173,1.26,.26,Vector3(.82,0,-s*(.4+j*.27)),j%2==0)
	else:
		ball(body,dark,0,.56,.013,1.47,.87,1.92)
		head=group(body,0,.63,-.76)
		part(head,"gem",shell,0,0,0,1.04,.76,.882)
		for i in 9:
			var u=i*.41
			var tail=group(body,sin(u)*.66,.69+.91*(1-cos(u)),.65+sin(u)*.86)
			part(tail,"gem",shell,0,0,0,.49,.51,.56)
			part(tail,"cyl",glow,0,0,0,.406,.107,.455,Vector3(1.57-u,0,0),true)
		part(body,"cone",glow,-.14,2.36,.27,.39,.86,.38,Vector3(-2.37,0,0),true)
		for s in [-1,1]:
			part(head,"gem",glow,s*.243,.09,-.336,.207,.09,.11,Vector3.ZERO,true)
			var arm=group(body,.69*s,.69,-.41)
			arms.append(arm)
			part(arm,"gem",dark,s*.44,0,-.315,.715,.64,1.18,Vector3(0,-s*.88,0))
			part(arm,"gem",shell,s*.76,.19,-.99,.77,.708,1.26)
			for j in [-1,1]:
				part(arm,"cone",glow,s*(.76+.22*j),.24,-1.62,.33,.86,.32,Vector3(-1.59,s*j*.22,0),true)
			for j in 4:
				var leg=group(body,s*.47,.53,.743-j*.31)
				legs.append(leg)
				part(leg,"gem",shell,s*.42,.07,0,.41,1.12,.29,Vector3(0,0,-s*1.23))
				part(leg,"cone",dark,s*.88,-.196,0,.29,.96,.31,Vector3(0,0,s*3.52))
