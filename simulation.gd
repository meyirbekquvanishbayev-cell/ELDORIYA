extends RefCounted
## Single source of rules. Only the host runs this simulation in network play.

# Gates at the four ends of the road. North/south stay in one kingdom.
const GATES=[Vector2(0,-32),Vector2(32,0),Vector2(0,32),Vector2(-32,0)]
static func neighbor(z:int,i:int) -> int:
	match i:
		0: return (z+3)%CITIES
		1: return z-z%3+(z+1)%3
		2: return (z+CITIES-3)%CITIES
		_: return z-z%3+(z+2)%3

static func gate_near(pos:Vector2, dist:float) -> int:
	for i in GATES.size():
		if pos.distance_to(GATES[i])<dist: return i
	return -1

static func houses(z:int) -> Array:
	var district=z/3
	var out=[]
	for d in [-1,1]:
		for depth in [-25,-14,-5,9,21,29]:
			var x=29.0 if depth!=-5 else 30.0
			out.append([Vector2(x*d,depth+int(district==2)),Vector2(5.6,6.9)])
		for depth in [-29.0,29.0]:
			for side in [8.4,16.25,23.0]:
				if district==1 and side==16.25: continue
				out.append([Vector2(d*side,depth),Vector2(5.4,4.7)])
		out.append([Vector2(d*(14.6+district*.53),5.3),Vector2(5.0,5.4)])
		out.append([Vector2(d*16.1,-10.5-district),Vector2(4.8,5.8)])
	return out

var buildings=[]
static func resolve(pos:Vector2, blocks:Array):
	var point=pos.clamp(Vector2(-LIMIT,-LIMIT),Vector2(LIMIT,LIMIT))
	for box in blocks:
		var delta=point-box[0]
		var overlap=box[1]*.5+Vector2(.39,.39)-delta.abs()
		if overlap.x>0 and overlap.y>0:
			if overlap.x<overlap.y:
				point.x+=overlap.x*(1 if delta.x>=0 else -1)
			else:
				point.y+=overlap.y*(1 if delta.y>=0 else -1)
	return point

const Valley=preload("res://valley.gd")
const Story=preload("res://chronicle.gd")
const Rare=preload("res://rare.gd")
const Book=preload("res://bestiary.gd")
const Battle=preload("res://siege.gd")
var war=Battle.new()

const KEEPER = Vector2(-2.85, 0)
const RANGER = Vector2(6.0, -5.0)
const HOME = Vector2(0, 3)
const LIMIT = 34.0
const TALK_RANGE = 5.0
const REACH = 14.0
const SPEED = 7.4
# City indices start with the three capitals. Each group of three covers all realms.
const CITIES = 12
const PRICES = [25,40,60,30,45,65,35,50,70,40,55,75]
const SALE_XP = [30,40,50,32,42,52,34,44,54,36,46,56]
const HP = [52,78,102,60,88,112,68,98,122,76,108,132]
const COOLDOWN = [2.5,5.5,3.0,5.0,3.0,5.0,2.0,2.5,6.0,4.0,3.2,5.0,3.0,3.0,3.7,6.0]
const SPELL_COLORS = ["ff8942","81defa","c9b5ff","b1f2e8","e6b477","79e38c","c697f6","ffe5a1"]
const LAIRS = [
	Vector2(2.6,-8), Vector2(8,-14), Vector2(-9,-14), Vector2(1,-23),
	Vector2(-17,-23), Vector2(19,-26), Vector2(22,2), Vector2(-21,5),
	Vector2(4,19), Vector2(-9,16), Vector2(23,22), Vector2(-21,24),
	Vector2(-12,12), Vector2(-23,-5), Vector2(-24,-16), Vector2(-19,14),
	Vector2(-6,22), Vector2(-2,27), Vector2(12,12), Vector2(13,18),
	Vector2(16,24), Vector2(24,-16), Vector2(11,-21), Vector2(18,-3)
]
const TITLES = ["E","D","C","B","A","S","SS","SSS","∞"]
const THRESHOLDS = [1,3,6,10,15,25,40,65,100]
const VALLEY_ACTIONS = ["road","building","treasure","outside","auto","craft"]
const VALID_ACTIONS = VALLEY_ACTIONS + Story.COMMANDS + ["accept","claim","sell","home","travel","hunt","attack","spell","equip","bind","echo","defend","collect","dash","retry"]
var players = {}
var beasts = {}
var dirty = {}
var events = {}
var clock = 0.0

