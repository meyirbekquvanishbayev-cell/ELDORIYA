extends SceneTree
const S=preload("res://simulation.gd")
const Side=preload("res://room.gd")
const Net=preload("res://session.gd")
var runs=0
var failures=0
func check(ok,why):
	runs+=1
	if not ok:
		failures+=1
		push_error(why)
func pair():
	var s=S.new()
	s.add_player(1,"Knight",{},0)
	s.add_player(2,"Light",{},7)
	for n in [1,2]: s.act(n,"defend")
	s.act(2,"equip",15)
	s.tick(3.1)
	return s
func _initialize():
	var s=pair()
	s.act(2,"spell")
	check(s.players[1].shield>0. and s.war.credit.is_empty(),"preemptive shield")
	s.war.contribute(1)
	check(s.war.credit.has(2),"support counted when ally contributes")
	var room=Side.new()
	var id="profile"
	s.players[2].hp=27
	var point=s.players[2].pos
	room.disconnect_guest(s,2,id)
	s.remove_player(2)
	check(not s.war.credit.has(2) and not s.war.defenders.has(2),"old peer removed")
	s.tick(.5)
	s.add_player(4,"Renamed",room.seats[id].data,0)
	check(room.reconnect(s,4,id),"reconnect")
	var p=s.players[4]
	check(p.school==7 and p.spell==15 and p.hp==27 and p.pos==point,"no rejoin to heal or switch")
	check(p.magic>0 and s.war.credit.has(4) and s.war.defenders.has(4),"credit and clocks")
	check(not room.reconnect(s,4,id),"once only")
	for earned in [true,false]:
		for win in [true,false]:
			s=pair()
			room=Side.new()
			s.war.resolved.connect(room.settle)
			if earned: s.war.contribute(2)
			s.players[2].chapters[0]=4
			room.disconnect_guest(s,2,id)
			s.remove_player(2)
			s.war.finish(s,win)
			check(room.seats.is_empty(),"clear after resolution")
			if win and not earned:
				check(room.unsaved.is_empty(),"no idle prize")
				continue
			check(room.unsaved.has(id),"record while away")
			var data=room.unsaved[id]
			check(data.towns[0]==(1 if win else -1),"merchant / workshop")
			check(data.chapters[0]==(5 if win else 4),"active plot")
			s.add_player(5,"Guest",data,7)
			check(s.players[5].pending==(3 if win else -1),"pending result")
			for j in 3: s.act(5,"collect")
			check(s.players[5].gold==("180" if win else "0"),"no repeat claim")
	s=pair()
	room=Side.new()
	s.war.contribute(2)
	room.disconnect_guest(s,2,id)
	s.remove_player(2)
	s.war.cycle+=1
	s.add_player(7,"New round",room.seats[id].data,7)
	check(not room.reconnect(s,7,id) and not s.war.credit.has(7),"stale session")
	s=pair()
	s.act(2,"spell")
	s.tick(3.2)
	s.war.contribute(1)
	check(not s.war.credit.has(2),"expired shield")
	var net=Net.new()
	for i in range(3,9): s.add_player(i,"Player "+str(i),{},i%8)
	var f=s.snapshot(1)
	f.party=room.roster(s)
	var packet=net.wire(f)
	check(packet.size()<=net.PACKET_BYTES*8,"frame can be transported")
	check(net.unpack(packet).party==f.party and f.party.size()==8,"public roster")
	net.free()
	print("Room and absence tests ",runs," checks, ",failures," failures")
	quit(1 if failures else 0)
