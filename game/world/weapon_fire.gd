extends RefCounted
## Snapshot the targets for one swing or volley. A segmented guardian may
## enter a ray several times but takes a single hit. Pellets against a shared
## target resolve together, leaving one weak-point number and one loot roll.
const Arsenal=preload("res://game/world/arsenal.gd")
const BLADE_HALF := 1.15


static func attack(f, direction: Vector2, ranged: bool, assisted: bool) -> void:
	if direction.is_zero_approx():return
	direction=direction.normalized()
	var d=f.dive
	var id:String=Game.s.weapon
	# The original ranged flag on a direct shot call is still used by
	# cutscenes and training fixtures, independently of the active hand.
	if ranged!=(id!="blade"):id="pulse" if ranged else "blade"
	var gun:Dictionary=d.weapon_stats(id)
	if gun.has("mode"):
		d.projectiles.launch(d,gun,direction,assisted)
		return
	var origin:Vector2=d.actor
	var precise:=id=="pulse"
	var targets: Array=[]
	var hits: Array=[]
	var walls:={}
	var lines:=PackedVector2Array()
	var extent:float=gun.reach+(gun.chain_distance if id=="arc" else 0.0)*(gun.count-1)
	for m in f.mobs:
		var use_ellipse: bool = m.kind != "boss" and not m.has("hunt") and not f.MidBosses.is_midboss(m)
		if m.kind != "boss" and not m.has("hunt"):
			var hb: Dictionary = f.hitbox(m)
			var max_reach: float = extent + maxf(24.0, float(hb.r) + 12.0)
			if origin.distance_squared_to(hb.center) > max_reach * max_reach:
				continue
			if use_ellipse:
				if m.kind == "hound" and m.state == "tunnel":
					continue
				var center: Vector2 = hb.center
				var head_pt := Vector2(center.x, center.y - float(hb.ry) * 0.55)
				if precise:
					if not (f._target_exposed(m, center) or f._target_exposed(m, m.p) or f._target_exposed(m, head_pt)):
						continue
				else:
					if not (f._target_visible(m, center, origin) or f._target_visible(m, m.p, origin) or f._target_visible(m, head_pt, origin)):
						continue
				targets.append({"m": m, "p": center, "r": float(hb.r), "rx": float(hb.rx), "ry": float(hb.ry)})
				continue
		for part in f._targets(m,ranged):
			var center:=Vector2(part.x,part.y)
			# Test the exposed rim of a partly covered body. The centre
			# must still be on screen and in live fog-of-war visibility.
			if m.kind!="boss":
				if precise and not m.has("hunt"):
					if not (f._target_exposed(m,center) or f._target_exposed(m, m.p)):continue
				elif not (f._target_visible(m,center,origin) or (not m.has("hunt") and f._target_visible(m, m.p, origin))):continue
			if part.z>0:targets.append({"m":m,"p":center,"r":part.z,"rx":part.z,"ry":part.z})
	var chain: Dictionary = gun.get("gem_chain", {})
	var bursts := maxi(1, int(chain.get("bursts", 1)))
	if not ranged:
		for _b in bursts:
			_swing(f,gun,origin,direction,targets,hits,lines,assisted)
			if bool(chain.get("backfire", false)):
				_swing(f,gun,origin,-direction,targets,hits,lines,assisted)
		if hits.is_empty() and "fracture" in d:
			d.fracture.contact(d,gun,origin,origin+direction*gun.reach,.05,walls)
	else:
		var count:int = gun.count if (id == "scatter" or int(chain.get("count_add", 0)) > 0) else 1
		var spread:float = gun.spread if gun.spread > 0.0 else (0.14 if count > 1 else 0.0)
		var base_dir := direction
		# Seeker homing gem gently bends base aim toward nearest visible enemy within 32 deg!
		if bool(chain.get("homing", false)) and not targets.is_empty():
			var best_ang := 0.56
			var seek_dir := base_dir
			for tg in targets:
				var to_t: Vector2 = tg.p - origin
				if to_t.length() > gun.reach + float(tg.get("r", 0.0)) or to_t.is_zero_approx(): continue
				var ang := absf(base_dir.angle_to(to_t))
				if ang < best_ang and (f._visible(origin, tg.p) or (tg.m.kind != "boss" and f._visible(origin, tg.m.p))):
					best_ang = ang
					seek_dir = to_t.normalized()
			base_dir = seek_dir
		for b_i in bursts:
			var burst_shift := (float(b_i) - float(bursts - 1) * 0.5) * 0.07
			for i in count:
				var bias:=0.0 if count==1 else lerpf(-spread,spread,float(i)/(count-1))
				var axis:=base_dir.rotated(bias + burst_shift)
				if _ray(f,gun,origin,axis,targets,hits,lines,assisted,precise) and "fracture" in d:
					d.fracture.contact(d,gun,origin,origin+axis*gun.reach,.5 if precise else .05,walls)
				# Ricochet wall bounce extra segment!
				var bounces := int(chain.get("bounces", 0))
				if bounces > 0 and lines.size() >= 2:
					var wall_pt: Vector2 = lines[lines.size() - 1]
					var bounce_dir := Vector2(-axis.x, axis.y)
					if absf(axis.y) > absf(axis.x): bounce_dir = Vector2(axis.x, -axis.y)
					_ray(f, gun, wall_pt - axis * 2.0, bounce_dir, targets, hits, lines, assisted, false)
			if bool(chain.get("backfire", false)):
				_ray(f,gun,origin,-base_dir,targets,hits,lines,assisted,false)
			if bool(chain.get("boomerang", false)) and lines.size() >= 2:
				var far_pt: Vector2 = lines[lines.size() - 1]
				_ray(f,gun,far_pt,-base_dir,targets,hits,lines,assisted,false)
		if id=="arc" and not hits.is_empty():
			_chain(f,gun,targets,hits,lines,assisted)
	resolve(f,gun,hits,origin)
	if not ranged and "convoy" in d:d.convoy.on_blade(d,direction,gun.reach)
	if not ranged and "wilds" in d:d.wilds.on_blade(d,direction,gun.reach)
	if not ranged and "reef" in d:d.reef.on_blade(d,direction,gun.reach)
	# Signals listen to the resolved primary ray. A non-piercing hit
	# shortens it even when that hit killed the blocker. Side pellets
	# and secondary lightning arcs must not switch a different track.
	if ranged and "saga" in d and lines.size() >= 2:
		var middle:=mini(lines.size() / 2 - 1, int(gun.count)/2 if id=="scatter" else 0)
		var ray:=lines[middle*2+1]-lines[middle*2]
		if not ray.is_zero_approx():
			d.saga.on_shot(d,ray.normalized(),ray.length())
			if "convoy" in d:d.convoy.on_shot(d,ray.normalized(),ray.length())
			if "wilds" in d:d.wilds.on_shot(d,ray.normalized(),ray.length())
			if "reef" in d:d.reef.on_shot(d,ray.normalized(),ray.length())
	if not walls.is_empty():d.fracture.apply(d,gun,walls)
	Sound.fx({"blade":"swing","pulse":"shoot","scatter":"blast","lance":"charge","arc":"seal"}[id])
	if d.view.has_method("weapon_fx"):
		d.view.weapon_fx(gun,direction,lines)
	elif ranged:
		var beam_col: Color = chain.get("tint", Arsenal.TINT[id]) if not gun.get("gems", []).is_empty() else Arsenal.TINT[id]
		for i in range(0,lines.size(),2):
			d.view.beam(lines[i],lines[i+1],beam_col,1.35 if bool(chain.get("giant",false)) else 1.0,.18)
	else:
		d.view.slash(origin,direction,gun.reach)