# Store counters as decimal text so reaching the largest machine integer is not an endgame.
static func plus(n:String, amount:int) -> String:
	var carry = amount
	var i = n.length() - 1
	var tail = ""
	while carry > 0:
		if i >= 0:
			carry += n.unicode_at(i) - 48
		tail = str(carry % 10) + tail
		carry = floori(carry / 10.0)
		i -= 1
	return n.left(maxi(i + 1,0)) + tail

static func scale(level:String) -> int:
	return 100 if level.length()>2 else clampi(level.to_int(),1,100)

static func rank(level:String) -> String:
	var stage = scale(level)
	for i in range(THRESHOLDS.size()-1,-1,-1):
		if stage>=THRESHOLDS[i]:
			return TITLES[i]
	return "E"

static func mastery(p:Dictionary) -> int:
	return 1+int(p.practice[p.school])/100

static func training(p:Dictionary) -> int:
	# A diminishing return keeps the class bonus useful without trivializing bosses.
	return floori(24.0*log(1.0+float(mastery(p)-1)/4.0))

static func train(p:Dictionary,points:int):
	p.practice[p.school]+=points

static func maxhp(level:String) -> int:
	return 100 + 3*(scale(level)-1)

static func need(level:String) -> int:
	return 100 + 8*(scale(level)-1)

static func gain(p:Dictionary, xp:int, gold:int=0):
	p.gold = plus(p.gold,gold)
	p.xp += xp
	while p.xp >= need(p.level):
		p.xp -= need(p.level)
		p.level = plus(p.level,1)
		p.hp = maxhp(p.level)

static func quest_size(p:Dictionary,z:int) -> int:
	return 1+int(p.done[z])%3

static func prize(p:Dictionary,z:int) -> int:
	return 30+10*(z%3)+5*floori(z/3.0)+15*quest_size(p,z)

static func reward(p:Dictionary,z:int) -> int:
	return 35 + 15*quest_size(p,z) + 8*(z%3) + 4*floori(z/3.0)

static func sale(p:Dictionary) -> Array:
	var gold = 0
	var xp = 0
	for k in Book.COUNT:
		gold+=int(p.bag[k])*Book.price(PRICES[k%CITIES],k)
		xp+=int(p.bag[k])*Book.sale_xp(SALE_XP[k%CITIES],k)
	return [gold,xp]

static func fresh() -> Dictionary:
	var p={"level":"1","xp":0,"gold":"0","zone":0,"spell":0,"bag":[],"quest":[],"done":[],"first_wait":false,"relic":0}
	p.merge({"chapters":[0,0,0],"towns":[0,0,0,0,0,0,0,0,0],"contracts":[0,0,0,0,0,0,0,0,0]})
	p.merge({"school":0,"practice":[0,0,0,0,0,0,0,0],"echo":-1,"seen":[],"pending":-1,"rescues":0,"awakened":false,"links":0})
	for i in Book.COUNT:
		p.bag.append(0)
		p.seen.append(0)
	for i in CITIES:
		p.quest.append(-1)
		p.done.append(0)
	return p

