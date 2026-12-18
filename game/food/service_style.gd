extends RefCounted
## One evening only. Preparing a menu changes no stock, passenger bookings,
## or timers. The committed queue and payments live in the dinner save.
const IDS := ["normal", "chef", "rush"]
const LABEL := {"normal":"常规", "chef":"精品", "rush":"高周转"}
const COST := {"normal":0, "chef":2, "rush":3}
const EXTRA_GUESTS := 3
const RUSH_GAP := 1.0

static func prepare(d: Dictionary, id: String, regulars: Array, guards: int) -> void:
	if id == "normal":return
	d.report.style = id
	d.report.style_cost = COST[id]
	if id != "rush":return
	# Leave the merchant, story visitors and pier capacity untouched. A
	# second wave of local commuters comes in after the existing bookings.
	for guest in d.queue:
		guest.limit = snappedf(float(guest.limit) * 0.75 + guards, 0.1)
	for i in EXTRA_GUESTS:
		d.queue.append({"kind":regulars[i % regulars.size()], "impatient":true,
			"limit":6.0 + guards, "commuter":true})
	d.report.total = d.queue.size()


static func cook_factor(id: String, staff: int) -> float:
	match id:
		"chef":return 1.2 - 0.1 * staff
		"rush":return 0.85
	return 1.0


static func signature_tip(d: Dictionary, guest: Dictionary, base: int, garnish: String) -> int:
	if d.report.get("style","normal") != "chef":return 0
	if guest.dish == "bread" or guest.dish != d.special:return 0
	var paired: bool = not garnish.is_empty() or not guest.get("ingredient","").is_empty()
	var tip := roundi(base * (0.3 if paired else 0.2))
	d.report.style_bonus = int(d.report.get("style_bonus",0)) + tip
	return tip


static func receipt(report: Dictionary, guest: Dictionary) -> void:
	if report.get("style","normal") == "rush" and guest.get("commuter",false):
		report.style_extra = int(report.get("style_extra",0)) + 1
		report.style_sales = int(report.get("style_sales",0)) + int(guest.paid)


static func description(id: String, staff: int, guards: int) -> String:
	match id:
		"chef":
			var delay := roundi((cook_factor(id,staff)-1.0)*100.0)
			var pace := "烹饪用时 +%d%%，厨师每级抵 10%%。" % delay if delay else "主厨掌勺，烹饪时间照常。"
			return "招牌主菜另收菜金的 20% 作小费。\n配小吃或特制食材时改为 30%。\n"+pace
		"rush":
			var help := "保安每级延长 1 秒耐心。" if guards==0 else "保安延长 %d 秒耐心。" % guards
			return "多接三位赶路客，烹饪用时 −15%。\n每秒可进一人，原订客耐心 −25%。\n赶路客只等 6 秒。"+help
	return "无需星酵，按原订人数和节奏营业。"