## Ordinary hitscan and delayed contacts share damage, defensive reactions,
## module healing and gem triggers. One continuous charge can only proc once.
static func resolve(f,gun:Dictionary,hits:Array,origin:Vector2,spent:=false)->bool:
	# A projectile keeps its launch interval, even after swapping hands.
	# The same volley applies to gem procs; rocks and bombs have none.
	var previous:float=f.volley_period
	var old_rank:int=f.volley_rank
	f.volley_rank=clampi(gun.get("level",1),1,4)
	f.volley_period=gun.cooldown
	var result:=_apply(f,gun,hits,origin,spent)
	f.volley_period=previous
	f.volley_rank=old_rank
	return result


static func _apply(f,gun:Dictionary,hits:Array,origin:Vector2,spent:bool)->bool:
	var d=f.dive
	var id:String=gun.id
	var ranged:bool=gun.ranged
	var dealt:=false
	var plume:bool=not spent and "partner" in d and d.partner.combo(ranged)
	var confirmed:=[]
	for hit in hits:
		var m:Dictionary=hit.m
		var before:=int(m.hp)
		if before<=0:continue
		# Retain the last segment for the guardian's independent hit
		# validation and for any gem resonance on that exact plate.
		var source:Vector2=hit.flash if id=="arc" else origin
		hit.contact_origin=source if gun.has("mode") else Vector2.INF
		# The hit list is built from actual visible colliders. A counter can
		# spend only one button edge and never scales the socket's base power.
		var perfect:bool=not ranged and f.rhythm.claim(m)
		var damage:int=hit.power
		if ranged and m.kind!="boss" and id in ["pulse","arc","lance"] and origin.distance_to(hit.at)>96.0:
			damage=maxi(1,roundi(float(damage)*0.78))
		if plume:damage+=maxi(1,roundi(damage*.25))
		if perfect and m.exposed<=0.0 and not m.get("cracked",false):
			damage+=maxi(1,roundi(damage*.40))
		f._damage(m,damage,ranged,false,not ranged,hit.at,hit.contact_origin)
		var loss:=before-int(m.hp)
		if loss>0:
			dealt=true
			hit.before=before
			confirmed.append(hit)
			if perfect:f.rhythm.counter(d,m,hit.at)
			if m.hp<=0:f.rhythm.defeat(d,m,hit.at)
			var axis:Vector2=hit.get("axis",Vector2.ZERO)
			if axis.is_zero_approx():axis=origin.direction_to(hit.at)
			preload("res://game/art/impact_art.gd").hit(d.view,hit.flash,axis,
				id,loss,m.kind=="boss" or m.get("elite",0)>0,m.hp<=0,perfect or loss>damage)
	if dealt and gun.has("mode") and id=="arc":
		var contact:Vector2=confirmed[0].flash
		Sound.fx("lash_crack",clampf((contact.x-d.actor.x)/180,-1,1))
	if spent:return dealt
	if dealt and "partner" in d:d.partner.strike(d,ranged,confirmed[0].flash)
	preload("res://game/world/gem_strike.gd").resolve(f,gun,confirmed)
	if dealt and id=="pulse" and Game.s.weapon=="pulse" and not gun.has("mode") and "reef" in d:
		d.reef.gun.strike(f,gun,confirmed,Game.Reef.loadout(Game.s))
	if dealt and gun.heal>0.0 and d.siphon_timer<=0.0 and d.hp>0.0 and d.hp<d.hp_max:
		var amount:=minf(d.hp_max-d.hp,gun.heal)
		d.hp+=amount
		d.siphon_timer=Arsenal.REPAIR_DELAY
		d.hud.float_text(origin+Vector2(-5,-18),"+%d" % ceili(amount),Arsenal.TINT.siphon)
		d.view.ring(origin,Arsenal.TINT.siphon,16,.30)
	return dealt


