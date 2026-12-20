extends "res://game/world/expedition.gd"
## Record player control intentions. The replay presses the same auto-aim
## button and movement keys, including mistakes, even if knockback differs.
var shots:=0
var landed:=0
var lost:=0.
var impacts:=0
var reflected:=0
var tape:Array=[]
var delay:=0
var previous:Array=[]
var events:Array=[]


func hurt(amount:float,source:Vector2,cause:String)->void:
	var before:=hp
	var caught:=reflector.shield>0
	super.hurt(amount,source,cause)
	if not fauna.boss_active:return
	if before>hp:
		impacts+=1
		lost+=before-hp
		events.append([tape.size(),cause,roundi(before-hp)])
	elif caught and reflector.shield==0:
		reflected+=1
		events.append([tape.size(),cause,"偏转"])


func replay(keys:Array)->void:
	jet_held=keys[4]
	var aim_at:Vector2=fauna.assist(Vector2(facing,0)) if keys[3] else Vector2.ZERO
	_commit(1./60,keys,aim_at)


func _commit(dt:float,keys:Array,shot:Vector2)->void:
	var m:Dictionary=fauna.guardian
	var health:int=m.hp
	var prior:=strike_cooldown
	tape.append(keys)
	super.advance(dt,keys[0],keys[1],keys[2],Vector2.ZERO,shot,keys[3])
	if strike_cooldown>prior:
		shots+=1
		if m.hp<health:landed+=1


func advance(dt:float,steer:=0,down:=false,reel:=false,mine:=Vector2.ZERO,
		shot:=Vector2.ZERO,assist:=false)->void:
	if not fauna.boss_active:
		super.advance(dt,steer,down,reel,mine,shot,assist)
		return
	var keys:=[steer,down,reel,assist,jet_held]
	if delay:
		previous.append(keys.duplicate())
		var move:Array=previous.pop_front() if previous.size()>delay else [0,false,false,false,false]
		for i in [0,1,2,4]:keys[i]=move[i]
		jet_held=keys[4]
	_commit(dt,keys,shot)
