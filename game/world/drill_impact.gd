extends RefCounted
## Stateful contact, ejecta and stress cracks. Velocity points away from
## the surface actually intersected by the bit. None of this is loot.
const Outfit = preload("res://game/core/outfit.gd")
const INK := Color("171932")
const HOT := Color("ffad44")
const WHITE := Color("fff4cc")
const RED := Color("ff6046")
const CRACKS := [
	[Vector2(0,0),Vector2(-3,3),Vector2(-3,6),Vector2(-8,10)],
	[Vector2(0,0),Vector2(2,3),Vector2(1,7),Vector2(6,11),Vector2(5,17)],
	[Vector2(1,7),Vector2(-2,10),Vector2(-1,13),Vector2(-4,17)],
	[Vector2(2,3),Vector2(6,4),Vector2(8,7)]]
const HARD := ["obsidian","dense","crystal","ore","chip","relic"]
const MAX_PIECES := 144
enum { SHALE, SPARK, DUST, FLAKE }
class Piece:
	var p:Vector2
	var v:Vector2
	var color:Color
	var size:int
	var role:int
	var life:float
	var age:=0.0
	var bounced:=false

var pieces:Array[Piece]=[]
var _rng:=RandomNumberGenerator.new()
var _next:=0.0
var _deny:=0.0
var _pulse:=0.0
var _contact:=Vector2.ZERO
var _inward:=Vector2.DOWN
var _tint:=HOT
var _blocked:=false
var _surface:=""
var _cell:=Vector2i(-999,-999)

func _init()->void:
	_rng.seed=1083


static func seconds(d,cell:Vector2i,direction:=Vector2.ZERO)->float:
	var resistance:float=d.cave.hardness(cell.x,cell.y)
	if resistance<=0:return resistance
	# The impact motor improves all cuts. Higher grades of the carbide bit
	# also take progressively larger bites out of compressed seams.
	var speed:=Game.attr("drill")
	if d.cave.continental and d.cave.tile(cell.x,cell.y) in HARD:
		speed*=1.0+.045*Outfit.level(Game.s,"bit")
	if absf(direction.x)>.92 and d.keepsake==6:speed*=1.45 if d.tuned else 1.25
	return resistance/speed


static func locked(d,cell:Vector2i)->bool:
	if d.field_kit and not d.field_kit.allows(d,cell,true):return true
	return d.cave.hardness(cell.x,cell.y)<0 or (d.cave.tile(cell.x,cell.y)=="gate" and Game.s.clues<3)


func tick(d,dt:float)->void:
	_next-=dt
	_deny-=dt
	_pulse=maxf(0,_pulse-dt)
	for i in range(pieces.size()-1,-1,-1):
		var piece:=pieces[i]
		piece.age+=dt
		if piece.age>=piece.life:
			pieces.remove_at(i)
			continue
		if piece.role==DUST:
			piece.v*=exp(-3.3*dt)
		else:
			piece.v.y+=dt*(358 if piece.role==SHALE else 202)
		var pos:=piece.p+piece.v*dt
		if piece.role in [SHALE,FLAKE]:
			var cell:Vector2i=d.tile_at(pos)
			if d.cave.solid(cell.x,cell.y):
				if piece.bounced:
					pieces.remove_at(i)
					continue
				# One deflection, then settle. Crossing another ledge eats
				# the fragment rather than letting it fly through the wall.
				var edge:Vector2i=d.tile_at(Vector2(pos.x,piece.p.y))
				if d.cave.solid(edge.x,edge.y):piece.v.x*=-.46
				else:piece.v.y*=-.38
				piece.bounced=true
				piece.v*=.78
				continue
		piece.p=pos


func _spawn(at:Vector2,velocity:Vector2,color:Color,role:int,size:int,ttl:float)->void:
	if pieces.size()>=MAX_PIECES:return
	var bit:=Piece.new()
	bit.p=at
	bit.v=velocity
	bit.color=color
	bit.role=role
	bit.size=size
	bit.life=ttl
	pieces.append(bit)


