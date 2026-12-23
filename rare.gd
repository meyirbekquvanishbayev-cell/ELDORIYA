extends RefCounted
## Distinct effects for wild enemies and their learned spells.
const Book=preload("res://bestiary.gd")
const WALL_LENGTH=3.6

static func reset(p):
	p.mist=0.
	p.frost=0.
	p.ember=0.
	p.mark=-1

static func step(sim,p,dt):
	p.mist=maxf(0.,p.mist-dt)
	p.frost=maxf(0.,p.frost-dt)
	if p.ember>0.:
		p.ember=maxf(0.,p.ember-dt)
		p.pulse-=dt
		if p.pulse<=0.:
			p.pulse+=1.
			sim.area(p,p.fire_spot,5.,16)

static func held(sim,b,goal):
	for p in sim.players.values():
		if p.place!=0 or p.zone!=b.zone or p.frost<=0.: continue
		var delta=b.pos-p.ice_spot
		var n=p.ice_n
		if absf(delta.dot(n))<.85 and absf(delta.dot(n.orthogonal()))<WALL_LENGTH:
			if delta.dot(n)*(goal-b.pos).dot(n)<=0.: return true
	return false

static func reveal_cast(sim,p,k,b,power):
	var near=not b.is_empty() and b.pos.distance_to(p.pos)<=19.
	if not near and k in [52,53]:
		sim.inform(p.id,"range")
		return
	var facing=Vector2(-sin(p.face),-cos(p.face))
	if near and p.pos.distance_to(b.pos)>.12:
		facing=p.pos.direction_to(b.pos)
		p.face=atan2(-facing.x,-facing.y)
	var point=b.pos if near else p.pos+facing*2.
	p.echo_cd=Book.cooldown(k)
	p.impact=.65
	p.echo_aim=point
	p.echo_fx=k
	p.combat=sim.clock
	match k:
		48:
			p.mist=4.
			if near: sim.damage(p,b,power)
		49:
			p.frost=4.
			p.ice_n=facing
			p.ice_spot=p.pos+facing*2.32
			if near:
				b.root=maxf(.9,b.root)
				sim.damage(p,b,power)
		50:
			sim.area(p,point,6.,power,1.)
			for other in sim.beasts.values():
				if other.zone==p.zone and other.hp>0 and other.pos.distance_to(point)<=6.:
					var dir=p.pos.direction_to(other.pos)
					if dir.is_zero_approx(): dir=facing
					other.pos=sim.resolve(other.pos+dir*5.,sim.buildings[p.zone])
		51:
			if near: sim.damage(p,b,power)
			for h in sim.players.values():
				if h.place!=0 or h.zone!=p.zone or h.pos.distance_to(p.pos)>10.: continue
				if h.id!=p.id and h.hp<sim.maxhp(h.level) and sim.war.credit.has(h.id): sim.war.contribute(p.id)
				h.hp=mini(h.hp+40,sim.maxhp(h.level))
				h.snare=0.
		52:
			var struck=[]
			var target=b
			for j in 4:
				if target.is_empty(): break
				var origin=target.pos
				struck.append(target.id)
				target.root=maxf(target.root,1.72)
				sim.damage(p,target,power-j*5)
				target={}
				var best=10.
				for mob in sim.beasts.values():
					if mob.zone!=p.zone or mob.hp<=0 or mob.id in struck: continue
					if mob.pos.distance_to(origin)<best:
						best=mob.pos.distance_to(origin)
						target=mob
		53:
			p.ember=4.
			p.pulse=.92
			p.fire_spot=point
			sim.damage(p,b,power)
	if not p.awakened:
		p.awakened=true
		sim.dirty[p.id]=true
	sim.weave(p,1,Book.element(k),point)

static func wild_cast(sim,b,p):
	b.power_cd=4.6
	b.surge=.78
	b.target=p.pos
	p.combat=sim.clock
	match b.kind:
		48:
			b.fade=1.4
			b.pos=sim.resolve(p.pos+Vector2(1.64,-1.18),sim.buildings[b.zone])
		49: p.snare=2.65
		50: p.pos=sim.resolve(p.pos+b.pos.direction_to(p.pos)*3.8,sim.buildings[b.zone])
		51: b.hp=mini(b.maxhp,b.hp+18)
		52:
			p.magic+=1.25
			p.snare=1.3
		53:
			p.snare=1.9
			p.echo_cd+=.9
	p.hp-=[7,8,13,5,9,14][b.kind-48]
	p.flash=.27
	if p.hp<=0:
		sim.port(p,sim.HOME)
		p.hp=sim.maxhp(p.level)
		sim.inform(p.id,"rescued")
