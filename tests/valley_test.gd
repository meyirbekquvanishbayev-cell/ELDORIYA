extends SceneTree
const Sim=preload("res://simulation.gd")
const V=Sim.Valley
const Net=preload("res://session.gd")
var count=0
var failed=0
func check(v,why):
	count+=1
	if not v:
		failed+=1
		if failed<8: push_error(why)
func sweep(sim,p,move:Vector2,frames:int):
	for n in frames:
		sim.move(p.id,move)
		sim.tick(1./30)
func run_auto(sim,p) -> int:
	var n=0
	while p.auto_walk!=0 and n<900:
		sim.tick(1./30)
		n+=1
	return n
func _initialize():
	var sim=Sim.new()
	sim.war.phase="waiting"
	sim.add_player(1,"Road",{})
	var p=sim.players[1]
	var enc=Net.new()
	sim.act(1,"craft")
	sim.act(1,"treasure")
	check(p.relic==0 and p.gold=="0","remote reward")
	for r in [V.BRIDGE,V.TUNNEL]:
		for lap in 10:
			for z in [0,3]:
				check(p.zone==z and p.place==0,"departure")
				sim.act(1,"road",r)
				check(p.auto_walk==r and p.place==V.WOODS,"woodland")
				var n=run_auto(sim,p)
				if V.near_box(p):
					check(r==V.TUNNEL and p.relic==0,"first visit")
					for i in 5: sim.act(1,"treasure")
					sim.act(1,"craft")
					check(p.relic==1 and p.gold=="60" and p.xp==40,"one reward only")
					var q=enc.unpack(enc.wire(sim.snapshot(1)))
					check(q.me.relic==1 and q.me.place==V.CAVE,"cave wire")
					sim.act(1,"auto")
					n+=run_auto(sim,p)
				check(p.zone==3-z and p.place==0 and n<800 and n>220,"route %d lap %d from %d frames %d at %s place %s"%[r,lap,z,n,p.pos,p.place])
	print("Route laps, 10 round trips on each route, failures ",failed)
	sim.act(1,"building")
	check(p.place==V.HALL and V.near_master(p),"guild interior")
	sim.act(1,"craft")
	sim.act(1,"accept")
	check(p.relic==1 and p.quest[0]==0,"guild desk")
	sim.act(1,"outside")
	sim.act(1,"travel",3)
	sim.act(1,"building")
	check(p.place==V.SMITHY and V.near_master(p),"workshop")
	for j in 3: sim.act(1,"craft")
	check(p.relic==2 and p.gold=="60","craft without duplication")
	var save=sim.persisted(1)
	sim.remove_player(1)
	sim.add_player(1,"Road",JSON.parse_string(JSON.stringify(save)))
	p=sim.players[1]
	check(p.relic==2 and p.zone==3 and p.place==0 and p.gold=="60","reload crafted")
	var b=sim.beasts[300]
	sim.act(1,"attack")
	check(b.maxhp-b.hp==36,"crafted damage")
	sim.act(1,"road",2)
	sweep(sim,p,Vector2(0,1),15)
	check(p.auto_walk==0 and p.place==V.WOODS,"joystick takes control")
	sim.act(1,"auto")
	run_auto(sim,p)
	check(p.zone==0 and p.place==0,"resume bridge")
	sim.add_player(2,"Peer",{"zone":3})
	sim.act(1,"road",0)
	sim.act(2,"road",0)
	check(sim.snapshot(1).allies.size()==1 and sim.snapshot(2).mobs.is_empty(),"both ends share the same road")
	sweep(sim,p,Vector2.UP,118)
	check(p.place==V.WOODS and absf(p.pos.y)<V.BANK,"manual crossing on deck")
	sweep(sim,p,Vector2.LEFT,22)
	check(p.pos.x>=-V.HALF_DECK-.0001,"rail collision")
	sweep(sim,p,Vector2.UP,61)
	sweep(sim,p,Vector2.LEFT,54)
	sweep(sim,p,Vector2.DOWN,14)
	check(p.place==V.CAVE,"manual cave")
	check(sim.snapshot(1).allies.is_empty() and sim.snapshot(1).mobs.is_empty(),"separate instances")
	if p.place==V.CAVE:
		p.pos=V.CHEST+Vector2.DOWN*2
		sim.act(1,"treasure")
		check(p.relic==2 and p.gold=="60" and p.xp==40,"box stays empty")
		sim.act(1,"outside")
	sim.act(1,"travel",3)
	sim.act(1,"building")
	sim.war.phase="assault"
	sim.war.defenders[1]=true
	sim.war.credit[1]=true
	sim.war.finish(sim,true)
	check(p.pending==-1 and p.place==V.SMITHY,"no reward inside")
	enc.free()
	print("Valley checks ",count," failures ",failed)
	quit(1 if failed else 0)
