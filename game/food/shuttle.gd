extends RefCounted
## One shared passenger flight per shift. The visible pier is an extension of
## the dining room. Crossing it frees the seat, never the passenger manifest.
const TRAVELLERS := ["pilot", "jelly", "lamp", "robot"]
const GAP := 0.68
const WALK := 1.28
const CLIMB := 0.55
const INSIDE := 0.32
const CROSSING := WALK + CLIMB + INSIDE
const CLOSING := 0.68
const LATCH := 0.36
const LIFT := 1.65


static func manifest(dinner: Dictionary) -> Dictionary:
	# Legacy saves have no pier queue. A guest no longer at a stool after
	# arriving had already finished the old departure animation.
	var total := 0
	var aboard := 0
	for i in dinner.queue.size():
		if dinner.queue[i].kind in TRAVELLERS:
			total += 1
			if i < dinner.index:
				aboard += 1
	for guest in dinner.slots:
		if guest.get("kind") in TRAVELLERS:
			aboard -= 1
	var away: bool = total == 0 or dinner.stage == "report" or aboard == total
	return {
		"total": total, "aboard": clampi(aboard,0,total), "walkers": [],
		"phase": "away" if away else "docked", "age": 0.0,
		"gate_free": 0.0, "last": ""
	}


static func leave(dinner: Dictionary, guest: Dictionary) -> void:
	guest.state = "leave"
	guest.time = 0.0
	if guest.kind in TRAVELLERS:
		# Results can be simultaneous, e.g. two lanes or an angry party.
		# Stagger the start of the walk so each gets a turn at the doorway.
		var dock: Dictionary = dinner.shuttle
		var start := maxf(dinner.clock, dock.gate_free)
		guest.time = float(dinner.clock) - start
		dock.gate_free = start + GAP


static func enter_pier(dock: Dictionary, kind: String) -> void:
	var age := 0.0
	if not dock.walkers.is_empty():
		# Covers legacy customers who were already walking side by side.
		age = minf(0.0, float(dock.walkers.back().time) - GAP)
	dock.walkers.append({"kind": kind, "time": age})


static func hatch_busy(dock: Dictionary) -> bool:
	return not dock.walkers.is_empty() and dock.walkers.front().time >= WALK - .25


static func advance(dock: Dictionary, dt: float) -> String:
	# This runs on the same fixed simulation steps as cooking and payment.
	# Sound cues only arise on transitions, so restoring a save is silent.
	match dock.phase:
		"docked":
			if dock.walkers.is_empty():
				return ""
			for actor in dock.walkers:
				actor.time += dt
			if dock.walkers.front().time >= CROSSING:
				var rider: Dictionary = dock.walkers.pop_front()
				dock.aboard += 1
				if dock.aboard == dock.total:
					dock.last = rider.kind
					dock.phase = "closing"
					dock.age = 0.0
					return "hatch"
		"closing":
			dock.age += dt
			if dock.age >= CLOSING:
				dock.age -= CLOSING
				dock.phase = "locked"
				dock.last = ""
				return "latch"
		"locked":
			dock.age += dt
			if dock.age >= LATCH:
				dock.age -= LATCH
				dock.phase = "lift"
				return "lift"
		"lift":
			dock.age += dt
			if dock.age >= LIFT:
				dock.phase = "away"
				dock.age = 0.0
	return ""


static func opening(dock: Dictionary) -> float:
	if dock.phase == "docked":
		return 1.0
	if dock.phase == "closing":
		return 1.0 - smoothstep(0.0, CLOSING, dock.age)
	return 0.0
