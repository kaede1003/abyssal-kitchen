extends RefCounted
## Stateful contact, ejecta and stress cracks. Velocity points away from
## the surface actually intersected by the bit. None of this is loot.
const Outfit = preload("res://game/core/outfit.gd")
const V23_TILES: Texture2D = preload("res://game/art/v23/tiles/abyss_tileset.png")
const V23_SPARKS: Array[Texture2D] = [
	preload("res://game/art/v23/vfx/drill_spark_0.png"),
	preload("res://game/art/v23/vfx/drill_spark_1.png"),
	preload("res://game/art/v23/vfx/drill_spark_2.png"),
]
const V23_SMOKES: Array[Texture2D] = [
	preload("res://game/art/v23/vfx/smoke_0.png"),
	preload("res://game/art/v23/vfx/smoke_1.png"),
	preload("res://game/art/v23/vfx/smoke_2.png"),
	preload("res://game/art/v23/vfx/smoke_3.png"),
]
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

# Cosmetic marks are deliberately separate from drill input, the damage
# ledger and the active drill's contact flash. Shotgun pellets may land on
# several faces while the bit is still cutting a completely different one.
const WeaponFracture=preload("res://game/world/weapon_fracture.gd")
const MAX_MARKS:=WeaponFracture.MAX_MARKS
const MARK_LIFE:=WeaponFracture.FADE
var _marks:Dictionary={}
var _weapon_warning:=0.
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
	if "mechanisms" in d and d.mechanisms != null:
		speed *= float(d.mechanisms.overcharge_mult())
	if d.cave.continental and d.cave.tile(cell.x,cell.y) in HARD:
		speed*=1.0+.045*Outfit.level(Game.s,"bit")
	if absf(direction.x)>.92 and d.keepsake==6:speed*=1.45 if d.tuned else 1.25
	return resistance/speed


static func locked(d,cell:Vector2i)->bool:
	if d.field_kit and not d.field_kit.allows(d,cell,true):return true
	return d.cave.hardness(cell.x,cell.y)<0 or (d.cave.tile(cell.x,cell.y)=="gate" and Game.s.clues<3)


func tick(d,dt:float)->void:
	_next-=dt
	_weapon_warning-=dt
	for cell:Vector2i in _marks.keys():
		var scar:Dictionary=_marks[cell]
		scar.age+=dt
		if scar.age>=MARK_LIFE or scar.kind!=d.cave.tile(cell.x,cell.y):_marks.erase(cell)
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


func strike(d,cell:Vector2i,at:Vector2,axis:Vector2,ratio:float,required:int)->void:
	var kind:String=d.cave.tile(cell.x,cell.y)
	var dir:=axis.normalized()
	if dir.is_zero_approx():dir=d.actor.direction_to(at)
	if dir.is_zero_approx():dir=Vector2.DOWN
	# Pick the actual entry plane, including grazing shots. Ejecta are
	# biased towards the reflected ray but always travel out of the face.
	var local:Vector2=at-d.center_of(cell)
	var dx:=absf(local.x+10.*signf(dir.x)) if absf(dir.x)>.0001 else INF
	var dy:=absf(local.y+10.*signf(dir.y)) if absf(dir.y)>.0001 else INF
	var inward:=Vector2(signf(dir.x),0) if dx<dy else Vector2(0,signf(dir.y))
	var out:=(-inward).lerp(dir.bounce(inward),.17).normalized()
	if required!=0:
		_spray(at,out,RED if required>0 else HOT,SPARK,7 if required>0 else 4,148)
		if required>0 and _weapon_warning<=0.:
			_weapon_warning=1.1
			d.hud.float_text(at,"需 %d 级武器"%required,RED)
		return
	var tint:=Color(d.ORE_COLORS.get(kind,"ac9b94"))
	var brittle:=kind in ["crystal","icicle","spire"]
	_spray(at,out,tint,FLAKE if brittle else SHALE,3,87)
	_spray(at,out,tint,DUST,2,38)
	_spray(at,out,tint if brittle else HOT,SPARK,5 if kind in HARD else 2,119)
	_marks.erase(cell)
	if ratio<=0. or ratio>=1.:return
	if _marks.size()>=MAX_MARKS:_marks.erase(_marks.keys()[0])
	_marks[cell]={"age":0.,"kind":kind,"tip":at,"inward":inward,"ratio":ratio,"tint":tint}


func shatter(d,cell:Vector2i,kind:String,blast:bool,eject:=Vector2.ZERO)->void:
	_marks.erase(cell)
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
		if kind in HARD and d.has_method("trigger_hitstop"):
			d.trigger_hitstop(0.048)