static func _entry(hits: Array, mob: Dictionary) -> Dictionary:
	for hit in hits:
		if is_same(hit.m,mob):return hit
	return {}


static func _record(hits: Array, target: Dictionary, power: int, flash:=Vector2.INF,
		axis:=Vector2.ZERO) -> void:
	# A head hit cannot add damage to a plate on the other side of the
	# body. Group pellets at their own collider, then take one best group.
	var hit:=_entry(hits,target.m)
	if hit.is_empty():
		hit={"m":target.m,"power":0,"at":target.p,"totals":{}}
		hits.append(hit)
	var amount:=int(hit.totals.get(target.p,0))+power
	hit.totals[target.p]=amount
	if amount>hit.power:
		hit.at=target.p
		hit.flash=flash if flash.is_finite() else target.p
		hit.axis=axis
		hit.power=amount


static func _line(d, lines: PackedVector2Array, a: Vector2, b: Vector2, ranged: bool, assisted:bool) -> void:
	lines.append(a)
	lines.append(b)
	if "flora" in d and d.flora:
		d.flora.strike(d,a,b,ranged,assisted)
	if "harvest" in d and d.harvest:
		d.harvest.hit(d,a,b,ranged)


static func _point_in_ellipse(p: Vector2, center: Vector2, rx: float, ry: float) -> bool:
	var dx := (p.x - center.x) / maxf(1.0, rx)
	var dy := (p.y - center.y) / maxf(1.0, ry)
	return dx * dx + dy * dy <= 1.0