static func restore(data:Variant) -> Dictionary:
	var p = fresh()
	if not data is Dictionary:
		return p
	for key in ["level","gold"]:
		var s = str(data.get(key,p[key]))
		if not s.is_empty() and s.length()>0 and s.is_valid_int() and s[0] not in ["-","+"]:
			p[key] = s.lstrip("0")
			if p[key].is_empty():
				p[key] = "1" if key=="level" else "0"
	p.relic=clampi(int(data.get("relic",0)),0,2)
	p.xp = clampi(int(data.get("xp",0)),0,need(p.level)-1)
	p.zone = clampi(int(data.get("zone",0)),0,CITIES-1)
	p.spell=clampi(int(data.get("spell",0)),0,COOLDOWN.size()-1)
	p.school=clampi(int(data.get("school",p.spell/2)),0,7)
	if p.spell/2!=p.school: p.spell=p.school*2
	p.pending=clampi(int(data.get("pending",-1)),-1,11)
	if p.pending<3: p.pending=-1
	Story.restore(p,data)
	p.rescues=maxi(0,int(data.get("rescues",0)))
	p.awakened=bool(data.get("awakened",p.rescues>0))
	# A 0.3 player who has not yet defended a town can finish the introductory hunt.
	p.first_wait=bool(data.get("first_wait",true)) and p.rescues==0 and p.pending<0
	p.links=maxi(0,int(data.get("links",0)))
	for key in ["bag","done","quest","practice","seen"]:
		var a = data.get(key,[])
		if a is Array:
			for z in mini(p[key].size(),a.size()):
				p[key][z] = clampi(int(a[z]), -1 if key=="quest" else 0,quest_size(p,z) if key=="quest" else 1000000000)
	var which=int(data.get("echo",-1))
	if which>=0 and which<Book.COUNT and p.seen[which]>0: p.echo=which
	return p

func persisted(id:int) -> Dictionary:
	var p = players[id]
	var out = fresh()
	for key in out:
		out[key] = p[key]
	return out.duplicate(true)

func _init():
	for z in CITIES:
		buildings.append(houses(z))
		if z in [0,3]: buildings[z].append([Valley.DOOR-Vector2(0,1.62),Vector2(4.6,2.57)])
		if z<6:
			var rare_id=z*100+24
			beasts[rare_id]=monster(rare_id,z,48+z,Vector2(20,10),false)
		for i in LAIRS.size():
			var k = z*100 + i
			beasts[k]=monster(k,z,z+(i%4)*CITIES,LAIRS[i],false)

func monster(id:int,z:int,kind:int,pos:Vector2,raid:bool):
	var life=Book.health(HP[z],kind)
	return {"id":id,"zone":z,"home":pos,"pos":pos,"hp":life,"maxhp":life,"kind":kind,
		"raid":raid,"chief":false,"speed":2.35+.19*(kind/12)+.17*(z%3),"face":PI,
		"fade":0.,"surge":0.,"target":pos,"cd":0.0,"revive":0.0,"root":0.0,"hit":{},"flash":0.0,"power_cd":1.5+float(id%4)}

func add_player(id:int, nickname:String, data:Dictionary, school:int=-1):
	var p=restore(data)
	if school>=0 and school<8 and school!=p.school:
		p.school=school
		p.spell=school*2
	p.merge({"mark":-1,"mist":0.,"frost":0.,"ice_spot":HOME,"ice_n":Vector2.UP,"ember":0.,"pulse":0.,"fire_spot":HOME})
	p.merge({"place":0,"auto_walk":0,"look":-1,"path":[]})
	p.merge({"dash":0.0,"from_step":HOME,"link_time":0.0,"link_source":-1,"link_pos":HOME,"burst":0.0,"point":HOME,"last_element":-1,"link_color":0,"learn_fx":0.0,"learn_at":HOME,"new_kind":-1})
	p.merge({"echo_cd":0.0,"snare":0.0,"empowered":0.0,"impact":0.0,"echo_aim":HOME,"echo_fx":-1})
	p.merge({"id":id,"nick":nickname.left(16),"pos":HOME,"face":0.0,"dir":Vector2.ZERO,
		"hp":maxhp(p.level),"cd":0.0,"last":0.0,"combat":-10.0,"heal":0.0,
		"magic":0.0,"shield":0.0,"cast":0.0,"effect":-1,"origin":HOME,"swing":0.0,"aim":HOME,"flash":0.0,"last_cmd":-1.0})
	players[id]=p
	events[id]=[]

func remove_player(id:int):
	war.leave(id)
	for b in beasts.values():
		b.hit.erase(id)
	players.erase(id)
	events.erase(id)
	dirty.erase(id)

func inform(id:int, key:String, args:Array=[]):
	if events[id].size()<20:
		events[id].append([key,args])

