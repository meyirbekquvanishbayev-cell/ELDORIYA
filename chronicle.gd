extends RefCounted
## The server owns each hero's ledger. Each chapter has an offer, an objective
## and a hand-in. Commands include the displayed stage to reject stale taps.
const FIRST=48
const CASH=[55,90,135]
const EXP=[75,110,160]
const PRACTICE=[30,40,60]
const MERCHANT=Vector2(3.78,-.54)
const COMMANDS=["chapter","city_work","caravan","track","town_guard"]
const RUIN=-1
const SUPPLIES=-2
const SAFE=1
const REBUILT=2

static func restore(p,data):
	for name in ["chapters","towns","contracts"]:
		var values=data.get(name,[])
		if not values is Array: continue
		for i in mini(values.size(),p[name].size()):
			if typeof(values[i]) not in [TYPE_INT,TYPE_FLOAT]: continue
			var n=int(values[i])
			match name:
				"chapters": p.chapters[i]=clampi(n,0,9)
				"towns": p.towns[i]=clampi(n,-2,2)
				"contracts": p.contracts[i]=clampi(n,0,3)
	if p.pending>=3 and not data.has("towns"): p.towns[p.pending-3]=SAFE

static func chosen(p,r:int,want_win:bool) -> int:
	for z in [r+3,r+6,r+9]:
		if (p.towns[z-3]>0 if want_win else p.towns[z-3]<0): return z
	return -1

static func result(sim,p,z:int,win:bool):
	record_result(p,z,win)
	sim.dirty[p.id]=true

static func record_result(p,z:int,win:bool):
	if z<3 or z>11: return
	var r=z%3
	if win:
		p.towns[z-3]=SAFE
		if p.chapters[r]==4: p.chapters[r]=5
	elif p.towns[z-3]!=SUPPLIES:
		p.towns[z-3]=RUIN

static func killed(sim,p,b):
	if b.raid: return
	var z=b.zone
	var r=z%3
	if p.chapters[r]==1 and b.kind==FIRST+r:
		p.chapters[r]=2
	elif p.chapters[r]==7 and b.kind==FIRST+3+r:
		p.chapters[r]=8
	if z>=3 and p.towns[z-3]==RUIN and b.kind==z:
		p.towns[z-3]=SUPPLIES
		sim.inform(p.id,"wood_ready")
	if b.kind==FIRST+3+r:
		for i in [r,r+3,r+6]:
			if p.contracts[i]==1:
				p.contracts[i]=2
				sim.inform(p.id,"bounty_done")
				break

static func visit(sim,p,z:int):
	p.zone=z
	sim.port(p,sim.HOME)
	sim.dirty[p.id]=true

static func track(sim,p,k:int) -> bool:
	if k<FIRST or k>=54: return false
	var b=sim.beasts[(k-FIRST)*100+24]
	if b.hp<=0:
		sim.inform(p.id,"rare_wait",[maxi(1,ceili(b.revive))])
		return false
	p.zone=b.zone
	sim.port(p,b.pos+Vector2(0,4.75))
	p.mark=b.id
	sim.dirty[p.id]=true
	return true

static func work(sim,p,z:int):
	if z<3 or z>11: return
	var condition=p.towns[z-3]
	if condition==RUIN:
		var target={}
		for b in sim.beasts.values():
			if b.zone==z and b.kind==z and not b.raid and b.hp>0:
				target=b
				break
		if target.is_empty():
			sim.inform(p.id,"no_monster")
			return
		p.zone=z
		sim.port(p,target.pos+Vector2(0,4.2))
		p.mark=target.id
		sim.dirty[p.id]=true
	elif condition==SUPPLIES:
		p.towns[z-3]=REBUILT
		visit(sim,p,z)
		if p.chapters[z%3]==4: p.chapters[z%3]=5
		sim.inform(p.id,"fixed")

static func rally(sim,p,r,z=-1):
	var war=sim.war
	if p.pending>=3:
		sim.inform(p.id,"take_first")
		return false
	var mismatch=war.town!=z if z>=3 else war.town%3!=r
	if war.defenders.size()>0 and mismatch:
		sim.inform(p.id,"busy_war")
		return false
	if war.defenders.is_empty() and (mismatch or not war.open() or war.phase in ["rest","assault"]):
		if war.phase=="lost" and not war.retry_roster.is_empty():
			sim.inform(p.id,"busy_war")
			return false
		war.clean(sim)
		war.retry_roster.clear()
		war.town=z if z>=3 else r+3
		war.index=war.town-3
		war.wave=0
		war.alive=0
		war.hp=war.WALL
		war.cycle+=1
		war.timer=3.
		war.phase="warning"
	p.first_wait=false
	war.accept(sim,p.id)
	return war.defenders.has(p.id)

static func step(sim,p,r,stage):
	if r<0 or r>2 or stage!=p.chapters[r] or stage>=9: return
	if stage in [2,5,8]:
		var chapter=stage/3
		visit(sim,p,r if chapter==0 else r+3)
		p.chapters[r]+=1
		sim.gain(p,EXP[chapter],CASH[chapter])
		sim.train(p,PRACTICE[chapter])
		sim.inform(p.id,"chapter_paid",[chapter+1,CASH[chapter],EXP[chapter]])
	elif stage in [0,1,6,7]:
		if track(sim,p,FIRST+r+(3 if stage>=6 else 0)): p.chapters[r]=7 if stage>=6 else 1
	elif stage in [3,4]:
		var saved=chosen(p,r,true)
		var ruins=chosen(p,r,false)
		if saved>=3:
			p.chapters[r]=5
			visit(sim,p,saved)
			sim.inform(p.id,"previous_win")
		elif ruins>=3:
			p.chapters[r]=4
			work(sim,p,ruins)
			sim.dirty[p.id]=true
		elif rally(sim,p,r): p.chapters[r]=4

static func contract(sim,p,z,shown):
	if z<3 or z>11 or p.towns[z-3]<=0: return
	var i=z-3
	if p.contracts[i]!=shown: return
	if shown in [0,1]:
		for slot in [i%3,i%3+3,i%3+6]:
			if slot!=i and p.contracts[slot] in [1,2]:
				sim.inform(p.id,"finish_caravan")
				return
		if track(sim,p,FIRST+3+z%3): p.contracts[i]=1
	elif shown==2:
		p.contracts[i]=3
		visit(sim,p,z)
		sim.gain(p,85,70)
		sim.inform(p.id,"caravan_paid")

static func handle(sim,p,cmd,arg):
	if arg<0 or arg>119 or p.place not in [0,3]: return
	match cmd:
		"town_guard":
			if arg>=3 and arg<=11: rally(sim,p,arg%3,arg)
		"track": track(sim,p,arg)
		"chapter": step(sim,p,arg/10,arg%10)
		"city_work":
			if arg/10>=3 and p.towns[arg/10-3]==-(arg%10): work(sim,p,arg/10)
		"caravan": contract(sim,p,arg/10,arg%10)
