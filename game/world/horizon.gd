extends RefCounted
## Region plates cover the full viewport. Colours feather at the boundary
## of neighbouring habitats in world space. Camera movement never reveals
## an atlas seam or a different fallback drawing behind a cave opening.
const Habitat=preload("res://game/world/habitats.gd")
const PLATES: Array[Texture2D]=[
	preload("res://game/art/horizons/biomes-1.png"),preload("res://game/art/horizons/biomes-2.png"),
	preload("res://game/art/horizons/biomes-3.png"),preload("res://game/art/horizons/biomes-4.png")
]
const SCALE := Vector2(1.5,1.5)
const RIDGES:Array[Texture2D]=[
	preload("res://game/art/horizons/mist-1.png"),preload("res://game/art/horizons/mist-2.png"),
	preload("res://game/art/horizons/mist-3.png"),preload("res://game/art/horizons/mist-4.png")
]
const INK=preload("res://game/world/cavern_ink.gdshader")
const VIEW := Vector2(480,270)
const HALF := VIEW*.5
const LIGHT:=[0.0,.78,.71,.76,.72,.60,.72,.63,.61,.83,.65,.67,.70,.72,.75,.81,.67]
const GRADE:=[Color.WHITE,Color("bce3fa"),Color("ffd6de"),Color("ffded9"),Color("c8edff"),
	Color("99d4f2"),Color("a2ddff"),Color("d9daff"),Color("bdcfff"),Color("94d5ff"),
	Color("c0d6ff"),Color("ffb3cd"),Color("bfdebf"),Color("d0cdff"),Color("ede4ea"),
	Color("ffd4cc"),Color("d5ceff")]
const COLUMNS := 13
const ROWS := 10
var _xy:=PackedVector2Array()
var _indices:=PackedInt32Array()
var _labels:Dictionary={}
var _mixes:Dictionary={}
var _span:=Vector2(1940,1600)
var _seed:int
const Profile=preload("res://game/world/cavern_sculpt.gd")
var district:=0
var theme:=0
var _sky:int
var _samples:Array[Dictionary]=[]
var _layers:Dictionary={}
var _brushes:Dictionary={}
var _last:Array=[]
var _parent:=RID()


func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE:
		for rid in _layers.values():
			RenderingServer.free_rid(rid)


func _sheet(k:int,drift:Vector2)->RID:
	if not _layers.has(k):
		var id:=RenderingServer.canvas_item_create()
		var brush:=ShaderMaterial.new()
		brush.shader=INK
		brush.set_shader_parameter("ridge",RIDGES[(k-1)/4])
		RenderingServer.canvas_item_set_material(id,brush.get_rid())
		RenderingServer.canvas_item_set_draw_behind_parent(id,true)
		RenderingServer.canvas_item_set_default_texture_filter(id,RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR)
		RenderingServer.canvas_item_set_parent(id,_parent)
		RenderingServer.canvas_item_set_draw_index(id,k)
		_layers[k]=id
		_brushes[k]=brush
	_brushes[k].set_shader_parameter("drift",drift)
	_last.append(k)
	return _layers[k]


func _init()->void:
	for y in ROWS:
		for x in COLUMNS:
			_xy.append(Vector2(x*40,y*30))
			if x+1<COLUMNS and y+1<ROWS:
				var i:=x+y*COLUMNS
				_indices.append_array(PackedInt32Array([i,i+1,i+COLUMNS+1,i,i+COLUMNS+1,i+COLUMNS]))


func resize(bounds:Vector2i)->void:
	_span=Vector2(bounds)*20.0
	_labels.clear()
	_mixes.clear()


static func region(zone:int,offset:Vector2,span:=Vector2(1940,1600))->Rect2:
	var sheet:Texture2D=PLATES[(zone-1)/4]
	var size:=sheet.get_size()*.5
	var origin:=Vector2((zone-1)%2,((zone-1)/2)%2)*size
	var extent:=VIEW*SCALE
	var pan:=(size-extent)*.5-Vector2(9,10)
	# Stop in the overscan, even near an edge of the world. Keep samples
	# centred on the same texels when walking in either direction.
	# A short-range component carries the nearby silhouette. Keep a
	# second, slow translation across the full depth of a large world,
	# even thousands of pixels from the original biome reference point.
	var near:=Vector2(tanh(offset.x*.0021),tanh(offset.y*.0071))
	var far:=(offset/span).clamp(-Vector2.ONE,Vector2.ONE)
	var scroll:=near.lerp(far,.45)*pan
	return Rect2((origin+(size-extent)*.5+scroll).round()+Vector2(.015625,.015625),extent)