func _spray(at:Vector2,outward:Vector2,tint:Color,role:int,count:int,force:float)->void:
	var tangent:=outward.orthogonal()
	if not Game.settings.motion:count=maxi(1,count/3)
	for i in count:
		var bias:=(-1 if i%2 else 1)*_rng.randf_range(.52,1.38)
		var v:=outward.rotated(bias)*_rng.randf_range(.42,1.0)*force
		var p:=at+tangent*_rng.randf_range(-2.3,2.3)+outward*1.4
		if role in [SHALE,FLAKE]:
			v.y-=33
			var c:=tint.lerp(WHITE,_rng.randf_range(.0,.38)).darkened(_rng.randf_range(.0,.25))
			_spawn(p,v,c,role,_rng.randi_range(2,5),_rng.randf_range(.30,.54))
		elif role==SPARK:
			_spawn(p,v,WHITE.lerp(tint,_rng.randf()),role,1,_rng.randf_range(.09,.2))
		else:
			_spawn(p,v+Vector2.UP*16,tint.lerp(WHITE,.29),role,_rng.randi_range(2,5),_rng.randf_range(.23,.39))


func contact(d,cell:Vector2i,kind:String,blocked:bool)->void:
	# Slab entry time along the same ray as the mining cursor. The tip
	# stays on the exposed face even for the shallowest glancing cut.
	var dir:Vector2=d.aim
	var delta:Vector2=d.center_of(cell)-d.actor
	var tx:float=(delta.x-signf(dir.x)*10.0)/dir.x if absf(dir.x)>.0001 else -INF
	var ty:float=(delta.y-signf(dir.y)*10.0)/dir.y if absf(dir.y)>.0001 else -INF
	_inward=Vector2(signf(dir.x),0) if tx>ty else Vector2(0,signf(dir.y))
	_contact=d.actor+dir*maxf(tx,ty)
	if _cell!=cell or _surface!=kind or _blocked!=blocked:_next=0
	_cell=cell
	_surface=kind
	_blocked=blocked
	if _next>0:return
	var pan:=clampf(dir.x*.28,-.28,.28)
	_tint=Color(d.ORE_COLORS.get(kind,"ac9b94"))
	if blocked:
		_pulse=.19
		_next=.31
		_spray(_contact,-_inward,RED,SPARK,9,161)
		d.view.quake(.85)
		if _deny<=0:
			_deny=.94
			# The field kit already sounds its own warning for an unmet
			# depth gate. The short metallic knock marks each recoil.
			if not d.field_kit or d.field_kit.allows(d,cell,true):Sound.fx("deny",pan)
		Sound.fx("dig",pan)
		return
	var hard:=kind in HARD
	_pulse=.092
	_next=clampf(.139/sqrt(Game.attr("drill")),.08,.14)
	_spray(_contact,-_inward,_tint,SHALE,2,68)
	_spray(_contact,-_inward,_tint,DUST,2,35)
	_spray(_contact,-_inward,HOT if kind!="crystal" else _tint,SPARK,6 if hard else 3,128)
	if Game.Kit.current(Game.s)=="heavy":
		# Opposed carbide teeth throw two small blue sparks at the real
		# contact. Sealed layers and bedrock still take the red recoil.
		for side in [-1,1]:
			_spray(_contact+_inward.orthogonal()*side*3,-_inward,Color("9cdfff"),SPARK,2,112)
	if hard:d.view.quake(.44)
	Sound.fx("dig",pan)


func shatter(d,cell:Vector2i,kind:String,blast:bool,eject:=Vector2.ZERO)->void:
	var center:Vector2=d.center_of(cell)
	var tint:=Color(d.ORE_COLORS.get(kind,"b9a183"))
	var out:Vector2=-_inward if not blast and _cell==cell else center.direction_to(d.actor)
	if not eject.is_zero_approx():out=eject
	var origin:=center+out*7
	if kind in ["icicle","spire","crystal"]:
		_spray(origin,out,tint,FLAKE,5 if blast else 8,102)
		_spray(origin,out,tint,SPARK,3,75)
	else:
		_spray(origin,out,tint,SHALE,5 if blast else 12,114)
		_spray(origin,out,tint,DUST,3 if blast else 6,80)
	if kind in HARD:_spray(origin,out,tint,SPARK,4 if blast else 9,160)
	if not blast:
		_contact=origin
		_pulse=.118
		_tint=tint
		_next=0


func _fracture(c:CanvasItem,d,cam:Vector2)->void:
	var tangent:=_inward.orthogonal()
	var tip:=(_contact-cam).round()
	var center:Vector2=(d.center_of(_cell)-cam).round()
	var lo:=center-Vector2(9,9)
	var hi:=center+Vector2(9,9)
	for path in CRACKS:
		for i in range(1,path.size()):
			var a:Vector2=path[i-1]
			var b:Vector2=path[i]
			var progress:=clampf((d.drill_part*19-a.y)/(b.y-a.y),0,1)
			if progress==0:break
			b=a.lerp(b,progress)
			var start:Vector2=(tip+tangent*a.x+_inward*a.y).round().clamp(lo,hi)
			var end:Vector2=(tip+tangent*b.x+_inward*b.y).round().clamp(lo,hi)
			if start==end:continue
			c.draw_line(start,end,INK,2)
			c.draw_line(start+tangent,end+tangent,Color(_tint.lightened(.32),.7),1)


