extends SceneTree
const S=preload("res://simulation.gd")
const Session=preload("res://session.gd")
var count=0
var failed=0
func check(ok,note):
	count+=1
	if not ok:
		failed+=1
		push_error(note)
func slay(s,p,kind):
	check(s.beasts.has(p.mark),"objective marked")
	if p.mark<0: return
	var b=s.beasts[p.mark]
	check(b.kind==kind and b.zone==p.zone,"expected species "+str(kind))
	check(s.nearest(p).id==p.mark and p.pos.distance_to(b.pos)<=S.REACH,"reachable from tracking point")
	s.damage(p,b,999)
	check(p.mark==-1,"tracking cleared on victory")
func submit(s,p,r,stage):
	var before=int(p.gold)
	s.act(1,"chapter",r*10+stage)
	s.act(1,"chapter",r*10+stage)
	check(p.chapters[r]==stage+1 and int(p.gold)==before+S.Story.CASH[stage/3],"pay only once")
func begin_story(s,p,r):
	s.act(1,"chapter",r*10+2)
	check(p.gold=="0","cannot skip chapters")
	s.act(1,"chapter",r*10)
	check(p.chapters[r]==1,"first hunt active")
	slay(s,p,48+r)
	check(p.seen[48+r]>0 and p.chapters[r]==2,"wild reward")
	var restored=S.restore(JSON.parse_string(JSON.stringify(s.persisted(1))))
	check(restored.chapters[r]==2 and restored.seen[48+r]==1,"save between kill and turn-in")
	submit(s,p,r,2)
	s.act(1,"chapter",r*10+3)
	check(s.war.defenders.has(1) and p.zone%3==r and p.chapters[r]==4,"correct defence")
func chapter(r,win):
	var s=S.new()
	s.add_player(1,"Test",{},2)
	var p=s.players[1]
	s.war.phase="waiting"
	begin_story(s,p,r)
	var z=s.war.town
	var i=z-3
	if win:
		for n in 1900:
			if n%8==0:
				for cmd in ["attack","spell","echo"]: s.act(1,cmd)
			s.tick(.066)
			if s.war.phase in ["won","lost"]: break
		check(s.war.phase=="won" and s.war.wave==3,"waves complete")
		check(p.pending==z and p.towns[i]==1,"shop and prize")
		s.act(1,"home")
		s.act(1,"collect")
	else:
		for n in 1100:
			s.tick(.066)
			if s.war.phase=="lost": break
		check(p.towns[i]==-1 and p.pending==-1,"ruin after defeat")
		s.act(1,"caravan",z*10)
		check(p.contracts[i]==0,"blocked until rebuilt")
		s.act(1,"city_work",z*10+2)
		check(p.towns[i]==-1,"cannot skip supplies")
		s.act(1,"home")
		s.act(1,"sell")
		check(p.bag[48+r]==0,"guild trades even when ruined")
		s.act(1,"chapter",10*r+4)
		slay(s,p,z)
		check(p.towns[i]==-2,"work in progress")
		s.act(1,"city_work",10*z+2)
		check(p.towns[i]==2,"reopened")
	check(p.chapters[r]==5,"second objective")
	submit(s,p,r,5)
	s.act(1,"caravan",z*10)
	check(p.contracts[i]==1,"trade contract")
	s.act(1,"chapter",10*r+6)
	slay(s,p,51+r)
	check(p.contracts[i]==2 and p.chapters[r]==8,"joint hunt")
	submit(s,p,r,8)
	var money=int(p.gold)
	for n in 2: s.act(1,"caravan",z*10+2)
	check(p.contracts[i]==3 and int(p.gold)==money+70,"single trader payment")
	var old=s.persisted(1)
	var restored=S.restore(JSON.parse_string(JSON.stringify(old)))
	for key in ["chapters","towns","contracts","bag","seen"]:
		check(restored[key]==p[key],"save restores "+key)
	check(restored.chapters[r]==9,"all chapters")
func powers():
	for k in range(48,54):
		var s=S.new()
		s.add_player(1,"Hero",{})
		s.add_player(2,"Ally",{})
		var p=s.players[1]
		var ally=s.players[2]
		s.act(1,"track",k)
		var b=s.beasts[p.mark]
		ally.zone=p.zone
		ally.pos=p.pos
		ally.hp=5
		ally.snare=1.
		p.seen[k]=1
		s.act(1,"bind",k)
		var pack=[b]
		for j in 4:
			var extra=s.beasts[p.zone*100+j]
			extra.pos=b.pos+Vector2(.4*(j+1),.04)
			pack.append(extra)
		b.hp=500
		b.maxhp=500
		var origin=b.pos
		s.act(1,"echo")
		var prev=b.hp
		check(prev<500 and p.echo_cd>0 and p.echo_fx==k,"spell damage")
		match k:
			48:
				check(p.mist>3.99,"mist")
				ally.zone=11
				b.hit.clear()
				s.tick(.1)
				check(b.pos==b.home,"invisible to wild monsters")
			49:
				b.pos=p.ice_spot+p.ice_n*.35
				check(S.Rare.held(s,b,p.pos),"wall blocks an incoming enemy")
				b.pos+=p.ice_n.orthogonal()*5.
				check(not S.Rare.held(s,b,p.pos),"clear of wall")
			50: check(b.pos.distance_to(origin)>3.5,"push")
			51: check(ally.hp==45 and ally.snare==0.,"shared heal")
			52:
				var struck=0
				for n in pack:
					if n.root>0: struck+=1
				check(struck==4,"chain capped at four")
			53:
				for j in 40: S.Rare.step(s,p,.1)
				check(b.hp==prev-64,"four pulses")
		for j in 41: S.Rare.step(s,p,.1)
		check(p.mist==0 and p.frost==0 and p.ember==0,"all effects expire")
		var oldhp=p.hp
		S.Rare.wild_cast(s,b,p)
		check(p.hp<oldhp and b.surge>0,"wild casting")
		ally.zone=p.zone
		var net=Session.new()
		var frame=net.unpack(net.wire(s.snapshot(2)))
		check(frame.allies[0].size()==29 and frame.mobs[0].size()==13 and frame.me.chapters==ally.chapters,"peer round trip")
		net.free()
func _initialize():
	var old=S.fresh()
	for name in ["towns","chapters","contracts"]: old.erase(name)
	old.seen.resize(48)
	old.bag.resize(48)
	old.relic=2
	old.pending=4
	old.seen[47]=3
	var next=S.restore(old)
	check(next.relic==2 and next.seen[47]==3 and next.seen[53]==0 and next.towns[1]==1,"0.6 -> 0.7")
	for r in 3:
		chapter(r,true)
		chapter(r,false)
	var sim=S.new()
	sim.add_player(1,"A",{})
	sim.add_player(2,"B",{})
	sim.act(1,"town_guard",11)
	sim.act(2,"town_guard",3)
	check(sim.war.town==11 and sim.war.defenders.size()==1,"no stealing a live event")
	sim.act(2,"town_guard",11)
	check(sim.war.defenders.size()==2,"join same defence")
	for arg in [-1,120,2147483647]:
		for cmd in S.Story.COMMANDS: sim.act(2,cmd,arg)
	check(sim.players[2].zone==11,"invalid requests ignored")
	powers()
	print("Stories, trade, defence, cooperative spells and legacy saves ",count," checks / ",failed," failures")
	quit(1 if failed else 0)
