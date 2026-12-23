extends RefCounted
## A single shared encounter across the world. Payouts belong to individual defenders.
signal resolved(cycle_id:int,town_id:int,won:bool)
var shields={}
const TOWNS=[3,4,5,6,7,8,9,10,11]
const CRYSTAL=Vector2(0,-2.3)
const WALL=180
const PRIZE=180
const XP=200
const ATTACKERS=[3,4,5]
const BREATHER=3.0
var index=0
var town=3
var phase="warning"
var timer=45.0
var hp=WALL
var wave=0
var defenders={}
var credit={}
var retry_roster={}
var alive=0
var cycle=0
const RADIUS=3.9
const FUSE=2.3
var boss_id=-1
var danger_at=Vector2.ZERO
var danger_left=0.0
var aftershock=0.0
var pattern=0
var next_blast=0.0
var boss_hp=0
var boss_max=0
var spell_target=-1

func open() -> bool: return phase in ["waiting","warning","assault","rest"]
func public_info(id:int) -> Dictionary:
	return {"zone":town,"wave":wave,"hp":hp,"phase":phase,"time":ceili(timer),
		"joined":defenders.has(id),"credit":credit.has(id),"count":defenders.size(),"alive":alive,
		"retryable":retry_roster.has(id),
		"boss":boss_id,"life":boss_hp,"maxlife":boss_max,"marker":danger_at,
		"fuse":danger_left,"shock":aftershock,"attack_id":pattern,"victim":spell_target}
func leave(id:int):
	shields.erase(id)
	for sources in shields.values(): sources.erase(id)
	defenders.erase(id)
	credit.erase(id)
	retry_roster.erase(id)
func contribute(id:int):
	if not defenders.has(id) or phase!="assault": return
	credit[id]=true
	for helper in shields.get(id,{}):
		if defenders.has(helper): credit[helper]=true

func cover(helper,target,seconds):
	if helper==target or not open(): return
	if not defenders.has(helper) or not defenders.has(target): return
	if not shields.has(target): shields[target]={}
	shields[target][helper]=seconds
	if credit.has(target) and phase=="assault": credit[helper]=true

func accept(sim,id:int):
	var p=sim.players[id]
	if not open() or p.pending>=0: return
	retry_roster.erase(id)
	if phase=="waiting":
		p.first_wait=false
		phase="warning"
	defenders[id]=true
	p.zone=town
	sim.port(p,sim.HOME)
	p.hp=sim.maxhp(p.level)
	sim.dirty[id]=true
	if phase=="warning":
		timer=minf(timer,3.0)
		sim.inform(id,"stand_by")

# First volunteer restarts the town. Other defenders can opt back in without
# resetting the wave, moving a teammate or carrying over combat credit.
func retry(sim,id:int):
	if not retry_roster.has(id) or not sim.players.has(id): return
	var p=sim.players[id]
	if p.pending>=0 or p.zone!=town: return
	if phase=="lost":
		cycle+=1
		wave=0
		hp=WALL
		timer=3.0
		phase="warning"
	if not open(): return
	accept(sim,id)

func spawn(sim):
	phase="assault"
	wave+=1
	timer=0
	alive=ATTACKERS[wave-1]
	var offset=cycle*1000+wave*10
	for i in alive:
		var x=(i-(alive-1)/2.0)*3.35
		var pos=Vector2(x,-20.5-absf(x)*.24)
		var kind=town+((i+wave-1)%4)*12
		var b=sim.monster(10000+offset+i,town,kind,pos,true)
		b.maxhp=42+wave*11+maxi(0,defenders.size()-1)*14
		b.hp=b.maxhp
		b.speed=1.8+.21*wave+.07*(i%3)
		if wave==3 and i==alive-1:
			b.chief=true
			b.maxhp+=116+31*maxi(0,defenders.size()-1)
			b.hp=b.maxhp
			boss_id=b.id
			boss_max=b.maxhp
			boss_hp=b.hp
			b.pos=Vector2(0,-21.8)
			b.home=b.pos
			b.speed=1.66
			next_blast=.65
		sim.beasts[b.id]=b
	for id in defenders: sim.inform(id,"wave_start",[wave])