static func _swing(f, gun:Dictionary, origin:Vector2, direction:Vector2,
		targets:Array, hits:Array, lines:PackedVector2Array, assisted:bool) -> void:
	# Distance to a closed circular sector. A glancing hit is valid only
	# when the rendered fan touches a real body, including the arc's ends.
	var contacts: Array=[]
	var reach := float(gun.reach)
	for t in targets:
		var rx: float = float(t.get("rx", t.r))
		var ry: float = float(t.get("ry", t.r))
		var delta: Vector2 = t.p - origin
		var angle := clampf(direction.angle_to(delta), -BLADE_HALF, BLADE_HALF)
		var axis := direction.rotated(angle)
		var closest := origin + axis * clampf(delta.dot(axis), 0.0, reach)
		var hit_pt := Vector2.INF
		var hit_ang := absf(angle)
		var hit_dist := delta.length() - float(t.r)
		if _point_in_ellipse(closest, t.p, rx, ry):
			hit_pt = closest
		elif not is_equal_approx(rx, ry) or float(t.r) > 12.0:
			var best_d := INF
			for k in 5:
				var a_off := lerpf(-BLADE_HALF, BLADE_HALF, float(k) / 4.0)
				var ray_dir := direction.rotated(a_off)
				var d_hit := intersection_ellipse(origin, ray_dir, reach, t.p, rx, ry)
				if d_hit >= 0.0 and d_hit < best_d:
					best_d = d_hit
					hit_pt = origin + ray_dir * d_hit
					hit_ang = absf(a_off)
					hit_dist = d_hit
		if not hit_pt.is_finite():
			continue
		if not f._visible(origin, hit_pt):
			continue
		var is_segmented: bool = t.m.kind == "boss" or t.m.has("hunt")
		if is_segmented:
			if not f._visible(origin, t.p):
				continue
		elif not (f._visible(hit_pt, t.p) or f._visible(hit_pt, t.m.p)):
			continue
		contacts.append({"t": t, "angle": hit_ang, "distance": hit_dist})
	contacts.sort_custom(func(a,b):
		return a.distance<b.distance if is_equal_approx(a.angle,b.angle) else a.angle<b.angle)
	for contact in contacts:
		if _entry(hits,contact.t.m).is_empty():_record(hits,contact.t,gun.power)
	_line(f.dive,lines,origin,origin+direction*reach,false,assisted)


## First entry of a finite ray into a target. Aim assist changes direction
## only. In particular it cannot silently widen a shot or extend its range.
static func intersection(origin:Vector2, direction:Vector2, length:float, center:Vector2, radius:float) -> float:
	var delta:=center-origin
	var projection:=delta.dot(direction)
	var lateral:=delta.cross(direction)
	var chord_sq:=radius*radius-lateral*lateral
	if chord_sq<0:return -1.0
	var half_chord:=sqrt(chord_sq)
	if projection+half_chord<0 or projection-half_chord>length:return -1.0
	return maxf(0.0,projection-half_chord)


