extends RefCounted
## The host owns reconnect records. Private profile keys never enter public frames.
const Rules=preload("res://simulation.gd")
var seats={}
var unsaved={}
const TIMERS=["magic","echo_cd","dash","cd","shield","snare"]

func disconnect_guest(s,id,file):
	var p=s.players[id]
	var w=s.war
	if not w.open() or not w.defenders.has(id) or p.zone!=w.town or p.place!=0 or p.pending>=0: return
	var entry={"cycle":w.cycle,"zone":w.town,"earned":w.credit.has(id),"time":s.clock,
		"pos":p.pos,"hp":p.hp,"face":p.face,"data":s.persisted(id),"hits":{},"targeted":w.spell_target==id}
	for key in TIMERS: entry[key]=p[key]
	for b in s.beasts.values():
		if b.raid and b.hp>0 and b.hit.has(id): entry.hits[b.id]=b.hit[id]
	seats[file]=entry

func reconnect(s,id,file):
	if not seats.has(file): return false
	var entry=seats[file]
	seats.erase(file)
	var w=s.war
	if entry.cycle!=w.cycle or entry.zone!=w.town or not w.open(): return false
	var p=s.players[id]
	if p.pending>=0: return false
	p.zone=w.town
	s.port(p,entry.pos)
	p.face=entry.face
	p.hp=clampi(entry.hp,1,Rules.maxhp(p.level))
	p.combat=s.clock
	p.school=entry.data.school
	p.spell=entry.data.spell
	for key in TIMERS: p[key]=maxf(0.,entry[key]-(s.clock-entry.time))
	for bid in entry.hits:
		if s.beasts.has(bid) and s.beasts[bid].hp>0 and s.clock-entry.hits[bid]<12.:
			s.beasts[bid].hit[id]=entry.hits[bid]
	w.defenders[id]=true
	if entry.earned: w.credit[id]=true
	if entry.targeted and w.danger_left>0: w.spell_target=id
	s.inform(id,"seat_credit" if entry.earned else "seat_back",[maxi(1,w.wave)])
	return true

func settle(cycle,town,win):
	# If the wave ends while a player is away, keep an unclaimed award.
	# Never grant gold here. Only the existing collect action can pay it out.
	for file in seats.keys():
		var entry=seats[file]
		seats.erase(file)
		if entry.cycle!=cycle or entry.zone!=town or (win and not entry.earned): continue
		var data=entry.data
		Rules.Story.record_result(data,town,win)
		if win: data.pending=town
		unsaved[file]=data

func roster(s):
	var rows=[]
	for p in s.players.values():
		var state=0
		if s.war.defenders.has(p.id):
			state=2 if s.war.credit.has(p.id) else 1
			if p.zone!=s.war.town or p.place!=0: state=4
		if p.pending>=3: state=3
		rows.append([p.id,p.nick,p.school,p.zone,p.hp,Rules.maxhp(p.level),state,p.shield>0,p.level])
	return rows