func _label(p:Vector2i)->int:
	if not _labels.has(p):
		_labels[p]=Habitat.zone_at(p.x,p.y,_seed,_sky)
	return _labels[p]


func _mix(p:Vector2i)->Dictionary:
	if _mixes.has(p):
		return _mixes[p]
	# Shared lattice nodes keep an irregular biome change continuous in
	# both axes. The two-stage kernel spans three cells, even while the
	# camera is travelling vertically down a narrow shaft.
	var blend:Dictionary={}
	for dx in range(-1,2):
		for dy in range(-1,2):
			var key:=_label(p+Vector2i(dx,dy))
			var weight:float=(.6 if dx==0 else .2)*(.5 if dy==0 else .25)
			blend[key]=float(blend.get(key,0.0))+weight
	_mixes[p]=blend
	return blend


func weights(world:Vector2)->Dictionary:
	# A four-tap, smooth world-space interpolation. The warp bends the
	# transition along the cave wall rather than drawing a rectangular seam.
	if _labels.is_empty() and not _mixes.is_empty():
		_mixes.clear()
	var q:=world/20.0-Vector2(.5,.5)
	q+=Vector2(.34*sin(q.y*.87)+.17*sin(q.y*1.5+q.x),.32*sin(q.x*.91)+.12*sin(q.x*1.64-q.y*.6))
	var cell:=Vector2i(q.floor())
	var uv:=q-Vector2(cell)
	var a:=smoothstep(0.0,1.0,uv.x)
	var b:=smoothstep(0.0,1.0,uv.y)
	var result:Dictionary={}
	for d:Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
		var w:=(a if d.x else 1.0-a)*(b if d.y else 1.0-b)
		if w<=0.000001:
			continue
		var mix_at:=_mix(cell+d)
		for k:int in mix_at:
			result[k]=float(result.get(k,0.0))+w*float(mix_at[k])
	if theme and district>0:
		var area:=Profile.local_weight(world.y/20.0,district)*.89
		if area>.00001:
			for zone:int in result:result[zone]*=1.0-area
			result[theme]=float(result.get(theme,0.0))+area
	return result


func draw(c:CanvasItem,cam:Vector2,eye:Vector2,anchors:PackedVector2Array,planet:int,climate:int)->void:
	if _seed!=planet or _sky!=climate or _labels.size()>4096:
		_seed=planet
		_sky=climate
		_labels.clear()
		_mixes.clear()
	_samples.clear()
	if _parent!=c.get_canvas_item():
		_parent=c.get_canvas_item()
		for layer in _layers.values():
			RenderingServer.canvas_item_set_parent(layer,_parent)
	for k in _last:
		RenderingServer.canvas_item_clear(_layers[k])
	_last.clear()
	var visible:Dictionary={}
	var center:=cam+HALF
	var hub:=eye.lerp(center,.83)
	for at in _xy:
		var w:=weights(hub+(at-HALF)*Vector2(.29,.32))
		_samples.append(w)
		for k in w:visible[k]=true
	var layers:=visible.keys()
	layers.sort()
	var sum:=PackedFloat32Array()
	sum.resize(_xy.size())
	var colors:=PackedColorArray()
	colors.resize(_xy.size())
	var uv:=PackedVector2Array()
	uv.resize(_xy.size())
	for k:int in layers:
		var sheet:Texture2D=PLATES[(k-1)/4]
		var ref:=Vector2(0,125) if k==theme and district else anchors[k]
		var src:=region(k,center-ref,_span)
		var distance:=region(k,(center-ref)*.31,_span)
		var plane:=_sheet(k,(distance.position-src.position)/sheet.get_size())
		var grade:Color=GRADE[k]*float(LIGHT[k])
		if theme>0 and district:
			var accent:Color=Profile.TINT[theme]
			grade=grade.lerp((accent*.61+GRADE[theme]*.39)*.78,.23)

		for i in _xy.size():
			var weight:float=_samples[i].get(k,0.0)
			sum[i]+=weight
			# Source-over, normalised in fixed order. The lowest surface
			# always paints an opaque base through an interpolated triangle.
			var alpha:=weight/sum[i] if sum[i]>0.00001 else 1.0
			colors[i]=Color(grade,alpha)
			uv[i]=(src.position+_xy[i]*SCALE)/sheet.get_size()
		RenderingServer.canvas_item_add_triangle_array(plane,_indices,_xy,colors,uv,
				PackedInt32Array(),PackedFloat32Array(),sheet.get_rid())
