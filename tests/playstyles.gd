extends SceneTree
const R=preload("res://simulation.gd")
func _initialize():
	for school in 8:
		var wins=0
		var lowest=999
		var largest=0
		for z in 9:
			var sim=R.new()
			sim.war.index=z
			sim.war.town=z+3
			sim.add_player(1,"Arslan",{},school)
			sim.act(1,"defend")
			if school==4: sim.act(1,"equip",9)
			var p=sim.players[1]
			for i in 1700:
				if i%8==0 and sim.war.phase=="assault":
					sim.act(1,"attack")
					sim.act(1,"spell")
					sim.act(1,"echo")
				sim.tick(.066)
				if sim.war.phase in ["won","lost"]: break
			lowest=mini(lowest,sim.war.hp)
			if p.pending==z+3:
				wins+=1
				sim.act(1,"collect")
				assert(p.gold=="180" and p.rescues==1 and sim.mastery(p)>1)
				var copy=sim.persisted(1)
				sim.remove_player(1)
				sim.add_player(1,"B",copy,(school+2)%8)
				var p2=sim.players[1]
				assert(p2.echo==p.echo and p2.seen==p.seen and p2.practice[school]==p.practice[school] and sim.mastery(p2)==1)
				sim.remove_player(1)
				sim.add_player(1,"C",copy,school)
				assert(sim.mastery(sim.players[1])==sim.mastery(p))
				largest=maxi(largest,p.level.to_int())
		print("School ",school," starter victories ",wins,"/9, min HP of crystal ",lowest," highest character level ",largest)
	quit()