func _fracture(c:CanvasItem,center:Vector2,tip:Vector2,inward:Vector2,tint:Color,ratio:float,alpha:=1.)->void:
	# Hi-Bit glowing fracture crack tile overlay from abyss_tileset.png: (0,3) stage 1, (1,3) stage 2
	var crack_col := 1 if ratio >= 0.52 else 0
	var c_alpha := clampf((0.45 + 0.55 * ratio) * alpha, 0.0, 1.0)
	c.draw_texture_rect_region(V23_TILES, Rect2(center - Vector2(10.0, 10.0), Vector2(20.0, 20.0)),
		Rect2(float(crack_col) * 64.0, 192.0, 64.0, 64.0), Color(1.0, 1.0, 1.0, c_alpha * 0.92))
	var tangent:=inward.orthogonal()
	tip=tip.round()
	center=center.round()
	var lo:=center-Vector2(9,9)
	var hi:=center+Vector2(9,9)
	var hot_col := Color("ffd97a").lerp(tint.lightened(0.45), 0.35)
	for path in CRACKS:
		for i in range(1,path.size()):
			var a:Vector2=path[i-1]
			var b:Vector2=path[i]
			var progress:=clampf((ratio*19-a.y)/(b.y-a.y),0,1)
			if progress==0:break
			b=a.lerp(b,progress)
			var start:Vector2=(tip+tangent*a.x+inward*a.y).round().clamp(lo,hi)
			var end:Vector2=(tip+tangent*b.x+inward*b.y).round().clamp(lo,hi)
			if start==end:continue
			c.draw_line(start,end,Color(hot_col, (0.48 + 0.40 * ratio) * alpha), 1.0)


func draw(c:CanvasItem,d,cam:Vector2)->void:
	for cell:Vector2i in _marks:
		if cell==d.drill_cell:continue
		var scar:Dictionary=_marks[cell]
		var center:Vector2=d.center_of(cell)-cam
		if not Rect2(-10,-10,500,290).has_point(center) or scar.kind!=d.cave.tile(cell.x,cell.y):continue
		var fade:=1.-smoothstep(MARK_LIFE-.65,MARK_LIFE,scar.age)
		_fracture(c,center,scar.tip-cam,scar.inward,scar.tint,scar.ratio,fade)
	if not _blocked and d.drill_cell==_cell and _cell!=d.NONE:
		_fracture(c,d.center_of(_cell)-cam,_contact-cam,_inward,_tint,d.drill_part)
	for bit in pieces:
		var p:=(bit.p-cam).round()
		var u:=bit.age/bit.life
		# Glints can skim a boot but leave the pilot's visor readable.
		if absf(bit.p.x-d.actor.x)<7 and bit.p.y<d.actor.y-3 and bit.p.y>d.actor.y-17:continue
		match bit.role:
			DUST:
				var rad := bit.size * (0.95 + 0.95 * u)
				var s_tex: Texture2D = V23_SMOKES[absi(int(bit.v.x) + int(bit.size)) % V23_SMOKES.size()]
				c.draw_texture_rect(s_tex, Rect2(p - Vector2.ONE * rad, Vector2.ONE * (rad * 2.0)), false, Color(bit.color.lightened(0.22), 0.36 * (1.0 - u)))
			SPARK:
				var sp_idx := clampi(floori(u * 2.99), 0, V23_SPARKS.size() - 1)
				var sp_sz := maxf(3.0, (bit.size * 1.45 + 2.5) * (1.0 - 0.45 * u))
				var sp_ang := bit.v.angle() if bit.v.length_squared() > 0.01 else 0.0
				c.draw_set_transform(p, sp_ang, Vector2.ONE)
				c.draw_texture_rect(V23_SPARKS[sp_idx], Rect2(-sp_sz * 0.65, -sp_sz * 0.45, sp_sz * 1.3, sp_sz * 0.9), false, Color(bit.color.lightened(0.35), clampf(1.0 - u * 0.78, 0.0, 1.0)))
				c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			FLAKE:
				var scale_f := maxf(0.0, 1.0 - u)
				if scale_f <= 0.08:
					continue
				var fl_idx := absi(int(bit.v.x) + int(bit.v.y)) % V23_SPARKS.size()
				var fl_sz := maxf(2.5, bit.size * 1.35 * scale_f)
				var fl_ang := 8.0 * bit.age + bit.v.x
				c.draw_set_transform(p, fl_ang, Vector2.ONE)
				c.draw_texture_rect(V23_SPARKS[fl_idx], Rect2(-fl_sz * 0.6, -fl_sz * 0.38, fl_sz * 1.2, fl_sz * 0.76), false, Color(bit.color.lightened(0.18), 0.88 * scale_f))
				c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
