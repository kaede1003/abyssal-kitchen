extends RefCounted
## Write-only telemetry. Group frames by HUD depth (1–20 m, ...), tiles by row.
## Count each newly visible survey cell once, against ALL cells at that
## depth including undug walls. No numbers are fed back to the policies.
var bands:={}
var initial:=PackedByteArray()
var hp:float
var oxygen:float
var x:float
var y:float
var supplies:Dictionary
var damage:=0.
var drain:=0.
var min_hp:=0.
var frames:=0
var width:=0
var height:=0


func begin(d)->void:
	initial=d.seen.duplicate()
	hp=d.hp
	min_hp=hp
	oxygen=d.oxygen
	supplies=Game.s.consumables.duplicate()
	x=d.actor.x
	y=d.actor.y
	width=d.cave.width
	height=d.cave.depth+1
	for depth in range(0,height,20):
		bands[depth]={"start":depth,"end":mini(depth+20,height)-1,"area":width*mini(20,height-depth),
			"new":0,"prior":0,"lo":null,"hi":null,"walk":0.,"motion":0.,"straight":0,"dig":0,"frames":0,"active":0}


func sample(d,a:Dictionary,active:bool)->void:
	var b:Dictionary=bands[floori(clampi(d.depth-1,0,height-1)/20.)*20]
	damage+=maxf(0.,hp-d.hp)
	drain+=maxf(0.,oxygen-d.oxygen)
	hp=d.hp
	min_hp=minf(min_hp,hp)
	oxygen=d.oxygen
	b.walk+=absf(x-d.actor.x)/20.
	b.motion+=Vector2(x,y).distance_to(d.actor)/20.
	x=d.actor.x
	y=d.actor.y
	b.lo=x if b.lo==null else minf(x,b.lo)
	b.hi=x if b.hi==null else maxf(x,b.hi)
	b.frames+=1
	frames+=1
	if active:b.active+=1
	var aim:Vector2=a.get("mine",Vector2.ZERO)
	if not aim.is_zero_approx():
		b.dig+=1
		if not a.get("steer",0) and absf(aim.x)<.01 and aim.y>0.:b.straight+=1


func results(d)->Dictionary:
	var rows:=[]
	for depth in bands:
		var b:Dictionary=bands[depth]
		for i in range(depth*width,(b.end+1)*width):
			if initial[i]:b.prior+=1
			elif d.seen[i]:b.new+=1
		b.span=0. if b.hi==null else (b.hi-b.lo)/20.
		b.erase("hi")
		b.erase("lo")
		rows.append(b)
	return {"frames":frames,"deepest":d.deepest,"hp":d.hp,"min_hp":minf(min_hp,d.hp),"oxygen":d.oxygen,
		"damage":damage+maxf(0.,hp-d.hp),"drain":drain+maxf(0.,oxygen-d.oxygen),
		"med":supplies.med-Game.s.consumables.med,"air":supplies.air-Game.s.consumables.air,
		"bag":Game.s.bag.duplicate(),"bands":rows}