func draw(c:CanvasItem,d,cam:Vector2)->void:
	if not _blocked and d.drill_cell==_cell and _cell!=d.NONE:
		_fracture(c,d,cam)
	for bit in pieces:
		var p:=(bit.p-cam).round()
		var u:=bit.age/bit.life
		# Glints can skim a boot but leave the pilot's visor readable.
		if absf(bit.p.x-d.actor.x)<7 and bit.p.y<d.actor.y-3 and bit.p.y>d.actor.y-17:continue
		match bit.role:
			DUST:
				var rad:=bit.size*(.52+.62*u)
				c.draw_circle(p,rad,Color(bit.color,.34*(1.0-u)))
				c.draw_circle(p-Vector2(.5,.5),rad*.55,Color(bit.color.lightened(.28),.26*(1.0-u)))
			SPARK:
				var tail:=(p-bit.v*.075*(1-u)).round()
				c.draw_line(tail,p,Color(bit.color.darkened(.18),1-u),1.2)
				c.draw_line(tail.lerp(p,.5).round(),p,Color(bit.color,1-u*.4),1.6)
				c.draw_rect(Rect2(p-Vector2(.5,.5),Vector2.ONE*(2.0 if u<.38 else 1.2)),bit.color.lightened(.65))
			FLAKE:
				var lean:=Vector2.from_angle(8*bit.age+bit.v.x)
				var v:=lean*bit.size*.64*(1-u)
				var wing:=lean.orthogonal()*.24*bit.size*(1-u)
				if wing.length()<.16:continue
				c.draw_colored_polygon(PackedVector2Array([p-v,p+wing,p+v,p-wing]),Color(bit.color,.88))
				c.draw_line(p-v,p+v,Color("f4feff"),.55)
			SHALE:
				var n:=maxi(1,roundi((bit.size-1)*minf(1,(1-u)*3.6)))
				var pale:=bit.color.lightened(.43)
				if n<=2:
					c.draw_rect(Rect2(p,Vector2(n,2)),bit.color.darkened(.29))
					c.draw_rect(Rect2(p,Vector2(n,1)),pale)
					continue
				# Split face, taper and small back rim. The bevel flips as
				# the fragment tumbles; each facet stays on the pixel grid.
				var turn:=floori(bit.age*14)%2
				var side:=1 if bit.v.x>0 else -1
				p-=Vector2(1,1)
				c.draw_rect(Rect2(p+Vector2(0,1),Vector2(n,n-1)),INK)
				c.draw_rect(Rect2(p+Vector2(side,0),Vector2(n-1,n-1)),bit.color)
				c.draw_rect(Rect2(p+Vector2(0,turn),Vector2(n-1,2)),bit.color)
				c.draw_rect(Rect2(p+Vector2(side,0),Vector2(n-2,1)),pale)
				c.draw_rect(Rect2(p+Vector2(1,n-2),Vector2(n-2,1)),bit.color.darkened(.31))
	if _pulse<=0:return
	var axis:=_inward.orthogonal()
	var k:=minf(1,_pulse/(.19 if _blocked else .095))
	var hit:=(_contact-cam).round()
	var glow:=RED if _blocked else HOT
	preload("res://game/world/warden_stage.gd").halo(c,hit,11.0+10.0*k,glow,.42*k)
	c.draw_line(hit-axis*8.5*k,hit+axis*8.5*k,glow,2.2)
	c.draw_line(hit-axis*6.0*k,hit+axis*6.0*k,WHITE,1.0)
	c.draw_line(hit-_inward*5.0*k,hit+_inward*3.5*k,glow,1.6)
	c.draw_rect(Rect2(hit-Vector2.ONE*1.5,Vector2.ONE*3.0),WHITE)
	if _blocked:
		# Crimson recoil chevrons spring away from the tool. No flakes
		# and no progress bar are emitted on an uncuttable surface.
		for i in 2:
			var mid:Vector2=hit-_inward*(3+i*4+roundf((1-k)*5))
			for sign_x in [-1,1]:
				c.draw_line(mid,mid+axis*sign_x*4-_inward*2,Color(RED,k),2)
