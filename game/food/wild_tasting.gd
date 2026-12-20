extends RefCounted
## Each harvest brings one preserved ingredient. Its inventory is the original
## successful rescue minus one stamped receipt. It never touches pantry stock.
const FOOD:=["菌露","飞鳍卵","鲸骨盐","冠羽椒"]
const TITLE:=["灯伞冷萃","飞鳍手卷","鲸霜冻","冠羽火盏"]
const EXTRA:=[18,28,40,52]
const TECHNIQUE:=["花茶","快切","镇席","封火"]
const BENEFIT:=["敬茶多加 3 秒耐心","前两份主厨单快 20%","急客多等 2 秒","首份趁热招牌多收 12 星币"]
const KEYS:=[KEY_7,KEY_8,KEY_9,KEY_0]
const SEAR_TIP:=12


static func atlas(s:Dictionary)->Dictionary:
	return s.get("world",{}).get("atlas",{})


static func pages(s:Dictionary)->Dictionary:
	return atlas(s).get("tasting",{}).get("pages",{})


static func active(s:Dictionary)->int:
	return atlas(s).get("tasting",{}).get("active",-1)


static func harvested(s:Dictionary,i:int)->bool:
	return i in range(4) and atlas(s).get("wilds",{}).get(str(i),{}).get("choice")==1


static func available(s:Dictionary)->bool:
	for i in 4:
		if harvested(s,i):return true
	return false


static func stock(s:Dictionary,i:int)->int:
	return int(harvested(s,i) and not pages(s).has(str(i)))


static func toggle(d:Dictionary,i:int)->bool:
	var s:Dictionary=Game.s
	if s.phase!="dinner" or not is_same(d,s.dinner) or d.stage not in ["prep","report"] or not harvested(s,i):return false
	if pages(s).has(str(i)):
		atlas(s).tasting.active=-1 if active(s)==i else i
		return true
	if d.stage!="prep":return false
	var menu:Array=d.get("tasting",[])
	if menu.has(i):menu.erase(i)
	elif menu.size()<d.queue.size():menu.append(i)
	else:return false
	if menu.is_empty():d.erase("tasting")
	else:d.tasting=menu
	return true


static func begin(d:Dictionary)->void:
	var chosen:=active(Game.s)
	if chosen>=0:d.report.tasting_style=chosen


static func assign(d:Dictionary,g:Dictionary)->void:
	var menu:Array=d.get("tasting",[])
	if d.index<menu.size():g.tasting=menu[d.index]
	if d.report.get("tasting_style")==2 and g.impatient:
		g.limit+=2.
		g.wait+=2.


static func plate(d:Dictionary,g:Dictionary)->void:
	if d.report.get("tasting_style")==1 and g.lane=="chef" and d.get("quick_cuts",0)<2:
		d.quick_cuts=int(d.get("quick_cuts",0))+1
		g.duration*=.8


static func tip(d:Dictionary,g:Dictionary)->int:
	if d.report.get("tasting_style")!=3 or d.report.has("sear_tip"):return 0
	if g.dish=="bread" or g.dish!=d.special or g.wait<.65*g.limit:return 0
	d.report.sear_tip=SEAR_TIP
	return SEAR_TIP


static func deliver(d:Dictionary,g:Dictionary)->int:
	if not g.has("tasting") or not stock(Game.s,g.tasting):return 0
	var book:Dictionary=atlas(Game.s).get_or_add("tasting",{"pages":{},"active":-1})
	var key:=str(g.tasting)
	book.pages[key]=Game.s.day
	d.report.get_or_add("tasting",{})[key]=EXTRA[g.tasting]
	Game.log_line(TITLE[g.tasting]+" · 习得"+TECHNIQUE[g.tasting])
	return EXTRA[g.tasting]


static func _ledger(a:Dictionary,day:int)->bool:
	if not a.has("tasting"):return true
	var book:Variant=a.tasting
	if not book is Dictionary or book.size()!=2 or not book.get("pages") is Dictionary:return false
	var used:Variant=book.get("active")
	if not used is int or (used!=-1 and not book.pages.has(str(used))):return false
	for key in book.pages:
		if key not in ["0","1","2","3"]:return false
		var stamp:Variant=book.pages[key]
		var harvest:Dictionary=a.get("wilds",{}).get(key,{})
		if harvest.get("choice")!=1 or not stamp is int or stamp<harvest.day or stamp>day:return false
	return true


static func _bill(r:Dictionary,p:Dictionary,day:int)->bool:
	var gain:=0
	var menu:Variant=r.get("tasting",{})
	if not menu is Dictionary:return false
	for key in menu:
		if key not in ["0","1","2","3"] or p.get(key)!=day:return false
		if not menu[key] is int or menu[key]!=EXTRA[int(key)]:return false
		gain+=menu[key]
	if gain>0:
		if not r.get("served") is int or r.served<menu.size():return false
		if not r.get("base") is int or r.base<gain:return false
	if r.has("tasting_style"):
		if not r.tasting_style is int or r.tasting_style not in range(4):return false
		if p.get(str(r.tasting_style),day)>=day:return false
	if r.has("sear_tip"):
		if r.get("tasting_style")!=3 or not r.sear_tip is int or r.sear_tip!=SEAR_TIP:return false
		if not r.get("tips") is int or r.tips<SEAR_TIP:return false
	return true


static func valid(s:Dictionary)->bool:
	# The planet validator checks wilds and archive containers first.
	if not _ledger(atlas(s),s.day):return false
	for record in s.get("solar",{}).get("archive",{}).values():
		if not _ledger(record.get("world",{}).get("atlas",{}),record.get("day",0)):return false
	var p:=pages(s)
	if not _bill(s.report,p,s.day-1):return false
	var d:Dictionary=s.dinner
	if not d.get("report",{}) is Dictionary:return false
	var r:Dictionary=d.get("report",{})
	if not _bill(r,p,s.day):return false
	if d.has("quick_cuts"):
		if r.get("tasting_style")!=1 or not d.quick_cuts is int or d.quick_cuts not in [1,2]:return false
	var booked:Variant=d.get("tasting",[])
	if not booked is Array or not d.get("queue",[]) is Array or not d.get("slots",[]) is Array:return false
	var receipts:Dictionary=r.get("tasting",{})
	if d.has("tasting"):
		if s.phase!="dinner" or d.get("stage") not in ["prep","service","report"]:return false
		if booked.is_empty() or booked.size()>d.queue.size():return false
		if d.stage=="prep" and not receipts.is_empty():return false
		for i in booked:
			if not i is int or not harvested(s,i) or booked.count(i)!=1:return false
			if p.has(str(i))!=receipts.has(str(i)):return false
	for k in receipts:
		if not booked.has(int(k)):return false
	var linked:={}
	for g in d.get("slots",[]):
		if not g is Dictionary:return false
		if not g.has("tasting"):continue
		if not g.tasting is int or linked.has(g.tasting) or d.get("stage")!="service":return false
		var j:int=booked.find(g.tasting)
		if j<0 or not d.get("index") is int or j>=d.index:return false
		if not d.queue[j] is Dictionary or g.get("kind")!=d.queue[j].get("kind"):return false
		if not g.get("paid") is int or (g.paid>0)!=receipts.has(str(g.tasting)):return false
		linked[g.tasting]=true
	return true