func move(id:int,dir:Vector2):
	if players.has(id) and dir.is_finite():
		players[id].dir = dir.limit_length(1.0)
		players[id].last = clock

static func score(dist:float,raid:bool,defending:bool) -> float:
	return dist-25.0 if defending and raid and dist<=REACH else dist

func nearest(p:Dictionary, hunt_target:bool=false) -> Dictionary:
	var near = {}
	var best = INF
	for b in beasts.values():
		if b.zone!=p.zone or b.hp<=0 or (hunt_target and (b.kind!=p.zone or b.raid)):
			continue
		if b.fade>0.: continue
		var d = score(p.pos.distance_to(b.pos),b.raid,war.defenders.has(p.id))
		if b.id==p.mark and d<=REACH and not war.defenders.has(p.id): d-=19.
		if d<best:
			near = b
			best = d
	return near

func port(p:Dictionary,to:Vector2):
	Rare.reset(p)
	p.place=Valley.CITY
	p.auto_walk=0
	p.path.clear()
	p.look=-1
	p.pos = resolve(to,buildings[p.zone])
	p.dir = Vector2.ZERO
	p.face = 0.0
	p.swing = 0.0
	p.cast = 0.0
	p.impact=0.0
	p.from_step=to
	p.burst=0.0
	p.link_time=0.0
	p.learn_fx=0.0
	p.snare=0.0
	p.combat = -10.0
	for b in beasts.values():
		b.hit.erase(p.id)

func act(id:int,cmd:String,arg:int=-1):
	if not players.has(id) or cmd not in VALID_ACTIONS:
		return
	var p = players[id]
	var z = p.zone
	if cmd in Story.COMMANDS:
		Story.handle(self,p,cmd,arg)
		return
	if cmd in VALLEY_ACTIONS:
		Valley.handle(self,p,cmd,arg)
		return
	if p.place!=Valley.CITY:
		if cmd in ["attack","dash","spell","echo","hunt","retry"]: return
		if cmd in ["accept","claim","sell","defend","collect"] and (p.place!=Valley.HALL or not Valley.near_master(p)):
			inform(id,"too_far")
			return
	if cmd=="dash":
		if p.dash>0: return
		var direction=p.dir.normalized() if p.dir.length()>.05 else Vector2(1,0)
		if p.dir.length()<=.05 and p.pos.x>1.: direction=Vector2(-1,0)
		p.from_step=p.pos
		for i in 11:
			p.pos=resolve(p.pos+direction*.526,buildings[z])
		p.dash=3.4
		p.snare=0.
		return
	if cmd=="attack":
		strike(p)
		return
	if cmd=="spell":
		cast(p)
		return
	if cmd=="echo":
		use_echo(p)
		return
	if cmd in ["accept","claim","sell","defend","collect"] and p.place==Valley.CITY and p.pos.distance_to(KEEPER)>TALK_RANGE:
		inform(id,"too_far")
		return
	match cmd:
		"travel":
			if arg<0 or arg>=CITIES:
				return
			p.zone = arg
			port(p,HOME)
			p.hp=maxhp(p.level)
		"equip":
			if arg<0 or arg>=COOLDOWN.size() or arg/2!=p.school:
				return
			p.spell=arg
		"bind":
			if arg<0 or arg>=Book.COUNT or p.seen[arg]<=0: return
			p.echo=arg
		"defend":
			war.accept(self,id)
		"retry":
			war.retry(self,id)
		"collect":
			if p.pending<3: return
			p.pending=-1
			p.rescues+=1
			gain(p,Battle.XP,Battle.PRIZE)
			train(p,100)
			inform(id,"collected",[Battle.PRIZE,Battle.XP])
		"home":
			port(p,HOME)
			p.hp=maxhp(p.level)
		"hunt":
			var goal=p.quest[z]>=0 and p.quest[z]<quest_size(p,z)
			var b = nearest(p,goal)
			if b.is_empty():
				inform(id,"no_monster")
				return
			var dst = b.pos+Vector2(0,6.0)
			port(p,dst.clamp(Vector2(-LIMIT,-LIMIT),Vector2(LIMIT,LIMIT)))
		"accept":
			if p.quest[z]!=-1:
				return
			p.quest[z]=0
			inform(id,"accepted",[quest_size(p,z)])
		"claim":
			if p.quest[z]<quest_size(p,z):
				inform(id,"unfinished")
				return
			var xp=reward(p,z)
			var cash=prize(p,z)
			p.quest[z]=-1
			p.done[z]+=1
			gain(p,xp,cash)
			train(p,30)
			inform(id,"claimed",[cash,xp])
		"sell":
			var money=sale(p)
			if money[0]==0:
				inform(id,"empty")
				return
			p.bag.fill(0)
			gain(p,money[1],money[0])
			inform(id,"sold",[money[0],money[1]])
	dirty[id]=true