## Exact ray-ellipse entry distance in [0, length], matching intersection() when rx == ry.
static func intersection_ellipse(origin: Vector2, direction: Vector2, length: float,
		center: Vector2, rx: float, ry: float) -> float:
	if is_equal_approx(rx, ry):
		return intersection(origin, direction, length, center, rx)
	var inv_rx := 1.0 / maxf(1.0, rx)
	var inv_ry := 1.0 / maxf(1.0, ry)
	var ro := Vector2((origin.x - center.x) * inv_rx, (origin.y - center.y) * inv_ry)
	var rd := Vector2(direction.x * inv_rx, direction.y * inv_ry)
	var a := rd.length_squared()
	if a <= 0.0000001:
		return -1.0
	var c := ro.length_squared() - 1.0
	if c <= 0.0:
		return 0.0
	var b := ro.dot(rd)
	var disc := b * b - a * c
	if disc < 0.0:
		return -1.0
	var sqrt_d := sqrt(disc)
	var t0 := (-b - sqrt_d) / a
	var t1 := (-b + sqrt_d) / a
	if t1 < 0.0 or t0 > length:
		return -1.0
	return maxf(0.0, t0)


static func _ray(f, gun: Dictionary, origin: Vector2, direction:Vector2,
		targets:Array, hits:Array, lines:PackedVector2Array, assisted:bool, precise:=false) -> bool:
	var phasing := bool(gun.get("gem_chain", {}).get("phase", false))
	var tip:Vector2 = (origin + direction * gun.reach) if phasing else (f.dive.rope.clip(origin,origin+direction*gun.reach,f.SENSOR) if precise else f._trace(origin,direction,gun.reach))
	var length:=origin.distance_to(tip)
	var contacts: Array=[]
	for t in targets:
		var rx: float = float(t.get("rx", t.r))
		var ry: float = float(t.get("ry", t.r))
		var distance := intersection_ellipse(origin, direction, length, t.p, rx, ry)
		if distance < 0.0:
			continue
		var hit_pt := origin + direction * distance
		if not phasing:
			if not f._visible(origin, hit_pt):
				continue
			if t.m.kind != "boss" and not t.m.has("hunt"):
				if not (f._visible(hit_pt, t.p) or f._visible(hit_pt, t.m.p)):
					continue
		contacts.append({"t": t, "distance": distance})
	contacts.sort_custom(func(a,b):return a.distance<b.distance)
	var seen: Array=[]
	for contact in contacts:
		if not _entry(seen,contact.t.m).is_empty():continue
		seen.append(contact.t)
		_record(hits,contact.t,gun.power,origin+direction*contact.distance,direction)
		if seen.size()>gun.pierce:
			tip=origin+direction*contact.distance
			break
	_line(f.dive,lines,origin,tip,true,assisted)
	return seen.size()<=gun.pierce


static func _chain(f,gun:Dictionary,targets:Array,hits:Array,lines:PackedVector2Array, assisted:bool) -> void:
	while hits.size()<gun.count:
		var start:Vector2=hits.back().at
		var shortest:float=gun.chain_distance
		var next:Dictionary={}
		for t in targets:
			var rad: float = float(t.get("r", 0.0)) if (t.m.kind != "boss" and not t.m.has("hunt")) else 0.0
			var distance := maxf(0.0, start.distance_to(t.p) - rad)
			if distance > shortest: continue
			if not _entry(hits, t.m).is_empty(): continue
			var can_see: bool = f._visible(start, t.p) or (t.m.kind != "boss" and not t.m.has("hunt") and f._visible(start, t.m.p))
			if not can_see: continue
			shortest = distance
			next = t
		if next.is_empty():break
		var power:=maxi(1,roundi(gun.power*pow(gun.chain_scale,hits.size())))
		_record(hits,next,power,next.p,start.direction_to(next.p))
		_line(f.dive,lines,start,next.p,true,assisted)
