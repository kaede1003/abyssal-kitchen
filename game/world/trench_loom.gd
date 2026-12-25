extends RefCounted
## Two service galleries of the same machine, folded around the existing
## shaft. The cable is strung through the rock, but the deck can only
## carry feet where the diver has actually excavated a passage.
const Cores=preload("res://game/core/crosscut.gd")
const Ink=preload("res://game/world/depth_event_art.gd")
const EDGE:=Color("11172a")
const RUST:=Color("9f5738")
const TILE:=20.
var origin:Vector2
var layout:Array


static func valid(data:Variant)->bool:
	if not data is Array or data.size()!=7:return false
	for v in data:
		if not v is int:return false
	if absi(data[0])!=1:return false
	for i in [1,4]:
		if data[i]<1 or data[i]>7:return false
		if data[i+1]<17 or data[i+1]>26:return false
		if data[i+2]<6 or data[i+2]>13:return false
	return true


func _init(d,at:Vector2,saved:Array)->void:
	origin=at
	if not saved.is_empty():
		layout=saved.duplicate()
		return
	var key:=Vector2i(d.cave.seed_id,d.cave.relief_seed)
	var first:=1 if hash(key)%2 else -1
	layout=[first]
	var cell:Vector2i=d.tile_at(at)
	for side:int in [-1,1]:
		var roll:=hash(key+Vector2i(side,12469))
		var reach:=19+posmod(roll,8)
		var rise:=(1 if side==first else 4)+posmod(roll>>4,3)
		var best:=-INF
		var fit:=[]
		for h in range(1,8):
			# Prefer a dry run with real rock to cut. Never erase a ruin,
			# ore pocket or body of liquid to make room for the machine.
			var score:=-.85*absf(h-rise)
			if side==first and cell.y==181 and h==1:score+=15.
			var core:=false
			if side==1 and h==layout[1]:score-=4.
			for x in range(1,reach+1):
				var pos:=cell+Vector2i(x*side,-h)
				var kind:String=d.cave.tile(pos.x,pos.y)
				if kind=="gate" or (d.cave.solid(pos.x,pos.y) and d.cave.hardness(pos.x,pos.y)<=0):break
				if kind in ["lava","swamp","water"]:score-=4.
				elif kind.begins_with("site_"):score-=2.
				elif kind!="air":score+=.10
				if x>=18 and not core and kind in Cores.STONE:
					score+=2.
					core=true
				if x<17:continue
				var rank:=score-.5*(reach-x)
				if rank>best:
					best=rank
					fit=[h,x,6+posmod(roll>>9,8)]
		# Immutable barriers are outside the two story charts. If a
		# different chart has no straight run, leave the old shaft puzzle.
		if fit.is_empty():
			layout.clear()
			return
		layout.append_array(fit)


func stop(side:int,inner:=false)->Vector2:
	var k:=1 if side<0 else 4
	return origin+Vector2(side*layout[k+(2 if inner else 1)],-layout[k])*TILE


func deck_level(p:Vector2)->float:
	var level:=INF
	for side:int in [-1,1]:
		var end:=stop(side)
		if side*(p.x-origin.x)< -9 or side*(p.x-end.x)>12:continue
		if absf(p.y-end.y)<absf(p.y-level):level=end.y
	return level


func rail(d,drop:float)->float:
	var delta:Vector2=d.actor-origin
	for side:int in [-1,1]:
		var end:=stop(side)
		if side*delta.x< -9 or side*(d.actor.x-end.x)>12:continue
		var gap:float=end.y+TILE*.5-d.FOOT.y-d.actor.y
		if gap>=-.012 and gap<drop:drop=maxf(0.,gap)
	return drop


# This is also the input to the diver's repeater, including in replays.
# No range or hidden map content. Point back along the OLD cable before
# signalling the next branch at the shaft, so a player never has to
# chase a diagonal through rock. Returning to the stove uses the same bus.
func repeater(d,port:Vector2,stage:String,usable:bool)->Dictionary:
	var target:=port
	var side:=int(signf(port.x-origin.x))
	var offset:float=d.actor.x-origin.x
	if absf(offset)>4 and side*offset<=0.:
		target=origin
		target.y=stop(int(signf(offset))).y
	var delta:Vector2=target-d.actor
	var dx:=int(signf(delta.x)) if absf(delta.x)>4. else 0
	var dy:=int(signf(delta.y)) if absf(delta.y)>2. else 0
	if absf(offset)<=4 and dy:dx=0
	return {"compass":Vector2i(dx,dy),"use":usable,"phase":stage,
		"stars":-1,"aim":Vector2i.ZERO,"gear":-1,"done":stage=="done"}


const TEX_BRIDGE_DECK := "res://game/art/v37/props/bridge_deck_tile.png"
const TEX_BRIDGE_ANCHOR_L := "res://game/art/v37/props/bridge_anchor_left.png"
const TEX_BRIDGE_ANCHOR_R := "res://game/art/v37/props/bridge_anchor_right.png"
const TEX_SOFT_GLOW := "res://game/art/v23/vfx/soft_glow.png"
const TEX_LOOT_GLOW := "res://game/art/v23/vfx/vfx_loot_orb_glow.png"
static var _tex_cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var loaded: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path + ".import")):
		var res = load(path)
		if res is Texture2D:
			loaded = res
	if loaded == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_tex_cache[path] = loaded
	return loaded


