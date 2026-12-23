extends Node
# Small, locally synthesized cues. No network audio assets.
var bank={}
var pool=[]
var cursor=0
var songs=[]
var combat=false
var enabled=true
var mixture=0.0
var loudness=0.0
func _ready():
	if DisplayServer.get_name()!="headless":
		for theme in [preload("res://assets/dawn.ogg"),preload("res://assets/siege.ogg")]:
			var music=AudioStreamPlayer.new()
			theme.loop=true
			music.stream=theme
			music.volume_db=-60
			add_child(music)
			songs.append(music)
			music.play()
	for i in 4:
		var player=AudioStreamPlayer.new()
		add_child(player)
		pool.append(player)
	bank["alarm"]=_tone([139,104,69],.85,.132)
	bank["combo"]=_tone([196,294,392,588,784,1175],.83,.102)
	bank["dash"]=_tone([733,493,349,184],.18,.077)
	bank["press"]=_tone([390,578],.083,.075)
	bank["hit"]=_tone([201,105],.15,.14)
	bank["magic"]=_tone([440,658,988],.38,.105)
	bank["loot"]=_tone([587,880,1175],.34,.10)
	bank["prize"]=_tone([392,494,587,784],.58,.12)
func _tone(notes:Array,duration:float,loud:float):
	var sound=AudioStreamWAV.new()
	sound.mix_rate=22050
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	var bytes=PackedByteArray()
	var count=int(sound.mix_rate*duration)
	bytes.resize(count*2)
	for i in count:
		var t=float(i)/sound.mix_rate
		var v=0.0
		for j in notes.size():
			var elapsed=t-duration*.50*j/notes.size()
			if elapsed<0: continue
			var phase=TAU*elapsed*notes[j]
			v+=(sin(phase)+.29*sin(phase*2.008))*minf(1,elapsed*170)*exp(-7*elapsed/duration)
		bytes.encode_s16(i*2,int(32766*v*loud*(1.0-float(i)/count)))
	sound.data=bytes
	return sound
func play_cue(key):
	if DisplayServer.get_name()=="headless" or pool.is_empty(): return
	cursor=(cursor+1)%pool.size()
	var node=pool[cursor]
	node.stream=bank[key]
	node.play()

func _process(dt):
	if songs.size()!=2: return
	mixture=move_toward(mixture,1. if combat else 0.,dt*.73)
	loudness=move_toward(loudness,.41 if enabled else .0001,dt*.53)
	songs[0].volume_db=linear_to_db(maxf(.0001,loudness*sqrt(1.-mixture)))
	songs[1].volume_db=linear_to_db(maxf(.0001,loudness*sqrt(mixture)))

func shutdown():
	for node in songs+pool:
		node.stop()
		node.stream=null
	songs.clear()
	pool.clear()
	bank.clear()

func _exit_tree():
	shutdown()
