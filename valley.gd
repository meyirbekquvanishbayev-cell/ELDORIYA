extends RefCounted
## Host-owned movement for the two routes. Zone remains the town of departure
## until the far gate is reached. Place distinguishes the shared 3D spaces.
const CITY=0
const WOODS=1
const CAVE=2
const HALL=3
const SMITHY=4
const BRIDGE=1
const TUNNEL=2
const CHEST=Vector2(4.0,0)
const NPC=Vector2(-1.46,-2.5)
const DOOR=Vector2(-6.6,-3.4)
const MOUTH_X=-15.
const GATE=37.
const BANK=6.2
const HALF_DECK=2.45
const BOX_GOLD=60
const BOX_XP=40
const CHARM_DAMAGE=8

static func is_path(z:int,gate:int) -> bool:
	return (z==0 and gate==0) or (z==3 and gate==2)

static func near_box(p) -> bool:
	return p.place==CAVE and p.pos.distance_to(CHEST)<=3.65

static func near_master(p) -> bool:
	return p.place in [HALL,SMITHY] and p.pos.distance_to(NPC)<=5.

static func near_door(p) -> bool:
	return p.place==CITY and p.zone in [0,3] and p.pos.distance_to(DOOR)<2.38

static func dir(p) -> int:
	return -1 if p.zone==0 else 1

static func mouth(s:int) -> Vector2:
	return Vector2(MOUTH_X,12.*s)

static func inside(p,place:int,pos:Vector2,s:int):
	p.place=place
	p.pos=pos
	p.face=0. if s<0 else PI
	p.look=s
	p.from_step=pos
	p.dir=Vector2.ZERO
	p.path.clear()
	p.auto_walk=0

static func leave(sim,p,to:int):
	p.zone=to
	sim.port(p,sim.HOME)
	sim.dirty[p.id]=true

static func start(sim,p,route:int):
	if p.zone not in [0,3] or p.place!=CITY or route not in [0,BRIDGE,TUNNEL]: return
	var s=dir(p)
	sim.port(p,sim.HOME)
	inside(p,WOODS,Vector2(0,-32*s),s)
	if route!=0:
		p.auto_walk=route
		if route==TUNNEL: p.path=[Vector2(-4,-24*s),Vector2(-12,-18*s),mouth(-s)]
		else: p.path=[Vector2(0,GATE*s)]
	sim.dirty[p.id]=true

static func enter_building(sim,p):
	if p.zone not in [0,3] or p.place!=CITY: return
	sim.port(p,sim.HOME)
	inside(p,HALL if p.zone==0 else SMITHY,Vector2(0,1.85),-1)

static func forward(p):
	p.dir=Vector2.ZERO
	if p.place==CAVE:
		p.auto_walk=TUNNEL
		var s=dir(p)
		p.path=[]
		# Approach the chest from this bank even after backtracking.
		if p.relic==0 and not near_box(p):
			var bank=signf(p.pos.y) if absf(p.pos.y)>.5 else -s
			p.path=[CHEST+Vector2(-1.62,3.08*bank)]
		else:
			if p.pos.x>2.58 and p.pos.y*s<.91:
				p.path.append(Vector2(1.7,-1.66*s))
			p.path.append_array([Vector2(0,10*s),Vector2(0,17*s)])
	elif p.place==WOODS:
		p.auto_walk=BRIDGE
		var s=dir(p)
		p.path=[]
		if p.pos.y*s<=BANK:
			if absf(p.pos.y)>BANK: p.path.append(Vector2(0,-10*s))
			p.path.append(Vector2(0,9*s))
		p.path.append(Vector2(0,GATE*s))

static func handle(sim,p,cmd:String,arg:int):
	match cmd:
		"road": start(sim,p,arg)
		"building": enter_building(sim,p)
		"outside":
			if p.place!=CITY: leave(sim,p,p.zone)
		"auto":
			if p.auto_walk:
				p.path.clear()
				p.auto_walk=0
			else: forward(p)
		"treasure":
			if p.relic!=0 or not near_box(p): return
			p.relic=1
			sim.gain(p,BOX_XP,BOX_GOLD)
			sim.dirty[p.id]=true
			sim.inform(p.id,"found_stone",[BOX_GOLD,BOX_XP])
		"craft":
			if p.relic!=1 or p.place!=SMITHY or not near_master(p): return
			p.relic=2
			sim.dirty[p.id]=true
			sim.inform(p.id,"made_charm",[CHARM_DAMAGE])

static func bound(place:int,old:Vector2,pos:Vector2) -> Vector2:
	match place:
		WOODS:
			pos=pos.clamp(Vector2(-20,-38),Vector2(20,38))
			if absf(pos.y)<BANK and absf(pos.x)>HALF_DECK:
				if absf(old.y)>=BANK: pos.y=signf(old.y)*BANK
				else: pos.x=signf(pos.x)*HALF_DECK
			# Leave the road at the two ends of the bridge without crossing a rail.
			for s in [-1,1]:
				if absf(pos.x-MOUTH_X)<4. and s*pos.y<11. and s*pos.y>6.1: pos.y=s*11.
			return pos
		CAVE:
			pos=pos.clamp(Vector2(-7,-17),Vector2(7,17))
			if absf(pos.y)>11: pos.x=clampf(pos.x,-3.1,3.1)
			if absf(pos.x-CHEST.x)<1.21 and absf(pos.y)<.81:
				if absf(old.y)>=.81: pos.y=.81*signf(old.y)
				else: pos.x=CHEST.x+1.21*signf(old.x-CHEST.x)
			return pos
		_:
			pos=pos.clamp(Vector2(-5.5,-4.3),Vector2(5.5,7.8))
			if absf(pos.x)<3.3 and pos.y<-.8: pos.y=-.8
			return pos

static func step(sim,p,amount:float):
	var old=p.pos
	if p.dir.length()>.03:
		p.path.clear()
		p.auto_walk=0
		p.pos=bound(p.place,old,old+p.dir*amount)
	elif not p.path.is_empty():
		var goal=p.path[0]
		p.pos=bound(p.place,old,old.move_toward(goal,amount))
		if p.pos.distance_to(goal)<.14: p.path.pop_front()
		if p.path.is_empty() or p.pos.is_equal_approx(old):
			p.path.clear()
			p.auto_walk=0
			if near_box(p): p.face=0 if p.pos.y>0 else PI
	else: return
	var delta=p.pos-old
	if delta.length()>.0001 and (p.auto_walk or not near_box(p)):
		p.face=atan2(-delta.x,-delta.y)
	var route=p.auto_walk
	var s=1 if p.pos.y>=0 else -1
	match p.place:
		WOODS:
			if absf(p.pos.x)<3.35 and absf(p.pos.y)>=36:
				leave(sim,p,0 if s>0 else 3)
			elif p.pos.distance_to(mouth(s))<1.78:
				inside(p,CAVE,Vector2(0,12*s),-s)
				if route: forward(p)
		CAVE:
			if absf(p.pos.x)<3 and absf(p.pos.y)>=15.8:
				inside(p,WOODS,Vector2(MOUTH_X,15*s),s)
				if route:
					p.auto_walk=TUNNEL
					p.path=[Vector2(-10,20*s),Vector2(0,29*s),Vector2(0,GATE*s)]
		HALL,SMITHY:
			if p.pos.y>7.35 and absf(p.pos.x)<2.5: leave(sim,p,p.zone)