func deck(d,c:CanvasItem,cam:Vector2,t:float,tone:Color)->void:
	if absf(origin.y-cam.y-135.)>340.:return
	var deck_tex := _tex(TEX_BRIDGE_DECK)
	var anch_l := _tex(TEX_BRIDGE_ANCHOR_L)
	var anch_r := _tex(TEX_BRIDGE_ANCHOR_R)
	var glow_tex := _tex(TEX_SOFT_GLOW)
	var orb_tex := _tex(TEX_LOOT_GLOW)
	var deck_tint := Color.WHITE.lerp(tone, 0.22)
	var glow_pulse := 0.5 + 0.5 * sin(t * 3.4)
	var anch_sz := 14.5
	for side:int in [-1,1]:
		var end:=stop(side)
		var width:=absi(roundi((end.x-origin.x)/TILE))
		for i in range(width+1):
			var at:=end-Vector2(side*(width-i)*TILE,0)
			var p:=(at-cam+Vector2(0,10)).round()
			if not Ink.WINDOW.has_point(p):continue
			var cell:Vector2i=d.tile_at(at)
			if d.cave.solid(cell.x,cell.y) or not d.surveyed(cell):continue
			var k:int=cell.y*d.cave.width+cell.x+d.cave.half_width
			if not d.sight.visible[k]:continue
			var left_x := p.x - 10.0
			if deck_tex != null:
				var half_w := float(deck_tex.get_width()) * 0.5
				var src_x := 0.0 if posmod(cell.x, 2) == 0 else half_w
				c.draw_texture_rect_region(deck_tex, Rect2(left_x, p.y - 0.5, 20.0, 9.5), Rect2(src_x, 0.0, half_w, float(deck_tex.get_height())), deck_tint)
			if d.cave.solid(cell.x - 1, cell.y) or (side == 1 and i == 0) or (side == -1 and i == width):
				if anch_l != null:
					c.draw_texture_rect(anch_l, Rect2(left_x - 1.5, p.y - 2.0, anch_sz, anch_sz), false, deck_tint)
				if glow_tex != null:
					var rp := Vector2(left_x + 4.0, p.y + 3.8)
					c.draw_texture_rect(glow_tex, Rect2(rp - Vector2.ONE * 5.0, Vector2.ONE * 10.0), false, Color(tone.r, tone.g, tone.b, 0.34 + 0.16 * glow_pulse))
			if d.cave.solid(cell.x + 1, cell.y) or (side == -1 and i == 0) or (side == 1 and i == width):
				if anch_r != null:
					c.draw_texture_rect(anch_r, Rect2(left_x + 20.0 - anch_sz + 1.5, p.y - 2.0, anch_sz, anch_sz), false, deck_tint)
				if glow_tex != null:
					var rp := Vector2(left_x + 16.0, p.y + 3.8)
					c.draw_texture_rect(glow_tex, Rect2(rp - Vector2.ONE * 5.0, Vector2.ONE * 10.0), false, Color(tone.r, tone.g, tone.b, 0.34 + 0.16 * glow_pulse))
			var pulse:=fposmod(t*4.-i,5.)
			if pulse<1. and orb_tex != null:
				var gx := p.x + (pulse - 0.5) * float(side) * 19.0
				var ga := sin(pulse * PI) * 0.92
				c.draw_texture_rect(orb_tex, Rect2(gx - 5.0, p.y - 2.0, 10.0, 5.0), false, Color(tone.r, tone.g, tone.b, ga))


static func pointer(c:CanvasItem,p:Vector2,t:float,signs:Dictionary,tone:Color)->void:
	if signs.is_empty() or signs.done:return
	var acting:bool=signs.aim!=Vector2i.ZERO
	var aim:=Vector2(signs.aim if acting else signs.compass).normalized()
	# A turn or shot is a local action, distinct from the two travelling
	# chevrons on the cable. The same distinction drives the pilot.
	if acting:
		tone=Color("ffe198")
		var center:=(p+aim*23.).round()
		c.draw_circle(center,6.,EDGE)
		c.draw_arc(center,5.,0,TAU,14,tone,1.)
	if signs.use:
		Ink._spark(c,p+Vector2(0,-19+sin(t*4)),tone)
	if aim!=Vector2.ZERO and (not signs.use or signs.phase=="wheel"):
		for i in (1 if acting else 2):
			var tip:=(p+aim*(25. if acting else 19.+5*i+sin(6.*t))).round()
			for side:int in [-1,1]:
				var tail:=(tip-aim*3.+aim.orthogonal()*side*3.).round()
				c.draw_line(tail,tip,EDGE,3.)
				c.draw_line(tail,tip,tone if i or acting else Color(tone,.65),1.6)
