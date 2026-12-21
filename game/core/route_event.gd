extends RefCounted
## One optional exchange per unordered pair of orbits in the current
## system. The save holds a route ticket, never mutable prices or rewards.
## A new leg or landing closes the old ticket without spending any cargo.
const Nav=preload("res://game/core/navigation.gd")
const SKIP:=2
# Symmetric routes, each port can reach all three encounter families.
const LANES:=[
	[-1,0,1,2,0],
	[0,-1,2,0,1],
	[1,2,-1,0,2],
	[2,0,0,-1,1],
	[0,1,2,1,-1]
]
const SIGNALS:=[
	{"name":"熄火矿船","voice":"冷却管裂了，蚌壳能补漏。船底还差点压舱石。","offers":[
		["pearls",1,"chip",2],["stone",3,"credits",55]]},
	{"name":"冷链驿船","voice":"冷柜快满了，换点能当班饭的食材吧。","offers":[
		["cap",2,"eel",2],["meat",2,"spice",2]]},
	{"name":"巡星测站","voice":"下一批样本交给我们，换你挑一份报酬。","offers":[
		["yeast",1,"crystal",2],["relic",1,"credits",180]]}
]


static func _route(s:Dictionary,a:int,b:int)->Dictionary:
	if s.get("mode")!="endless" or s.get("phase")!="space" or not s.world.has("continent"):
		return {}
	if a<0 or b<0 or a==b or a>=Nav.ORBITS or b>=Nav.ORBITS or not s.solar.has("id"):return {}
	var code:="%d-%d-%d"%[s.solar.id,mini(a,b),maxi(a,b)]
	if s.solar.get("contacts",{}).has(code):return {}
	return {"code":code,"origin":a,"port":b,"kind":posmod(int(s.solar.id)+int(LANES[a][b]),SIGNALS.size())}


static func preview(s:Dictionary,destination:int)->Dictionary:
	if s.flight.is_empty() or Nav.busy(s) or s.solar.home==destination:return {}
	return _route(s,s.flight.at,destination)


static func _valid(s:Dictionary)->Dictionary:
	if s.get("flight",{}).is_empty():return {}
	var e:Variant=s.flight.get("contact")
	if not e is Dictionary or not e.get("origin") is int or not e.get("port") is int:return {}
	var expected:=_route(s,e.origin,e.port)
	if expected.is_empty() or e.get("code")!=expected.code or e.get("kind")!=expected.kind:return {}
	if not e.get("leg") is int or not e.get("ready") is bool:return {}
	return e


static func pending(s:Dictionary)->Dictionary:
	var e:=_valid(s)
	if e.is_empty():return {}
	var f:Dictionary=s.flight
	if e.ready:
		if f.at!=e.port or f.legs!=e.leg or Nav.busy(s):return {}
	elif f.at!=e.origin or f.target!=e.port or f.legs+1!=e.leg:return {}
	return e


static func _close(s:Dictionary,e:Dictionary,option:int)->void:
	if not s.solar.has("contacts"):s.solar.contacts={}
	s.solar.contacts[e.code]=option
	s.flight.erase("contact")


static func leave(s:Dictionary)->void:
	var e:=_valid(s)
	if not e.is_empty() and e.ready and s.flight.at==e.port and s.flight.legs==e.leg:
		_close(s,e,SKIP)
	else:
		s.flight.erase("contact")


static func depart(s:Dictionary,index:int)->void:
	# Called only after the fare was accepted. A failed request must leave
	# a prior open offer intact. A jump never gets a planetary contact.
	if s.flight.is_empty() or s.flight.target!=index:return
	leave(s)
	var e:=_route(s,s.flight.at,index)
	if e.is_empty():return
	e.ready=false
	e.leg=s.flight.legs+1
	s.flight.contact=e


static func arrive(s:Dictionary)->void:
	var e:=_valid(s)
	if e.is_empty() or Nav.busy(s):return
	if s.flight.at==e.port and s.flight.legs==e.leg:e.ready=true


static func quote(e:Dictionary,option:int)->Dictionary:
	if option not in [0,1] or e.is_empty():return {}
	var details:Array=SIGNALS[e.kind].offers[option]
	return {"give":details[0],"units":details[1],"gain":details[2],"amount":details[3],
		"cost":{details[0]:details[1]},"reward":{details[2]:details[3]}}


static func respond(game,code:String,option:int)->bool:
	# Resolve against the live manifest. A stale UI click, a repeated input
	# and a save taken during approach cannot trigger a second payment.
	var s:Dictionary=game.s
	var e:=pending(s)
	if option not in [0,1,SKIP] or e.is_empty() or not e.ready or code!=e.code:return false
	var offer:=quote(e,option)
	if option!=SKIP and not game.has(offer.cost):return false
	var actor:String=SIGNALS[e.kind].name
	var note:="已略过"+actor
	if option!=SKIP:
		if not game.pay(offer.cost):return false
		game.give(offer.gain,offer.amount)
		note=actor+"  ·  "+game.cost_text(offer.cost)+"  换得  "+game.cost_text(offer.reward)
	_close(s,e,option)
	if option!=SKIP:
		game.log_line(note)
		game.inc("route_trades")
	game.save_game()
	game.notice(note)
	return true
