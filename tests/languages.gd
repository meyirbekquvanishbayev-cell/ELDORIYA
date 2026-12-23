extends SceneTree
const Lang=preload("res://language.gd")
const Sim=preload("res://simulation.gd")
func _initialize():
	var l=Lang.new()
	var sim=Sim.new()
	sim.add_player(1,"Arslan",{})
	var p=sim.players[1]
	var cases=[["Salom","Привет","Hi"],["Qancha oltin","Сколько золота","Sell loot"],["Vazifa","Работа","Quest"],["Daraja","Уровень","Level"],["Sehr","Магия","Spells"],["Shaharni qutqarish","Защита города","Save the city"]]
	for i in 3:
		l.lang=i
		for index in cases.size():
			var topic=l.identify(cases[index][i])
			assert(topic==["hello","trade","quest","rank","spell","rescue"][index])
		for z in Sim.CITIES:
			p.zone=z
			for job in [-1,0,1]:
				p.quest[z]=job
				for topic in ["hello","trade","quest","rank","spell","rescue","beast","city","bye","help"]:
					assert(l.answer(topic,p).length()>12)
			for key in ["guild","monster","city","loot"]: assert(l.item(key,z)!=key+str(z))
		var unique={}
		for k in Sim.Book.COUNT:
			for key in ["monster","loot"]: assert(l.item(key,k)!=key+str(k))
			unique[l.power(k)]=true
		assert(unique.size()==54)
		for label in ["monster","loot"]:
			var names={}
			for k in 54: names[l.item(label,k)]=true
			assert(names.size()==54)
		for k in range(48,54):
			assert(l.answer(l.identify(l.item("monster",k)),p).contains(l.power(k)))
		assert(l.answer(l.identify(["Hikoya","История","Story"][i]),p)==l.item("tale",2))
		assert(l.answer(l.identify(["savdogar","торговец","trader"][i]),p)==l.t("trader_answer"))
		for s in 16:
			assert(l.item("spell",s).length()>2 and l.item("desc",s).length()>3)
	print("Dialogues and labels OK for all 3 languages and 12 cities")
	quit(0)