func strike(p:Dictionary):
	if p.cd>0:
		return
	var b=nearest(p)
	if b.is_empty() or p.pos.distance_to(b.pos)>REACH:
		inform(p.id,"range")
		p.cd=0.55
		return
	var dir = b.pos-p.pos
	p.face=atan2(-dir.x,-dir.y)
	p.cd=0.48
	p.swing=0.34
	p.aim=b.pos
	p.combat=clock
	var power = 28+mini(32,scale(p.level)-1)
	if dir.length()<3.3:
		power+=14
	damage(p,b,power)

func damage(p:Dictionary,b:Dictionary,power:int):
	if b.hp<=0: return
	b.flash=0.18
	b.hit[p.id]=clock
	if b.raid: war.contribute(p.id)
	if p.relic==2: power+=Valley.CHARM_DAMAGE
	b.hp=maxi(0,b.hp-power)
	if b.hp>0:
		return
	b.revive=Book.RESPAWN
	if b.raid: war.kill()
	# Anyone who recently helped defeat this monster receives their own drop.
	for id in b.hit:
		if players.has(id) and clock-b.hit[id]<12.0:
			var hero = players[id]
			var z = b.zone
			if hero.place!=0 or hero.zone!=z or hero.pos.distance_to(b.pos)>24.0:
				continue
			var k=b.kind
			Story.killed(self,hero,b)
			if hero.mark==b.id: hero.mark=-1
			hero.bag[k]+=1
			hero.seen[k]+=1
			if hero.echo<0: hero.echo=k
			train(hero,20)
			if k==z and hero.quest[z]>=0:
				hero.quest[z]=mini(hero.quest[z]+1,quest_size(hero,z))
			gain(hero,20+5*(z%3))
			if hero.seen[k]==1:
				hero.learn_at=b.pos
				hero.learn_fx=1.05
				hero.new_kind=k
				inform(id,"learned",[k,20+(z%3)*5])
			else: inform(id,"drop",[k,20+(z%3)*5])
			dirty[id]=true
	b.hit.clear()

