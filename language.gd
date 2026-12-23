extends RefCounted
const Data=preload("res://words.gd")
const Rules=preload("res://simulation.gd")
const CODES=["uz","ru","en"]
var lang=0

func t(key:String, args:Array=[]) -> String:
	var row=Data.WORDS.get(key,[key,key,key])
	var text=row[lang]
	return text if args.is_empty() else text%args

func item(key:String, i:int) -> String:
	return t(key+str(i))

func power(k:int) -> String:
	if k<0: return t("echo_none")
	if k>=48: return item("special",k-48)
	return item("school",Rules.Book.element(k))+" · "+item("form",Rules.Book.form(k))

func status(d) -> String:
	match d.phase:
		"warning","rest": return t(d.phase,[d.time])
		"assault": return t("assault",[d.wave,d.alive])
	return t(d.phase)
func format_event(key:String, args:Array) -> String:
	if key=="learned": return t(key,[power(args[0]),args[1]])
	if key=="drop":
		return t(key,[item("loot",args[0]),args[1]])
	return t(key,args)

func identify(text:String) -> String:
	var line=text.strip_edges().to_lower().replace("’","").replace("‘","").replace("'","").replace("ʻ","").replace("`","")
	for k in range(48,54):
		for name in Data.WORDS["monster"+str(k)]:
			if line.contains(name.to_lower().replace("‘","").replace("’","")): return "rare"+str(k)
	var topics={
		"story":["hikoya","bob ","истори","главу","глава","story","chapter"],
		"merchant":["savdogar","karvon","tiklash","восстанов","торговец","торговц","караван","trader","rebuild","merchant","caravan"],
		"rare":["noyob","редк","rare"],
		"road":["yol","gori","tumor","sandiq","ustaxona","koprik","пещер","мост","сундук","амулет","bridge","cave","amulet","chest"],
		"rescue":["qutqar","himoya","hujum","kristal","спас","защищ","защит","напад","save the city","rescue","invasion","defend"],
		"rank":["daraja","unvon","tajriba","level","lvl","rank","xp","уров","ранг","опыт","прокач"],
		"trade":["xalta","olja","qancha","sot","narx","pul","oltin","savdo","tanga","loot","sell","price","value","gold","trade","bag","добыч","сколько","прода","торг","золот","цен","сумк"],
		"quest":["vazifa","kvest","topshiriq","ish bor","nima qil","mukofot","quest","mission","task","work","job","reward","задан","квест","наград","работ","делать"],
		"spell":["sehr","sexr","afsun","jodu","sehir","sexir","spell","magic","cast","маг","заклин","чары"],
		"beast":["maxlu","mahlu","hayvon","ajdar","jang","bori","monster","fight","dragon","wolf","beast","kill","чудов","монстр","бой","убить","дракон"],
		"city":["shahar","shaxar","qayer","qirollik","gildiya","city","town","where","realm","kingdom","guild","город","где","королев","гильд"],
		"bye":["rahmat","raxmat","xayr","goodbye","bye","thank","спасибо","пока"],
		"hello":["salom","assalom","kimsan","isming","qalesan","hello","hi ","who","your name","привет","драств","кто","зовут","как дела"]
	}
	if line in ["hi","hey","hii"]: return "hello"
	for topic in topics:
		for word in topics[topic]:
			if line.contains(word): return topic
	for i in Rules.CITIES:
		for label in Data.WORDS["city"+str(i)]:
			if line.contains(label.to_lower().replace("‘","").replace("’","")): return "city"+str(i)
	return "help"

func answer(topic:String,p:Dictionary,guide:bool=false) -> String:
	var z=p.zone
	var r=int(z)%3
	if topic.begins_with("rare"):
		var k=clampi(topic.substr(4).to_int(),48,53) if topic.length()>4 else 48+z%6
		return t("rare_answer",[item("city",k-48),item("monster",k),power(k)])
	if topic.begins_with("city"):
		if topic.length()>4: z=clampi(topic.substr(4).to_int(),0,Rules.CITIES-1)
		return t("a_city",[item("city",z),item("realm",z%3),item("guild",z)])
	match topic:
		"story": return t("save_counted") if p.chapters[r]==9 else item("tale",r+3*(p.chapters[r]/3))
		"merchant": return t("trader_answer")
		"road": return t("road_answer")
		"hello":
			if guide: return t("ranger_hi",[p.nick,item("guide",r)])
			return t("greeting",[p.nick,item("keeper",r),item("guild",z)])
		"rank": return t("a_rank",[p.level,Rules.rank(p.level),Rules.need(p.level)-p.xp])
		"trade": return t("a_trade",Rules.sale(p))
		"spell": return t("a_spell",[item("class",p.school),Rules.mastery(p),Rules.Book.COUNT-p.seen.count(0)])
		"rescue": return t("mission_hint")
		"beast": return t("a_beast",[item("monster",z),item("loot",z),Rules.PRICES[z]])
		"quest":
			if p.quest[z]<0: return t("a_quest",[item("monster",z),Rules.quest_size(p,z)])
			if p.quest[z]<Rules.quest_size(p,z): return t("a_current",[item("monster",z),Rules.quest_size(p,z)-p.quest[z]])
			return t("a_end")
		"bye": return t("a_bye",[p.nick])
	return t("a_help")
