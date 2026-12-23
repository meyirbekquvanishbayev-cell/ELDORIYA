extends SceneTree
const Rules=preload("res://simulation.gd")
var count=0
var failed=0
func check(v,reason):
	count+=1
	if not v:
		failed+=1
		push_error(reason)
func _initialize():
	var s=Rules.new()
	s.add_player(1,"Arslan",{})
	var p=s.players[1]
	check(p.level=="1","start")
	s.act(1,"accept")
	check(p.quest[0]==0,"guild quest")
	for i in 2:
		s.act(1,"attack")
		s.tick(.55)
	check(p.bag[0]==1 and p.quest[0]==1,"loot")
	s.act(1,"sell")
	s.act(1,"sell")
	check(p.gold=="25" and p.xp==50 and p.bag[0]==0,"sale once")
	s.act(1,"claim")
	s.act(1,"claim")
	check(p.level=="2" and p.xp==0 and p.gold=="70","100 XP first level")
	s.act(1,"accept")
	check(Rules.quest_size(p,0)==2,"repeating")
	for z in [1,2]:
		s.act(1,"travel",z)
		s.act(1,"accept")
		check(p.zone==z and p.quest[z]==0,"local quest")
		for i in 5:
			s.act(1,"attack")
			s.tick(.55)
		check(p.bag[z]==1 and p.quest[z]==1,"kingdom hunt")
		s.act(1,"claim")
		check(p.done[z]==1,"quest payout")
	s.act(1,"home")
	s.act(1,"travel",0)
	check(p.quest[0]==0 and p.bag[1]==1 and p.bag[2]==1,"quest retained on travel")
	s.act(1,"sell")
	check(p.bag.max()==0 and p.gold=="290","trade across kingdoms")
	p.pos=Vector2(15,15)
	p.bag[0]=1
	s.act(1,"sell")
	check(p.bag[0]==1,"trade distance")
	var empty=Rules.restore({})
	empty.level="9".repeat(96)
	Rules.gain(empty,Rules.need(empty.level))
	check(empty.level=="1"+"0".repeat(96) and Rules.rank(empty.level)=="∞","unbounded level increment")
	var copy=Rules.restore(JSON.parse_string(JSON.stringify(empty)))
	check(copy.level==empty.level,"level save")
	check(Rules.plus("9345555",12345)=="9357900","counters")
	p.pos=Vector2.ZERO
	s.tick(20)
	check(s.beasts[0].hp>0,"respawn")
	s.add_player(2,"Friend",{})
	s.players[2].quest[0]=0
	s.act(2,"attack")
	s.act(1,"attack")
	check(s.players[2].bag[0]==1 and p.bag[0]==2,"two credits")
	check(s.players[2].quest[0]==1 and p.quest[0]==1,"two tasks")
	s.move(1,Vector2(5,0))
	s.tick(0.1)
	check(p.pos.x<=0.741 and p.pos.x>0,"max speed")
	s.remove_player(2)
	check(s.players.size()==1,"leave")
	for z in Rules.CITIES:
		var region=Rules.new()
		region.add_player(1,"Vis",{})
		region.act(1,"travel",z)
		region.act(1,"accept")
		var u=region.players[1]
		for i in 5:
			region.act(1,"attack")
			region.tick(.6)
		check(u.quest[z]==1 and u.bag[z]==1,"zone %d kill"%z)
		region.act(1,"claim")
		region.act(1,"sell")
		check(u.bag[z]==0 and u.done[z]==1 and u.level=="2","zone %d payout"%z)
	for magic in Rules.COOLDOWN.size():
		var session=Rules.new()
		session.add_player(1,"Elf",{},magic/2)
		var h=session.players[1]
		h.hp=21
		h.pos=Vector2(0,-1)
		session.act(1,"equip",magic)
		session.act(1,"spell")
		check(h.effect==magic and h.magic>0 and (h.shield>0 or h.hp>21 or h.pos!=Vector2(0,-1) or session.beasts[0].hp<52),"cast %d"%magic)
		var last=session.beasts[0].hp
		session.act(1,"spell")
		check(session.beasts[0].hp==last,"cooldown")
	for origin in Rules.CITIES:
		for side in 4:
			s.act(1,"travel",origin)
			p.pos=Rules.GATES[side]*.9
			s.move(1,Rules.GATES[side].normalized())
			s.tick(.24)
			if (origin==0 and side==0) or (origin==3 and side==2):
				check(p.place==Rules.Valley.WOODS and p.zone==origin,"forest gate %d"%origin)
				continue
			check(p.place==0 and p.zone==Rules.neighbor(origin,side) and p.pos==Rules.HOME,"gate %d %d"%[origin,side])
		for b in Rules.LAIRS:
			check(Rules.resolve(b,s.buildings[origin])==b,"unblocked monster")
	print("RULES ",count," checks / ",failed," errors")
	quit(1 if failed else 0)