func cast(p:Dictionary):
	if p.magic>0: return
	var n=p.spell
	var b=nearest(p)
	var target = n in [0,1,2,3,4,6,10,12,14]
	if target and (b.is_empty() or p.pos.distance_to(b.pos)>19.0):
		inform(p.id,"range")
		return
	var forward=Vector2(-sin(p.face),-cos(p.face))
	p.origin=p.pos
	p.aim=p.pos
	p.effect=n
	p.cast=0.60
	var extra=training(p)
	p.magic=COOLDOWN[n]*maxf(.6,1.0-extra*.004)
	if target:
		p.aim=b.pos
		forward=p.pos.direction_to(b.pos)
		p.face=atan2(-forward.x,-forward.y)
	var bonus=mini(30,scale(p.level)-1)+extra
	var full=maxhp(p.level)
	match n:
		0: damage(p,b,66+bonus)
		1: area(p,b.pos,6.0,72+bonus)
		2:
			b.root=3.0+.016*extra
			damage(p,b,44+bonus)
		3: area(p,b.pos,7.0,38+bonus,3.5)
		4:
			var point=b.pos
			damage(p,b,57+bonus)
			var hops=2
			for other in beasts.values():
				if hops>0 and other.zone==p.zone and other.hp>0 and other.id!=b.id and other.pos.distance_to(point)<12.0:
					damage(p,other,42+bonus)
					hops-=1
		5: area(p,p.pos,12.0,60+bonus,1.6)
		6:
			b.pos=resolve(b.pos+forward*5,buildings[p.zone])
			damage(p,b,36+bonus)
		7:
			p.pos=resolve(p.pos+forward*(8+minf(4,.03*extra)),buildings[p.zone])
			p.aim=p.pos
		8: p.shield=4.0+extra*.03
		9: area(p,p.pos,9.0,68+bonus,1.2)
		10:
			b.root=6.0
			damage(p,b,31+bonus)
		11:
			p.hp=mini(full,p.hp+65+extra)
			for h in players.values():
				if h.id!=p.id and h.place==0 and h.zone==p.zone and h.pos.distance_to(p.pos)<=9.0:
					if h.hp<maxhp(h.level) and war.credit.has(h.id): war.contribute(p.id)
					h.hp=mini(maxhp(h.level),h.hp+45+extra)
		12:
			damage(p,b,48+bonus)
			p.hp=mini(full,p.hp+28+extra)
		13:
			p.pos=resolve(p.pos-forward*7,buildings[p.zone])
			p.aim=p.pos
			p.shield=1.6+.02*extra
		14: damage(p,b,84+bonus)
		15:
			for h in players.values():
				if h.place==0 and h.zone==p.zone and h.pos.distance_to(p.pos)<=10.0:
					h.shield=maxf(h.shield,3.0+.02*extra)
					if p.zone==war.town: war.cover(p.id,h.id,3.0+.02*extra)
					h.hp=mini(maxhp(h.level),h.hp+28+extra)

	var at=p.aim if target or b.is_empty() or b.pos.distance_to(p.pos)>19 else b.pos
	weave(p,0,p.school,at)

# A school cast and a borrowed power, or two nearby allies using different
# elements, can combine once. All hit detection and timing belong to the host.
func weave(p:Dictionary,source:int,element:int,at:Vector2):
	var ally=null
	var solo=p.link_time>0 and p.link_source!=source
	if not solo:
		for other in players.values():
			if other.id==p.id or other.place!=0 or other.zone!=p.zone or other.link_time<=0: continue
			if other.last_element==element or p.pos.distance_to(other.pos)>13: continue
			if at.distance_to(other.link_pos)>10: continue
			ally=other
			break
	if not solo and ally==null:
		p.link_time=4.
		p.link_source=source
		p.last_element=element
		p.link_pos=at
		return
	p.link_time=0.
	p.link_color=p.last_element if solo else ally.last_element
	p.last_element=element
	p.burst=1.0
	p.point=at
	p.links+=1
	p.shield=maxf(p.shield,1.65)
	dirty[p.id]=true
	if ally!=null:
		ally.link_time=0.
		ally.links+=1
		ally.shield=maxf(ally.shield,1.65)
		# A duo shielding one another on the battlefield also contributes.
		if p.zone==war.town and war.defenders.has(ally.id) and war.defenders.has(p.id):
			war.contribute(ally.id)
			war.contribute(p.id)
		dirty[ally.id]=true
		inform(ally.id,"team_link")
	for foe in beasts.values():
		if foe.hp<=0 or foe.zone!=p.zone or at.distance_to(foe.pos)>6.0: continue
		if ally!=null:
			foe.hit[ally.id]=clock
			if foe.raid: war.contribute(ally.id)
		damage(p,foe,42 if solo else 63)
	inform(p.id,"link" if solo else "team_link")

func area(p:Dictionary,point:Vector2,radius:float,power:int,freeze:float=0.0):
	for b in beasts.values():
		if b.zone==p.zone and b.hp>0 and b.pos.distance_to(point)<=radius:
			b.root=maxf(b.root,freeze)
			damage(p,b,power)

