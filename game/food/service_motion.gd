extends RefCounted
## The story driver makes one decision every 200 ms. Preserve the shift's
## existing 50 ms boundaries (including seat/door changes), then pose each
## actor between those boundaries using the display clock. These samples
## never replace a live slot, issue a cue or affect the payment ledger.
var samples: Array[Dictionary] = []
var start := 0.0
var clock := 0.0


func begin(ledger: Dictionary, time: float) -> void:
	samples.clear()
	start = time
	clock = ledger.clock


func remember(ledger: Dictionary) -> void:
	samples.append({
		"at": start + (ledger.clock - clock),
		"index": ledger.index, "next": ledger.next,
		"slots": ledger.slots.duplicate(true),
		"shuttle": ledger.shuttle.duplicate(true)
	})


# The playback clock may be partway to a logic tick. Use the same pose
# sampler for 60 Hz hand recordings and 5 Hz story service. The last
# logical state covers the fraction just before the next decision.
func frame(ledger: Dictionary, time: float, fraction := 0.0) -> Dictionary:
	if ledger.stage != "service":
		return ledger
	var sample := ledger
	var age := fraction
	if not samples.is_empty() and time + fraction < start + (ledger.clock - clock) - 1e-7:
		var i := samples.size() - 1
		while i > 0 and samples[i].at > time + fraction + 1e-7:
			i -= 1
		sample = samples[i]
		age = maxf(0.0, time + fraction - sample.at)
	elif fraction <= 1e-7:
		return ledger
	var pose := ledger.duplicate()
	pose.index = sample.index
	pose.next = sample.next - age
	pose.slots = sample.slots.duplicate()
	for j in pose.slots.size():
		var guest: Dictionary = sample.slots[j]
		if guest.is_empty():
			continue
		pose.slots[j] = guest.duplicate()
		pose.slots[j].time += age
	var dock: Dictionary = sample.shuttle.duplicate(true)
	if dock.phase == "docked":
		for walker in dock.walkers:
			walker.time += age
	else:
		dock.age += age
	pose.shuttle = dock
	return pose


# Piecewise constant acceleration leaves a long, even stride between the
# first step and the short braking phase at the stool.
static func stride(u: float, lead: float, settle: float) -> float:
	var scale := 1.0 / (1.0 - (lead + settle) * 0.5)
	if u < lead:
		return u * u * scale / (2.0 * lead)
	if u > 1.0 - settle:
		return 1.0 - (1.0 - u) * (1.0 - u) * scale / (2.0 * settle)
	return (u - lead * 0.5) * scale


# Stairs cover more ground than the same horizontal stretch of deck.
static func approach(u: float, entry: float, stool: float, stair: float, rise: float) -> float:
	var diagonal := Vector2(stair, rise).length()
	var street := -entry - stair
	var travel := (street + diagonal + stool) * stride(u, 0.09, 0.17)
	if travel <= street:
		return entry + travel
	if travel < street + diagonal:
		return lerpf(-stair, 0.0, (travel - street) / diagonal)
	return travel - street - diagonal