func kill():
	alive=maxi(0,alive-1)

func boss_cast(sim,dt:float):
	aftershock=maxf(0,aftershock-dt)
	if boss_id<0: return
	var boss=sim.beasts.get(boss_id,{})
	if boss.is_empty() or boss.hp<=0:
		boss_id=-1
		boss_hp=0
		danger_left=0
		return
	boss_hp=boss.hp
	if danger_left>0:
		danger_left=maxf(0,danger_left-dt)
		if danger_left>0: return
		aftershock=.7
		next_blast=3.7
		for p in sim.players.values():
			if p.zone!=town or p.place!=0: continue
			if p.pos.distance_to(danger_at)<=RADIUS:
				if p.shield>0:
					sim.inform(p.id,"ward")
					contribute(p.id)
					continue
				p.hp-=26
				p.flash=.38
				p.combat=sim.clock
				if p.hp<=0:
					sim.port(p,sim.HOME)
					p.hp=sim.maxhp(p.level)
					sim.inform(p.id,"rescued")
			elif p.id==spell_target:
				sim.inform(p.id,"dodge")
		return
	next_blast=maxf(0,next_blast-dt)
	if next_blast>0: return
	var eligible=[]
	for id in defenders:
		if sim.players.has(id) and sim.players[id].place==0 and sim.players[id].zone==town: eligible.append(id)
	if eligible.is_empty(): return
	spell_target=eligible[pattern%eligible.size()]
	danger_at=sim.players[spell_target].pos
	danger_left=FUSE
	pattern+=1
	for id in eligible: sim.inform(id,"step_aside")

func clean(sim):
	boss_id=-1
	boss_hp=0
	boss_max=0
	danger_left=0
	aftershock=0
	spell_target=-1
	for key in sim.beasts.keys():
		if sim.beasts[key].raid: sim.beasts.erase(key)

func finish(sim,win:bool):
	clean(sim)
	retry_roster.clear()
	phase="won" if win else "lost"
	timer=25.0
	alive=0
	for id in defenders:
		if not sim.players.has(id): continue
		var p=sim.players[id]
		if p.place==0 and p.zone==town and (not win or credit.has(id)):
			sim.Story.result(sim,p,town,win)
		if win and credit.has(id) and p.place==0 and p.zone==town:
			p.pending=town
			sim.dirty[id]=true
			sim.inform(id,"town_saved")
		elif win:
			sim.inform(id,"no_credit")
		else:
			if p.place==0 and p.zone==town and p.pending<0: retry_roster[id]=true
			sim.inform(id,"town_lost")
	defenders.clear()
	credit.clear()
	shields.clear()
	resolved.emit(cycle,town,win)

func tick(sim,dt:float):
	if sim.players.is_empty() or phase=="waiting": return
	for target in shields.keys():
		var sources=shields[target]
		for helper in sources.keys():
			sources[helper]-=dt
			if sources[helper]<=0: sources.erase(helper)
		if sources.is_empty(): shields.erase(target)
	timer=maxf(timer-dt,0)
	if phase=="assault":
		boss_cast(sim,dt)
		if hp<=0:
			hp=0
			finish(sim,false)
		elif alive==0:
			clean(sim)
			if wave==ATTACKERS.size(): finish(sim,true)
			else:
				phase="rest"
				timer=BREATHER
		return
	if timer>0: return
	if phase in ["warning","rest"]:
		spawn(sim)
		return
	index=(index+1)%TOWNS.size()
	retry_roster.clear()
	town=TOWNS[index]
	cycle+=1
	wave=0
	hp=WALL
	phase="warning"
	timer=42.0

func advance(b,dt):
	var d=b.pos.distance_to(CRYSTAL)
	if d>1.35:
		b.pos=b.pos.move_toward(CRYSTAL,b.speed*dt)
		var dir=CRYSTAL-b.pos
		b.face=atan2(-dir.x,-dir.y)
	elif b.cd<=0:
		hp=maxi(0,hp-(10 if b.chief else 5))
		b.cd=1.5
		b.flash=.16