# A learned skill has its own cooldown and does not replace either class spell.
func use_echo(p:Dictionary):
	var k=p.echo
	if k<0 or k>=Book.COUNT or p.seen[k]<=0 or p.echo_cd>0: return
	var center=nearest(p)
	if k>=Book.FIRST_RARE:
		Rare.reveal_cast(self,p,k,center,Book.power(k)+mini(25,scale(p.level)-1)+mini(20,int(p.seen[k])-1))
		return
	if center.is_empty() or center.pos.distance_to(p.pos)>19.0:
		inform(p.id,"range")
		return
	var family=Book.element(k)
	var form=Book.form(k)
	var group=[center]
	var power=Book.power(k)+mini(25,scale(p.level)-1)+mini(20,int(p.seen[k])-1)
	var spot=center.pos
	var facing=p.pos.direction_to(spot)
	p.echo_cd=Book.cooldown(k)
	p.impact=.58
	p.echo_aim=spot
	p.echo_fx=k
	p.face=atan2(-facing.x,-facing.y)
	p.combat=clock
	if form in [1,2,4,5] or family==2:
		for other in beasts.values():
			if other.id==center.id or other.zone!=p.zone or other.hp<=0: continue
			var d=other.pos.distance_to(spot)
			var own=p.pos.distance_to(other.pos)
			var hit=(form==1 and d<6.0) or (form==2 and own<=11.0)
			hit=hit or (form==4 and d<=10 and group.size()<4)
			hit=hit or (form==5 and own<=18 and p.pos.direction_to(other.pos).dot(facing)>.87)
			if (hit or (family==2 and d<9 and group.size()<2)) and own<=22:
				group.append(other)
	for b in group:
		match family:
			1: b.root=maxf(b.root,2.4)
			3: b.pos=resolve(b.pos+p.pos.direction_to(b.pos)*3.8,buildings[p.zone])
			4: p.shield=maxf(p.shield,2.6)
			5:
				for h in players.values():
					if b==center and h.place==0 and h.zone==p.zone and h.pos.distance_to(p.pos)<8:
						h.hp=mini(maxhp(h.level),h.hp+23)
			6: p.hp=mini(maxhp(p.level),p.hp+13)
		var amount=power
		if family==0: amount+=16
		if family==7 and b.hp*2<=b.maxhp: amount+=34
		damage(p,b,amount)

	if not p.awakened:
		p.awakened=true
		dirty[p.id]=true
	weave(p,1,family,spot)

func beast_magic(b:Dictionary,p:Dictionary):
	b.power_cd=Book.cooldown(b.kind)
	b.flash=.19
	match Book.element(b.kind):
		0: p.hp-=8
		1: p.snare=2.2
		2: p.hp-=4; p.magic+=.4
		3: p.pos=resolve(p.pos+b.pos.direction_to(p.pos)*1.5,buildings[p.zone])
		4: b.hp=mini(b.maxhp,b.hp+7)
		5: p.snare=1.5; b.hp=mini(b.maxhp,b.hp+5)
		6: p.hp-=4; b.hp=mini(b.maxhp,b.hp+4)
		7: p.hp-=6 if p.hp*2<maxhp(p.level) else 2

