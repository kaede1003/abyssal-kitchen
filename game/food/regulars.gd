extends RefCounted
## Keep memories with the crew. A new planet can introduce old friends.
## Wishes are credited only at the till and at most once per local shift.
const IDS := ["moss","mole","slug"]
const NAMES := {"moss":"叶尾小青","mole":"矿工阿砾","slug":"慢慢"}
const STORIES := {"moss":"一锅故乡","mole":"回声有约","slug":"第一张船票"}
# Dish, ingredient that has to be from this dive, and the guest's own words.
const WISHES := {
	"moss":[["soup","","来碗汤，像小时候那样。"],["rice","eel","河里的银鳗又肥了吧？"],["rice","pearls","家里总在饭上放一枚月白蚌。"]],
	"mole":[["grill","","收工啦！多烤点焦边。"],["skewer","spice","井里的鲜椒，烤起来才够劲。"],["feast","cinder","好久没跟工友分过焰心果了。"]],
	"slug":[["bread","","赶不上末班船，先垫垫肚子。"],["soup","cap","想带一碗刚采的灯菇汤上船。"],["feast","meat","最后一份便当，要加新鲜蟹肉！"]]
}
const REPLIES := {
	"moss":["就是这个味！","想起老家的河了。","我到家啦。"],
	"mole":["帮我留个位！","再给工友带一串。","听，有人回答！"],
	"slug":["明天早点出门。","暖到壳里啦。","下一站，星海！"]
}


static func available()->bool:
	return Game.s.get("world",{}).has("continent")


static func memory(kind:String)->Dictionary:
	return Game.s.get("regulars",{}).get(kind,{})


static func rank(kind:String)->int:
	return clampi(int(memory(kind).get("chapter",0)),0,3)


static func pinned()->String:
	var guest:String=Game.s.get("invited","")
	return guest if guest in IDS and available() else ""


static func focus()->String:
	if not pinned().is_empty():return pinned()
	for kind:String in IDS:
		if rank(kind)<3:return kind
	return IDS[0]


static func request(kind:String)->Array:
	return WISHES[kind][mini(rank(kind),2)]


static func dish(kind:String)->String:
	if rank(kind)>=3:return STORIES[kind]
	var wish:=request(kind)
	if wish[1]=="pearls":return "月白蚌釜饭"
	if wish[1]=="cinder":return "焰心果盛宴"
	return Game.item_name(wish[0])


static func hint(kind:String)->String:
	if rank(kind)>=3:return "重读《"+STORIES[kind]+"》 · 预约时赠一壶茶"
	var wish:=request(kind)
	if wish[1]=="":return "招牌 · "+dish(kind)
	var tip:="今日采回"+Game.item_name(wish[1])+" · "+dish(kind)
	if wish[1] in ["cinder","pearls"]:
		tip+="\n"+Game.item_tip(wish[1]).get_slice("。",0)
	return tip


static func invite(kind:String)->bool:
	if kind not in IDS or not available():return false
	if Game.s.phase!="base" and (Game.s.phase!="dinner" or Game.s.dinner.get("stage") not in ["prep","report"]):return false
	Game.s.invited="" if kind==pinned() else kind
	Game.save_game()
	return true


static func seat(d:Dictionary)->void:
	var kind:=pinned()
	if kind.is_empty() or d.has("invited"):return
	# Exchange a local reservation only. The pier still receives exactly
	# the original passengers and the trader keeps the same booking.
	var local:=-1
	for i in d.queue.size():
		if d.queue[i].kind==kind:
			local=i
			break
		if local==-1 and d.queue[i].kind in IDS:local=i
	if local==-1:return
	var guest:Dictionary=d.queue[local]
	guest.kind=kind
	d.queue[local]=d.queue[0]
	d.queue[0]=guest
	d.invited=kind
	if rank(kind)==3:d.tea+=1


static func greeting(kind:String,fallback:String)->String:
	if not available() or kind not in IDS:return fallback
	if rank(kind)==3:return "老位子还在呀。"
	if memory(kind).is_empty() and kind!=pinned():return fallback
	return "还想吃"+dish(kind)+"。"


static func paid(d:Dictionary,guest:Dictionary)->String:
	var kind:String=guest.kind
	if not available() or kind not in IDS:return ""
	if not Game.s.has("regulars"):Game.s.regulars={}
	var entry:=memory(kind)
	var wishes:=request(kind)
	var current:=rank(kind)
	if entry.get("last_night",-1)!=Game.s.total_days:
		entry.visits=int(entry.get("visits",0))+1
		entry.last_night=Game.s.total_days
	entry.last_dish=guest.dish
	Game.s.regulars[kind]=entry
	if current>=3 or entry.get("met",-1)==Game.s.total_days:return ""
	if guest.dish!=wishes[0]:return ""
	if wishes[1]!="" and not wishes[1] in guest.get("harvest",[]):return ""
	entry.met=Game.s.total_days
	entry.chapter=current+1
	if not d.report.has("letters"):d.report.letters=[]
	d.report.letters.append(kind)
	Game.log_line(NAMES[kind]+" · "+REPLIES[kind][current])
	return REPLIES[kind][current]
