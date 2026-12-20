extends "res://game/world/expedition.gd"
## Isolated rehearsal, for tuning the live pilot. Same mount, winch, breathing,
## occlusion, weapon resolver, boss state and damage. Once the tunnel is open
## leave the rest of the planet at rest. Full runs never instantiate this class.
var fast_step:=0


func advance(dt:float,steer:=0,down:=false,reel:=false,mine:=Vector2.ZERO,shot:=Vector2.ZERO,assist:=false)->void:
	var h=reef.parts.get(3)
	if not h or not h.active() or h.task.phase=="channel" or h.cinema():
		super.advance(dt,steer,down,reel,mine,shot,assist)
		return
	if not card.is_empty() or finished or recovering:return
	fast_step+=1
	elapsed+=dt
	_tick_timers(dt)
	_step_body(dt,steer,down,reel)
	if steer:facing=steer
	fauna.rhythm.tick(dt)
	fauna.rhythm.trigger(shot,assist)
	if not shot.is_zero_approx():
		_aim(shot)
		if strike_cooldown<=0. and _discharge():
			var gun:=weapon_stats()
			strike_interval=gun.cooldown
			strike_cooldown=strike_interval
			firing=minf(strike_interval,.20)
			fauna.attack(aim,gun.ranged,assist)
	if not mine.is_zero_approx() and firing<=0.:
		_aim(mine)
		reef.on_drill(self,aim,dt)
	_update_position()
	_breathe(dt)
	support.tick(self,dt,major_combat())
	if field_kit:field_kit.tick(self,dt)
	if hp>0:reef.tick(self,dt)
	if fast_step%5==0:
		view.tick(dt*5.)
		hud.tick(dt*5.)
	if hp<=0:_die()