func tick(dt:float):
	clock+=dt
	for p in players.values():
		Rare.step(self,p,dt)
		p.dash=maxf(0,p.dash-dt)
		p.magic=maxf(0,p.magic-dt)
		p.link_time=maxf(0,p.link_time-dt)
		p.burst=maxf(0,p.burst-dt)
		p.learn_fx=maxf(0,p.learn_fx-dt)
		p.echo_cd=maxf(0,p.echo_cd-dt)
		p.impact=maxf(0,p.impact-dt)
		p.snare=maxf(0,p.snare-dt)
		p.shield=maxf(0,p.shield-dt)
		p.cast=maxf(0,p.cast-dt)
		p.cd=maxf(0,p.cd-dt)
		p.swing=maxf(0,p.swing-dt)
		p.flash=maxf(0,p.flash-dt)
		if clock-p.last>0.45:
			p.dir=Vector2.ZERO
		if p.place!=0:
			Valley.step(self,p,SPEED*dt)
		elif p.dir.length()>0.03:
			p.face=atan2(-p.dir.x,-p.dir.y)
			p.pos=resolve(p.pos+p.dir*SPEED*dt*(.55 if p.snare>0 else 1.),buildings[p.zone])
			var gate=gate_near(p.pos,2.35)
			if Valley.is_path(p.zone,gate):
				Valley.start(self,p,0)
			elif gate>=0:
				p.zone=neighbor(p.zone,gate)
				port(p,HOME)
				dirty[p.id]=true
		if clock-p.combat>4.0 and p.hp<maxhp(p.level):
			p.heal+=dt
			if p.heal>=0.35:
				p.hp=mini(p.hp+5,maxhp(p.level))
				p.heal=0
	var occupied={}
	for p in players.values(): occupied[p.zone]=true
	for b in beasts.values():
		if b.hp<=0:
			if b.raid: continue
			b.revive-=dt
			if b.revive<=0:
				b.pos=b.home
				b.hp=b.maxhp
				b.fade=0.
				b.surge=0.
				b.power_cd=1.5
				b.flash=0.0
				b.root=0.0
			continue
		if not b.raid and not occupied.has(b.zone): continue
		b.fade=maxf(0.,b.fade-dt)
		b.surge=maxf(0.,b.surge-dt)
		b.cd=maxf(0,b.cd-dt)
		b.power_cd=maxf(0,b.power_cd-dt)
		b.flash=maxf(0,b.flash-dt)
		b.root=maxf(0,b.root-dt)
		if b.root>0: continue
		if b.raid:
			if not Rare.held(self,b,Battle.CRYSTAL): war.advance(b,dt)
			continue
		var prey={}
		var dist=INF
		for p in players.values():
			if p.mist>0. or p.place!=0 or p.zone!=b.zone or p.pos.length()<4.6 or p.pos.distance_to(RANGER)<2.6:
				continue
			var d = b.pos.distance_to(p.pos)
			if d<dist and (d<6.75 or (b.hit.has(p.id) and d<16)) and p.pos.distance_to(b.home)<17:
				prey=p
				dist=d
		if prey.is_empty():
			b.pos=b.pos.move_toward(b.home,dt*1.9)
			if b.pos.distance_to(b.home)<0.1 and b.hp<b.maxhp:
				var latest=-20.0
				for t in b.hit.values():
					latest=maxf(latest,t)
				if clock-latest>12:
					b.hp=b.maxhp
					b.hit.clear()
		else:
			var delta = prey.pos-b.pos
			b.face=atan2(-delta.x,-delta.y)
			if Rare.held(self,b,prey.pos): continue
			if b.kind>=48 and b.power_cd<=0. and dist<=5.7 and prey.shield<=0.:
				Rare.wild_cast(self,b,prey)
			elif dist>1.55:
				b.pos=resolve(b.pos.move_toward(prey.pos,dt*b.speed),buildings[b.zone])
			elif b.cd<=0:
				b.cd=1.35
				if prey.shield>0: continue
				prey.hp-=9+3*(b.zone%3)
				if b.power_cd<=0:
					beast_magic(b,prey)
				prey.flash=0.28
				prey.combat=clock
				if prey.hp<=0:
					port(prey,HOME)
					prey.hp=maxhp(prey.level)
					inform(prey.id,"rescued")

	war.tick(self,dt)

func snapshot(id:int) -> Dictionary:
	var p=players[id]
	var friends=[]
	var targets=[]
	for h in players.values():
		if h.id!=id and h.place==p.place and (h.zone==p.zone or p.place in [Valley.WOODS,Valley.CAVE]):
			friends.append([h.id,h.nick,h.pos,h.face,h.hp,h.level,h.swing,h.aim,h.flash,h.cast,h.effect,h.origin,h.shield,h.school,h.impact,h.echo_aim,h.echo_fx,h.burst,h.point,h.link_color,h.last_element,h.dash,h.from_step,h.mist,h.frost,h.ice_spot,h.ice_n,h.ember,h.fire_spot])
	for b in beasts.values():
		if p.place==0 and b.zone==p.zone and b.hp>0:
			targets.append([b.id,b.pos,b.face,b.hp,b.flash,b.root,b.kind,b.maxhp,b.raid,b.chief,b.fade,b.surge,b.target])
	var me=p.duplicate(true)
	return {"me":me,"allies":friends,"mobs":targets,"count":players.size(),"war":war.public_info(id)}
