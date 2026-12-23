extends SceneTree
const Rules=preload("res://simulation.gd")
const Book=preload("res://bestiary.gd")
const Battle=preload("res://siege.gd")
var checks=0
var failed=0
func ok(b:bool,msg:String):
	checks+=1
	if not b:
		push_error(msg)
		failed+=1
func _initialize():
	var species={}
	var attacks={}
	var s=Rules.new()
	for b in s.beasts.values():
		species[b.kind]=species.get(b.kind,0)+1
		attacks[Book.POWER[b.kind]]=true
	ok(species.size()==54 and attacks.size()==54 and s.beasts.size()==294,"population")
	for k in Book.COUNT:
		ok(species[k]==(1 if k>=48 else 6),"balanced species")
		var trial=Rules.new()
		trial.add_player(1,"X",{},k%8)
		var p=trial.players[1]
		trial.act(1,"travel",k%12)
		var b=trial.beasts[(k%12)*100+(24 if k>=48 else k/12)]
		p.pos=b.pos
		trial.act(1,"bind",k)
		ok(p.echo==-1,"locked spell")
		trial.damage(p,b,1000)
		ok(p.seen[k]==1 and p.bag[k]==1 and p.echo==k and p.practice[k%8]==20,"learn exact ability")
		trial.act(1,"home")
		trial.act(1,"sell")
		var saved=Rules.restore(JSON.parse_string(JSON.stringify(trial.persisted(1))))
		ok(saved.echo==k and saved.seen[k]==1 and saved.bag[k]==0,"retained after sale")
		var target=trial.nearest(p)
		p.pos=target.pos+Vector2(0,3)
		var old=target.hp
		var primary=p.spell
		trial.act(1,"echo")
		ok(p.spell==primary and p.echo_fx==k and p.echo_cd>0 and p.magic==0 and target.hp<old,"secondary cast %d"%k)
		var count=p.seen[k]
		trial.act(1,"echo")
		ok(p.seen[k]==count,"secondary cooldown")
		trial.act(1,"equip",(p.school*2+2)%16)
		ok(p.spell==primary,"other school not equipped")
	for n in Rules.THRESHOLDS.size():
		var level=Rules.THRESHOLDS[n]
		ok(Rules.rank(str(level))==Rules.TITLES[n],"threshold")
		if level>1: ok(Rules.rank(str(level-1))==Rules.TITLES[n-1],"previous rank")
	var hunt=Rules.new()
	hunt.add_player(1,"Hunter",{})
	for region in Rules.CITIES:
		hunt.act(1,"travel",region)
		hunt.act(1,"accept")
		var hunter=hunt.players[1]
		hunter.pos=hunt.beasts[region*100+1].pos
		hunt.act(1,"hunt")
		var target=hunt.nearest(hunter,true)
		ok(hunter.pos.distance_to(target.pos)<=6.1 and target.kind==region,"hunt chosen quest target")
	var player=Rules.fresh()
	Rules.train(player,100)
	ok(Rules.training(player)>0 and Rules.mastery(player)==2,"class upgrade")
	s.add_player(1,"A",player,2)
	ok(s.players[1].practice[0]==100 and Rules.mastery(s.players[1])==1,"school switch")
	var won=0
	for t in 9:
		ok(s.war.town==3+t and s.war.phase=="warning","town rotation")
		s.act(1,"home")
		s.act(1,"defend")
		ok(s.players[1].zone==t+3,"move to threatened village")
		for step in 1600:
			if step%8==0:
				s.act(1,"attack")
				s.act(1,"spell")
				s.act(1,"echo")
			s.tick(.066)
			if s.war.phase in ["won","lost"]: break
		var p=s.players[1]
		ok(s.war.phase=="won" and p.pending==3+t,"win versus waves")
		if s.war.phase=="won": won+=1
		var funds=p.gold
		var stored=s.persisted(1)
		s.remove_player(1)
		s.add_player(1,"A",stored,2)
		s.act(1,"collect")
		s.act(1,"collect")
		ok(s.players[1].gold==Rules.plus(funds,Battle.PRIZE) and s.players[1].rescues==t+1,"saved claim exactly once")
		s.tick(26.0)
	var none=Rules.new()
	none.add_player(1,"solo",{})
	for i in 910: none.tick(.1)
	ok(none.war.phase=="lost" and none.war.hp==0,"unattended town can fall")
	ok(none.players[1].pending<0,"no free pay")
	var team=Rules.new()
	for i in [1,2,3]:
		team.add_player(i,str(i),{},i)
		team.act(i,"defend")
	for i in 1500:
		if i%8==0:
			team.act(1,"attack")
			team.act(2,"attack")
		team.tick(.066)
		if team.war.phase=="won": break
	ok(team.players[1].pending==3 and team.players[2].pending==3,"party can win")
	ok(team.players[3].pending==-1,"participation required")
	var legacy=Rules.restore({"level":"72","bag":[3,4],"gold":"312","spell":13,"done":[3],"quest":[1]})
	ok(legacy.level=="72" and legacy.school==6 and legacy.bag[0]==3 and legacy.gold=="312" and legacy.bag.size()==54,"previous save")
	print("DEFENSE ",checks," checks / ",failed," errors / ",won," cities saved")
	quit(1 if failed>0 else 0)
