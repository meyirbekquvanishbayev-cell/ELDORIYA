extends RefCounted
# Count rendered frames against wall time, including stalls. Only sample active play.
const LENGTH=900
var running=false
var values=[]
var fast=0
var total=0
var last=-1
var elapsed=0
var frames=0
var quality=false

func begin(light:bool):
	quality=light
	values=[]
	total=0
	fast=0
	running=true
	suspend()

func suspend():
	last=-1
	elapsed=0
	frames=0

func frame(now:int) -> bool:
	if not running: return false
	if last<0:
		last=now
		return false
	elapsed+=maxi(0,now-last)
	last=now
	frames+=1
	if elapsed<1000000: return false
	while elapsed>=1000000 and values.size()<LENGTH:
		values.append(frames)
		total+=frames
		if frames>=30: fast+=1
		frames=0
		elapsed-=1000000
	running=values.size()<LENGTH
	return true

func load_record(data):
	if not data.get("fps") is Array: return
	begin(bool(data.get("light",true)))
	running=false
	for x in data.fps.slice(0,LENGTH):
		if not (x is int or x is float): continue
		var value=clampi(int(x),0,1000)
		values.append(value)
		total+=value
		if value>=30: fast+=1

func record():
	return {"fps":values,"light":quality,"completed":values.size()==LENGTH,"pass":values.size()==LENGTH and fast*100>=95*LENGTH}

func stats():
	var size=values.size()
	return [str(size),"%.1f"%(100.*fast/maxi(size,1)),"%.1f"%(float(total)/maxi(size,1))]
