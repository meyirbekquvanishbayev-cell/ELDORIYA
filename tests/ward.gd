extends SceneTree
const Rules=preload("res://simulation.gd")
func trial():
	var s=Rules.new()
	s.add_player(1,"A",{},1)
	s.act(1,"defend")
	s.war.wave=2
	s.war.spawn(s)
	s.tick(.7)
	assert(s.war.danger_left>2 and s.war.spell_target==1)
	return s
func _initialize():
	var s=trial()
	var p=s.players[1]
	for i in 19: s.tick(.1)
	assert(p.hp==100)
	for i in 6: s.tick(.1)
	assert(p.hp==74)
	s=trial()
	for i in 28:
		s.move(1,Vector2(1,0) if i<8 else Vector2.ZERO)
		s.tick(.1)
	assert(s.players[1].hp==100)
	s=trial()
	s.players[1].shield=3.
	for i in 25: s.tick(.1)
	assert(s.players[1].hp==100 and s.war.credit.has(1))
	s=Rules.new()
	s.add_player(1,"A",{},0)
	p=s.players[1]
	s.act(1,"spell")
	assert(p.echo==0 and p.link_time>3.)
	s.act(1,"echo")
	assert(p.links==1 and p.burst>0 and p.awakened and p.shield>0.)
	s=Rules.new()
	s.add_player(1,"A",{},0)
	s.act(1,"spell")
	s.tick(4.5)
	s.act(1,"echo")
	assert(s.players[1].links==0)
	s=Rules.new()
	s.add_player(1,"A",{},1)
	s.add_player(2,"B",{},2)
	s.act(1,"spell")
	s.act(2,"spell")
	assert(s.players[1].links==1 and s.players[2].links==1)
	assert(s.persisted(1).links==1 and s.players[1].shield>1. and s.players[2].shield>1.)
	print("Warden telegraph, dodge, block, damage, solo link, timeout and co-op link OK")
	quit(0)
