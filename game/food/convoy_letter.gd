extends RefCounted
## One postcard at the table, retained by this planet's original atlas.
## Only facts are saved. The text remains derived from the actual route.
const Recipes=preload("res://game/core/catalog.gd").RECIPES
const Bento=preload("res://game/food/convoy_bento.gd")
const Travellers=preload("res://game/food/shuttle.gd").TRAVELLERS
const Names:={"moss":"叶尾小青","mole":"矿工阿砾","slug":"慢慢","pilot":"飞行员啾啾",
	"jelly":"水母露露","lamp":"夜航灯鱼","robot":"邮差七号","merchant":"灰帽商人"}


static func valid(convoy:Dictionary)->bool:
	if not convoy.has("note"):return true
	if not convoy.get("paid") is bool or not convoy.paid:return false
	if not convoy.get("steps") is Array or convoy.steps.size()!=3:return false
	for i in 3:
		var step:Variant=convoy.steps[i]
		if not step is int or step<0 or step>(2 if i==2 else 1):return false
	var letter:Variant=convoy.note
	if not letter is Dictionary or letter.size()!=3:return false
	if letter.get("guest") not in Names or not letter.get("served") is bool:return false
	if letter.get("dish")==Bento.ID:return not letter.served or convoy.get("bento")==convoy.get("day")
	return letter.get("dish") in Recipes


static func today(s:Dictionary)->Dictionary:
	var book:Dictionary=s.get("world",{}).get("atlas",{}).get("convoy",{})
	if not book.get("paid",false) or book.get("day")!=s.day:return {}
	return book


static func assign(s:Dictionary,d:Dictionary,guest:Dictionary)->void:
	# Inspect the *final* manifest after all swaps. Mark the actual passenger
	# on arrival without editing the queue, the shuttle or the meal they order.
	var book:=today(s)
	if book.is_empty() or book.has("note"):return
	var carrier:=-1
	var fallback:=0
	for i in d.queue.size():
		var g:Dictionary=d.queue[i]
		if g.has("chef_order"):continue
		fallback=i
		if g.kind=="merchant" or g.kind==d.get("invited"):continue
		if g.kind in Travellers:
			carrier=i
			break
		if carrier<0:carrier=i
	if carrier<0:carrier=fallback
	if d.index==carrier:guest.courier=true


static func greeting(book:Dictionary)->String:
	var where:="西泊" if book.steps[1]==0 else "东泊"
	return where+"的船员托我来！" if book.steps[0]==0 else where+"传来鲸歌啦！"


static func finish(s:Dictionary,guest:Dictionary,served:bool,fallback:String)->String:
	if not guest.get("courier",false):return fallback
	var book:=today(s)
	if book.is_empty() or book.has("note"):return fallback
	book.note={"guest":guest.kind,"dish":Bento.ID if guest.has("bento") else guest.dish,"served":served}
	if not served:return "赶船了，信放这儿。"
	return ["螳虾游远了，干杯！","裂隙安静了，真好！","栈道下还有心跳呢！"][book.steps[2]]


static func text(convoy:Dictionary)->String:
	if not convoy.has("note") or not valid(convoy):return ""
	var letter:Dictionary=convoy.note
	var pier:="西泊" if convoy.steps[1]==0 else "东泊"
	var news:="重舱里的人都醒了。" if convoy.steps[0]==0 else "幼鲸跟上了母鲸。"
	var echo:String=["断尾的螳虾游远了。","螳虾的心不再跳了。","螳虾在栈道下摆尾。"][convoy.steps[2]]
	var dish:String=Bento.TITLE if letter.dish==Bento.ID else Recipes[letter.dish].name
	var last:="回程还想吃%s。"%dish if letter.served else "没赶上%s，下回早来。"%dish
	return "%s来信 · %s\n%s%s\n%s"%[pier,Names[letter.guest],news,echo,last]
