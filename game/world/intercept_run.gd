extends "res://game/world/chapter_base.gd"
## A predator following the convoy down the cable. It hunts in the actual
## excavated shaft, without a generated arena or a second hit-point system.
const Art=preload("res://game/world/intercept_run_art.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const Impact=preload("res://game/art/impact_art.gd")
const Voice=preload("res://game/audio/side_audio.gd")
const SUN:=Color("ffbc62")
const SONG:=Color("79ffdd")
const RED:=Color("ff535f")
const VIOLET:=Color("da9aff")
const TITLE:="雷帆螳虾"
const HP:=320
const SPIKE:=7.5
const RANGE:=23.
const TAIL_RADIUS:=10.5
const HEART_RADIUS:=9.
const PARRY_EARLY:=.32
const PARRY_LATE:=.072
const COIL_HEIGHT:=36.
const COIL_HALF:=7.
const COIL_BONUS:=.82
const PHASE:={"watch":"猎航","dive":"破舱钳","roll":"翻身"}
var flash:=0.
var warning:=0.


func active()->bool:
	return not task.is_empty() and not task.get("returning",false)


func _shell()->int:
	return 4 if site.cargo==0 else 3


func _count()->int:
	return 1+int(site.rail)


func valid()->bool:
	if task.is_empty():return true
	if not task.get("phase") is String or not PHASE.has(task.phase):return false
	for key in ["hp","plating","left","turn"]:
		if not task.get(key) is int:return false
	for key in ["elapsed","clock","duration","target"]:
		if not (task.get(key) is float or task.get(key) is int) or not is_finite(task[key]):return false
	if not task.get("assist") is bool or not task.get("returning") is bool:return false
	if task.has("grounded") and (not task.grounded is bool or not task.grounded or task.hp>HP/2):return false
	if task.duration<=0 or task.duration>5 or task.clock<0 or task.clock>task.duration:return false
	if task.elapsed<0 or absf(task.target)>124 or task.turn<0:return false
	if task.has("surface_x") or task.has("surface_y"):
		if task.phase!="watch":return false
		for key in ["surface_x","surface_y"]:
			if not (task.get(key) is int or task.get(key) is float) or not is_finite(task[key]) or absf(task[key])>124:return false
	if task.plating<1 or task.plating>_shell() or task.left<0 or task.left>_count():return false
	if (task.left>0)!=(task.phase=="watch"):return false
	if task.returning:return task.phase=="roll" and task.hp==0 and task.get("choice") in [0,1]
	return task.hp>0 and task.hp<=HP and not task.has("choice")


func visible(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if d.cave.solid(cell.x,cell.y) or not d.surveyed(cell):return false
	var i:int=cell.x+d.cave.half_width+cell.y*d.cave.width
	return i>=0 and i<d.sight.visible.size() and d.sight.visible[i]!=0


func _clear(d,p:Vector2)->bool:
	return visible(d,p) and d.fauna._visible(d.actor,p) and Rect2(d.view.cam,Vector2(480,270)).has_point(p)


func hint()->String:
	if active() and task.hp<=HP/2:
		if task.get("grounded",false) and task.phase=="watch":return "雷帆已过载，记得拦截另一枚电刺。"
		if task.get("grounded",false):return "引雷成功，翻身破绽延长。收绳避钳，上断尾、下击心。"
		if task.phase=="watch":return "等电刺进入金色双钩再截断，修复一层护舱并延长翻身破绽。"
	var aid:="舱前截刺可引雷增伤" if site.cargo==0 else "尽早截刺，鲸歌延长反击"
	var count:="双刺" if site.rail==1 else "电刺"
	return "直射或挥刃截"+count+"。"+aid+"。\n收放绳避扑，或金闪时迎钳点斩。翻身后上断尾、下击心。"


func tip(d,p:Vector2)->String:
	if not active():
		return site.title+"  ·  E 护航" if p.distance_to(anchor)<17 and visible(d,anchor) else ""
	if p.distance_to(head())<28 and visible(d,head()):return TITLE
	if task.phase=="watch" and p.distance_to(spike())<13 and visible(d,spike()):return "电刺  ·  直射或挥刃拦截"
	if p.distance_to(anchor)<16 and visible(d,anchor):
		return "重舱  ·  近处引雷" if site.cargo==0 else "幼鲸  ·  远处鲸歌"
	return ""


func meter()->Dictionary:
	if not active():return {}
	var label:String=PHASE[task.phase]
	if coil_armed():label="双钩间截刺"
	if task.get("grounded",false) and task.phase=="watch":label="拦第二刺"
	if task.get("grounded",false) and task.phase=="roll":label="雷帆过载"
	return {"hp":task.hp,"total":HP,"hunt":"intercept","hunt_title":TITLE,
		"cue":1. - fraction(), "vulnerable":parry_window() or coil_window() or (task.phase == "roll" and task.clock >= .30),
		"trait_name":label,"hunt_hint":hint()}


func use(d,pointer:=Vector2.INF)->bool:
	if not task.is_empty() or d.hp<=0 or d.recovering:return false
	if pointer.is_finite() and pointer.distance_to(anchor)>17:return false
	if d.actor.distance_to(anchor)>29 or not _clear(d,anchor):return false
	if d.fauna.boss_active or d.fauna.hunting() or not d.hearth.task.is_empty():
		d.hint("先结束当前遭遇",1.6)
		return true
	if not d.fauna._visible(anchor,anchor+Vector2.UP*107):
		d.hint("清出泊位上方六米的竖井",1.8)
		return true
	task={"phase":"watch","clock":0.,"duration":1.,"elapsed":0.,"turn":0,
		"hp":HP,"target":0.,"assist":false,"left":0,"plating":_shell(),"returning":false}
	_launch(d)
	if d.weapon_stats().has("mode"):_switch(d)
	return true


func _switch(d)->void:
	if warning>0:return
	warning=1.8
	d.hint("V 切回直射，或换热能刃",1.6)


func _begin(phase:String,span:float)->void:
	task.erase("surface_x")
	task.erase("surface_y")
	task.phase=phase
	task.clock=0.
	task.duration=span


func _launch(d)->void:
	var ascending:bool=task.phase in ["roll","dive"]
	var from:Vector2=head()-anchor if ascending else Vector2.ZERO
	if task.elapsed>0.:task.turn+=1
	task.assist=false
	task.erase("grounded")
	task.left=_count()
	_begin("watch",1.62 if task.hp>HP/2 else 1.28)
	if ascending:
		task.surface_x=from.x
		task.surface_y=from.y
	d.view.ring(head(),VIOLET,29,.38)
	Voice.play(Voice.SHRIMP,"windup",head(),d.actor,-2.)


func fraction()->float:
	return clampf(task.clock/task.duration,0.,1.)


func facing()->int:
	return 1 if (task.turn+site.dock)%2==0 else -1


func head()->Vector2:
	var wave:float=sin(task.elapsed*4.)*facing()
	var start:=Vector2(3.*wave,-84.+3.*sin(task.elapsed*3.))
	var to:=target()
	if task.phase=="watch" and task.has("surface_y") and task.clock<.36:
		return anchor+Vector2(task.surface_x,task.surface_y).lerp(start,smoothstep(0.,.36,task.clock))
	if task.phase=="dive":return (anchor+start).lerp(to,smoothstep(.52,.99,fraction()))
	if task.phase=="roll":
		var belly:=anchor+Vector2(4.*wave,-57.+sin(task.elapsed*4.6)*7.)
		return to.lerp(belly,smoothstep(0.,.34,task.clock))
	return anchor+start


func target()->Vector2:
	return anchor+Vector2(0,task.target)


func second()->bool:
	return site.rail==1 and task.left==1


func coil_armed()->bool:
	return active() and task.phase=="watch" and task.hp<=HP/2 and not task.get("grounded",false)


func coil_window()->bool:
	return coil_armed() and absf(spike().y-(anchor.y-COIL_HEIGHT))<=COIL_HALF


func parry_window()->bool:
	if task.phase!="dive":return false
	var left:float=task.duration-task.clock
	return left<=PARRY_EARLY and left>=PARRY_LATE


func spike()->Vector2:
	var s:=fraction()
	# The second spine hangs back on the opposite claw before it
	# accelerates, instead of duplicating the previous shot immediately.
	if second():s=s*(.73+.27*s)
	var side:=facing()*(1 if task.left==_count() else -1)
	return anchor+Vector2(side*6.*sin(s*TAU),lerpf(-68.,0.,s))


func spot(i:int)->Vector2:
	return head()+Vector2(0,-14. if i==0 else 8.)


func _hit(d,dir:Vector2,travel:float,p:Vector2,r:float)->float:
	if not _clear(d,p):return -1.
	var along:=Fire.intersection(d.actor,dir,travel,p,r)
	if along<0 or not d.fauna._visible(d.actor,d.actor+dir*along):return -1.
	return along


func _arc(d,axis:Vector2,reach:float,p:Vector2,radius:float)->float:
	# Same finite sector as a normal thermal blade. Only its illuminated
	# edge can catch a claw, never a target behind the rock or the pilot.
	if not _clear(d,p):return -1.
	var delta:Vector2=p-d.actor
	var angle:=clampf(axis.angle_to(delta),-Fire.BLADE_HALF,Fire.BLADE_HALF)
	var ray:=axis.rotated(angle)
	var length:=clampf(delta.dot(ray),0.,reach)
	var edge:Vector2=d.actor+ray*length
	if delta.dot(axis)<=0 or p.distance_squared_to(edge)>radius*radius:return -1.
	return delta.length() if d.fauna._visible(d.actor,edge) else -1.


func on_blade(d,direction:Vector2,travel:float)->void:
	if not active() or d.hp<=0 or d.recovering or not direction.is_finite() or direction.is_zero_approx():return
	var gun:Dictionary=d.weapon_stats()
	if gun.id!="blade" or travel<=0 or not is_finite(travel):return
	var reach:=minf(travel,gun.reach)
	var axis:=direction.normalized()
	if task.phase=="watch":
		var dart:=spike()
		if _arc(d,axis,reach,dart,SPIKE)>=0:_return_spike(d,dart)
	elif task.phase=="dive" and parry_window():
		var claw:=head()
		if d.actor.distance_to(target())>RANGE or _arc(d,axis,reach,claw,7.)<0:return
		# A manual press is consumed once across all defenders in a swing.
		# Holding the trigger or using auto-aim can never cancel the slam.
		if not d.fauna.rhythm.spend_edge():return
		var part:=0 if d.actor.y<claw.y else 1
		task.target=clampf(claw.y-anchor.y,-104.,0.)
		_open(d)
		d.view.accent("counter",claw,axis,SUN,.36)
		d.view.ring(claw,SUN,42,.25)
		d.hud.float_text(claw+Vector2(-18*facing(),-15),"截钳",SUN)
		Sound.fx("riposte")
		var counter:=gun.duplicate()
		counter.power=roundi(gun.power*1.5)
		_injure(d,counter,part,axis,claw)
	elif task.phase=="roll" and task.clock>=.30:
		var part:=-1
		var nearest:=INF
		for i in 2:
			var dist:=_arc(d,axis,reach,spot(i),TAIL_RADIUS if i==0 else HEART_RADIUS)
			if dist>=0 and dist<nearest:
				nearest=dist
				part=i
		if part!=-1:_injure(d,gun,part,axis,spot(part))


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if not active() or d.hp<=0 or d.recovering or not direction.is_finite() or direction.is_zero_approx():return
	var gun:Dictionary=d.weapon_stats()
	if not gun.ranged or gun.has("mode"):
		_switch(d)
		return
	if not is_finite(travel) or travel<=0:return
	# Use the exact central segment after terrain and creature interception.
	# No secondary arc, side pellet, trigger edge or through-rock contact.
	var ray:=direction.normalized()
	var span:=minf(travel,gun.reach)
	if task.phase=="watch":
		var dart:=spike()
		if _hit(d,ray,span,dart,SPIKE)>=0:_return_spike(d,dart)
	elif task.phase=="roll" and task.clock>=.30:
		var part:=-1
		var closest:=INF
		for i in 2:
			var at:=_hit(d,ray,span,spot(i),TAIL_RADIUS if i==0 else HEART_RADIUS)
			if at>=0. and at<closest:
				closest=at
				part=i
		if part>=0:_injure(d,gun,part,ray,d.actor+ray*closest)


func _return_spike(d,at:Vector2)->void:
	var bonus:bool=at.y>=anchor.y-COIL_HEIGHT if site.cargo==0 else at.y<anchor.y-COIL_HEIGHT
	var tone:=SUN if site.cargo==0 else SONG
	if coil_window():
		# The two-spine route offers two chances but pays once per lunge.
		# Do not consume the cargo's separate near/far interception bonus.
		task.grounded=true
		var repaired:bool=task.plating<_shell()
		task.plating=mini(_shell(),task.plating+1)
		d.hud.float_text(at+Vector2(16*facing(),-8),"护舱 +1" if repaired else "雷帆过载",SUN)
		d.view.ring(at,SUN,22,.34)
		Sound.fx("riposte")
	if bonus and not task.assist:
		task.assist=true
		d.view.beam(anchor,at,tone,2.6,.25)
		d.view.ring(anchor,tone,39,.41)
		d.hud.float_text(anchor+Vector2(22,-8),"引雷" if site.cargo==0 else "鲸歌",tone)
	d.view.burst(at,tone,6,66.)
	d.view.beam(at,head(),tone,1.9,.18)
	d.view.quake(1.6)
	Voice.play(Voice.SHRIMP,"slash",at,d.actor,-3.)
	task.left-=1
	if task.left>0:
		_begin("watch",1.23 if task.hp>HP/2 else 1.10)
		d.view.ring(spike(),VIOLET,17,.21)
		Voice.play(Voice.SHRIMP,"windup",spike(),d.actor,-3.)
	else:
		task.target=clampf(d.actor.y-anchor.y,-104.,0.)
		_begin("dive",.96 if task.hp>HP/2 else (.93 if site.rail==1 else .81))
		Voice.play(Voice.SHRIMP,"dash",head(),d.actor)


func _injure(d,gun:Dictionary,part:int,axis:Vector2,at:Vector2)->void:
	var base:int=gun.power
	if task.assist and site.cargo==0:base=roundi(base*1.45)
	var n:=mini(base,task.hp)
	if n<=0:return
	task.hp-=n
	flash=.13
	var tone:=SONG if part==0 else SUN
	Impact.hit(d.view,at,axis,gun.id,n,true,task.hp<=0)
	d.view.burst(at,tone,3,55.)
	d.view.quake(1.4)
	d.hud.float_text(at+Vector2(14*facing(),-4),str(n),tone)
	if task.hp>0:Voice.play(Voice.SHRIMP,"impact",at,d.actor,-8.,"armor")
	if task.hp>0:return
	var center:=head()
	d.view.ring(center,tone,68,.65)
	d.view.ring(center,Color.WHITE,35,.32)
	d.view.quake(4.6)
	d.view.burst(at,tone,36,128.)
	if part==0:
		d.view.beam(center,center+Vector2.UP*70,SONG,5.,.31)
		d.hud.float_text(center+Vector2(0,-24),"断尾驱离",SONG)
		Voice.play(Voice.SHRIMP,"dash",center,d.actor)
	else:
		Game.inc("kills")
		d.view.burst(center,RED,35,92.)
		d.hud.float_text(center+Vector2(0,-24),"击穿心脏",SUN)
		Voice.play(Voice.SHRIMP,"death",center,d.actor)
	complete(d,part,part==0)


func _escape(d,text:String)->void:
	task={}
	d.view.burst(anchor,RED,24,82.)
	d.hint(text+"  ·  可在原泊位重试",2.)
	Sound.fx("deny")


func _breach(d)->void:
	task.plating-=1
	d.view.ring(anchor,RED,40,.31)
	d.view.burst(anchor,SUN,22,96.)
	d.view.quake(3.)
	d.hurt(22,anchor,"护送缆过载")
	Voice.play(Voice.SHRIMP,"attack" if task.plating>0 else "break",anchor,d.actor)
	if task.plating<=0:
		_escape(d,"护送缆断裂")
		return
	_launch(d)


func _slam(d)->void:
	var at:=target()
	d.view.burst(at,SUN,24,104.)
	d.view.ring(at,RED,RANGE,.3)
	d.view.quake(3.8)
	Voice.play(Voice.SHRIMP,"impact",at,d.actor)
	if at.distance_to(d.actor)<=RANGE and d.fauna._visible(at,d.actor):
		d.hurt(37,at,TITLE)
		_launch(d)
		return
	_open(d)


func _open(d)->void:
	var at:=target()
	var whale:bool=task.assist and site.cargo==1
	var respite:=.24 if site.rail==1 and task.hp<=HP/2 else 0.
	if task.get("grounded",false):respite+=COIL_BONUS
	_begin("roll",(3.05 if whale else 2.14)+respite)
	d.view.ring(at,SONG,36,.36)
	Voice.play(Voice.SHRIMP,"break",at,d.actor,-5.)


func tick(d,dt:float)->void:
	if not active() or d.recovering:return
	if d.actor.distance_to(anchor)>178.:
		_escape(d,"脱离航道")
		return
	d.fauna.combat=true
	warning=maxf(0.,warning-dt)
	flash=maxf(0.,flash-dt)
	task.elapsed+=dt
	var ready:=parry_window()
	task.clock=minf(task.duration,task.clock+dt)
	if not ready and parry_window():
		d.view.ring(head(),SUN,18,.16)
		Sound.fx("bell")
	if task.clock<task.duration:return
	match task.phase:
		"watch":_breach(d)
		"dive":_slam(d)
		"roll":
			_launch(d)


func rail(d,drop:float)->float:
	if not active() or absf(d.actor.x-anchor.x)>17 or d.actor.y>anchor.y:return drop
	return minf(drop,anchor.y-d.actor.y)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not task.get("returning",false) and Rect2(-48,-56,576,465).has_point(anchor-cam):
		Art.draw(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Art.foreground(self,d,c,cam,t)
