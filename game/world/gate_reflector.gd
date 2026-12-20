extends RefCounted
## Two prisms built into the gate chamber. They only accept a deliberate
## interaction in the last part of a telegraph. The guardian's call sign
## is kept with the shield so a second attack can never borrow a parry.
const Art=preload("res://game/world/gate_reflector_art.gd")
const Endurance=preload("res://game/world/gate_endurance.gd")
const LIGHT:=Color("71ffec")
const GOLD:=Color("ffbf54")
const COOL:=6.8
const WINDOW:=.64
const LEASE:=1.86
const REACH:=80.
var cooldown:=0.
var shield:=0.
var arm:=0
var sequence:=0
var pattern:=""
var burst:=0.
var impact:=Vector2.ZERO


static func valid(s:Dictionary)->bool:
	if not s.dive.has("reflector"):return true
	if s.phase!="dive" or not s.world.get("journey",false):return false
	var save:Variant=s.dive.reflector
	if not save is Dictionary or save.size()!=5:return false
	for k in ["cooldown","shield"]:
		if not (save.get(k) is float or save.get(k) is int) or not is_finite(save[k]):return false
	if save.cooldown<=0 or save.cooldown>COOL or save.shield<0 or save.shield>LEASE:return false
	if save.shield>save.cooldown or not save.get("arm") is int or save.arm not in [-1,1]:return false
	if not save.get("sequence") is int or save.sequence<0 or not save.get("pattern") is String:return false
	return save.pattern.length()<=48


func setup(_d,saved:Dictionary)->void:
	cooldown=saved.get("cooldown",0.)
	shield=saved.get("shield",0.)
	arm=saved.get("arm",0)
	sequence=saved.get("sequence",0)
	pattern=saved.get("pattern","")
	burst=0.


func packed()->Dictionary:
	if cooldown<=0.:return {}
	return {"cooldown":cooldown,"shield":shield,"arm":arm,"sequence":sequence,"pattern":pattern}


func present(d)->bool:
	return d.fauna.boss_active and not d.fauna.guardian.is_empty() and d.hp>0 and not d.recovering and Game.s.world.get("journey",false) and d.combat_tuning.is_empty()


func point(d,side:int)->Vector2:
	return d.center_of(d.cave.vault+Vector2i(3*side,-2))


func visible(d,side:int)->bool:
	var cell:Vector2i=d.cave.vault+Vector2i(3*side,-2)
	if d.cave.solid(cell.x,cell.y) or not d.surveyed(cell):return false
	var k:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return k>=0 and k<d.sight.visible.size() and d.sight.visible[k]!=0


func near(d,side:int)->bool:
	var pos:=point(d,side)
	return d.actor.distance_squared_to(pos)<=REACH*REACH and visible(d,side) and d.fauna._visible(d.actor,pos)


func charging(d)->int:
	if cooldown>0. or not present(d):return 0
	var m:Dictionary=d.fauna.guardian
	if m.state!="charge" or m.get("brace",false):return 0
	var sign_x:=1 if (int(m.round)+int(m.pattern=="laser"))%2 else -1
	return sign_x if visible(d,sign_x) else -sign_x


func ready(d)->bool:
	var side:=charging(d)
	return side!=0 and d.fauna.guardian.timer<=WINDOW and d.fauna.guardian.timer>0 and near(d,side)


func tip(d,p:Vector2)->String:
	if not present(d):return ""
	for side in [-1,1]:
		if not visible(d,side) or p.distance_to(point(d,side))>15.:continue
		if shield>0:return "偏转护弧  ·  可挡本轮一次直击"
		if cooldown>0:return "棱镜回充  ·  %.1f 秒"%cooldown
		if charging(d)==side and not near(d,side):return "移到发光棱镜四米内"
		return "偏转棱镜  ·  亮青时按 E\n抵消一次直击，趁地压前偏转可换气修复。\n击中后换位也能续航。躲开共鸣和致命地压。"
	return ""


func use(d,pointer:=Vector2.INF)->bool:
	if not ready(d):return false
	var side:=charging(d)
	var pos:=point(d,side)
	if pointer.is_finite() and pos.distance_to(pointer)>15.:return false
	var m:Dictionary=d.fauna.guardian
	arm=side
	shield=LEASE
	cooldown=COOL
	sequence=m.round
	pattern=m.pattern
	d.view.beam(pos,d.actor,LIGHT,2.6,.24)
	d.view.ring(pos,LIGHT,25,.36)
	d.view.ring(d.actor,GOLD,20,.22)
	Sound.fx("seal")
	return true


func _same(d)->bool:
	if not present(d):return false
	var m:Dictionary=d.fauna.guardian
	return m.state in ["charge","strike"] and m.round==sequence and m.pattern==pattern


func block(d,amount:float,source:Vector2,cause:String)->bool:
	if shield<=0. or amount<=0. or not _same(d):return false
	if d.fauna.guardian.state!="strike":return false
	# These are the only direct hits issued by the chamber guardians.
	# Leave resonance, terrain, projectiles from other mobs and fire alone.
	if cause!="吞掘突袭" and cause!="遭遇"+d.fauna.boss_name():return false
	shield=0.
	Endurance.reflect(d)
	burst=.38
	impact=d.actor.direction_to(source)
	if impact.is_zero_approx():impact=Vector2(arm,0)
	d.view.ring(d.actor,LIGHT,37,.32)
	d.view.burst(d.actor+impact*10.,LIGHT,20,95.)
	d.hud.float_text(d.actor+Vector2.UP*21,"偏转",LIGHT)
	Sound.fx("bell")
	return true


func tick(d,dt:float)->void:
	if cooldown<=0.:return
	burst=maxf(0.,burst-dt)
	cooldown=maxf(0.,cooldown-dt)
	if shield>0.:shield=maxf(0.,shield-dt) if _same(d) else 0.


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if present(d):Art.paint(self,d,c,cam,t)
	if d.fauna.boss_active:Endurance.draw(d,c,cam,t)
