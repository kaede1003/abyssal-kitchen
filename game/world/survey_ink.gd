extends RefCounted
## A shared, CPU-painted relief chart. Callers supply the surveyed cells only.
## Edges and mineral veins are joined exclusively through that same mask.
const Habitat = preload("res://game/world/habitats.gd")
const ORES := ["stone","ore","spice","cap","eel","crystal","chip","relic"]
const WATER := {"water":Color("2babe6"), "swamp":Color("9aca54"), "lava":Color("ff6c35")}
const OPEN := ["air","water","lava","swamp","site_pot","site_crate","site_chest"]
const RIM := [Color("93ceba"), Color("95d493"), Color("f4bd85"), Color("efb162"), Color("7ad7a0"),
	Color("82d8d0"), Color("87c9f2"), Color("df9bcc"), Color("b2e6f9"), Color("75c6df"),
	Color("b6a9ff"), Color("ce88c8"), Color("b4cf63"), Color("85acff"), Color("d6a77a"), Color("f48858"), Color("db92f9")]
const ROCK := {"obsidian":Color("554781"),"bedrock":Color("525374"),"dense":Color("476584"),
	"sand":Color("af7349"),"spire":Color("9376bf"),"icicle":Color("82d2eb"),"gate":Color("dd9243")}
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var _paper:Image
var _plate:ImageTexture
var _pitch:=0
var _bounds:=Rect2i()
var _revision:=-1
var _last_poll:=-1.0
var _cells:={}
var _lit:={}
var _liquid:={}


func _tone(c:Color,lit:bool)->Color:
	if lit:return c
	var v:float=c.get_luminance()
	return Color(.057+.41*v,.089+.49*v,.13+.54*v)


func _stripe(rect:Rect2i,side:int,level:int,width:int,color:Color)->void:
	match side:
		0:rect.position.y+=level;rect.size.y=width
		1:rect.position.x=rect.end.x-level-width;rect.size.x=width
		2:rect.position.y=rect.end.y-level-width;rect.size.y=width
		3:rect.position.x+=level;rect.size.x=width
	_paper.fill_rect(rect,color)


func _seam(rect:Rect2i,p:Vector2i,key:String,light:Color,noise:int)->void:
	if _pitch<4:
		_paper.fill_rect(rect,light)
		return
	var unit:=maxi(1,_pitch/7)
	var half:=_pitch/2
	var core:=rect.position+Vector2i(half,half)
	for dir:Vector2i in DIRECTIONS:
		if _cells.get(p+dir,"")!=key:continue
		var joint:=core+dir*half
		var strip:=Rect2i(core.min(joint),(core-joint).abs()+Vector2i.ONE).grow(unit-1)
		_paper.fill_rect(strip.intersection(rect), light.darkened(.24))
	var offset:=Vector2i(noise%3-1,(noise/3)%3-1)*unit
	# Keep the outermost pixel for a connection to a matching neighbour.
	var radius:=maxi(1,mini((_pitch-3)/2,unit+((noise/7)%2)))
	if _pitch>=7:
		var inset:=Vector2i.ONE*(radius+1)
		core=(core+offset).clamp(rect.position+inset,rect.end-inset-Vector2i.ONE)
	var crystal:=Rect2i(core-Vector2i.ONE*radius,Vector2i.ONE*(radius*2+1))
	var gem:=crystal.intersection(rect)
	_paper.fill_rect(gem,light.darkened(.50))
	_paper.fill_rect(Rect2i(core-Vector2i(radius,0),Vector2i(radius*2+1,unit)).intersection(rect),light)
	_paper.fill_rect(Rect2i(core-Vector2i(0,radius),Vector2i(unit,radius+1)).intersection(rect),light.lightened(.25))
	if _pitch>=12:
		_paper.fill_rect(Rect2i(core+Vector2i(-unit,-unit),Vector2i.ONE*unit),light.lightened(.53))
		_paper.fill_rect(Rect2i(rect.position+Vector2i(unit,_pitch-2*unit),Vector2i.ONE*unit),light.darkened(.09))


func _cell(d,p:Vector2i,key:String)->void:
	var rect:=Rect2i((p-_bounds.position)*_pitch,Vector2i.ONE*_pitch)
	var lit:=_lit.has(p)
	var noise:=posmod(hash(p),997)
	var unit:=maxi(1,_pitch/9)
	var zone:=Habitat.zone_at(p.x,p.y,d.cave.seed_id,Game.s.climate)
	var rim:Color=RIM[zone]
	var tint:=_tone(rim,lit)
	var hollow:=key in OPEN
	var walk:=Color("247685").lerp(rim,.095)
	var base:=Color("223053").lerp(rim,.09)
	if key.begins_with("site_"):
		base=Color("80584a")
		tint=_tone(Color("ffd590"),lit)
	else:base=ROCK.get(key,base)
	if hollow:base=walk
	var shade:=_tone(base,lit)
	_paper.fill_rect(rect,shade)
	if _pitch<4:
		if key in WATER:_paper.fill_rect(rect,_tone(WATER[key],lit))
		elif key in ORES and key!="stone":_paper.fill_rect(rect,_tone(Color(d.ORE_COLORS[key]),lit))
		elif not hollow and _cells.get(p+Vector2i.UP,"") in OPEN:_stripe(rect,0,0,1,tint)
		return
	if key in WATER:
		var h:int=_liquid[p]
		var wet:=Rect2i(rect.position+Vector2i(0,_pitch-h),Vector2i(_pitch,h))
		var fluid:=_tone(WATER[key],lit)
		_paper.fill_rect(wet,fluid.darkened(.24))
		if h<_pitch or _cells.get(p+Vector2i.UP,"")!=key:
			_stripe(wet,0,0,mini(unit,h),fluid.lerp(tint,.27).lightened(.24))
		if h>=5*unit and noise%4==0:
			_paper.fill_rect(Rect2i(wet.position+Vector2i(unit,3*unit),Vector2i(3*unit,unit)),fluid)
		return
	if hollow:
		for i in 4:
			var neighbour:String=_cells.get(p+DIRECTIONS[i],"")
			if neighbour in OPEN:continue
			# Short bevels cut into the passage, without touching neighbours.
			_stripe(rect,i,unit,unit,shade.darkened(.15))
			_stripe(rect,i,0,unit,shade.darkened(.37))
		if noise%5==1 and _pitch>=6:
			var speck:=rect.position+Vector2i(_pitch/3,_pitch/3)
			_paper.fill_rect(Rect2i(speck,Vector2i.ONE*unit),shade.lightened(.24))
			if noise%3==1:
				_paper.fill_rect(Rect2i(speck+Vector2i(2*unit,unit),Vector2i.ONE*unit),shade.lightened(.12))
		return
	# Broken striations inside the wall run under a single contiguous ledge.
	var strata:=shade.lerp(tint,.20)
	if key.begins_with("site_"):
		_stripe(rect,0,0,unit,strata)
		_stripe(rect,3,0,unit,shade.darkened(.36))
	elif _pitch>=6:
		var band:=Rect2i(rect.position+Vector2i(unit,unit*(2+noise%3)),Vector2i(unit*(2+noise%2),unit))
		_paper.fill_rect(band,strata)
	for side in 4:
		var near:String=_cells.get(p+DIRECTIONS[side],"")
		if near in OPEN or (side==0 and p.y==0):
			var edge:=tint.darkened([0.,.18,.31,.12][side])
			_stripe(rect,side,unit,unit,shade.lerp(edge,.38))
			_stripe(rect,side,0,unit,edge)
			if side==0 and _pitch>=7:
				_paper.fill_rect(Rect2i(rect.position+Vector2i(unit*(1+noise%3),0),Vector2i(2*unit,unit)),edge.lightened(.19))
		elif near.is_empty():
			_stripe(rect,side,0,unit,shade.darkened(.42))
	if key in ORES:_seam(rect,p,key,_tone(Color(d.ORE_COLORS[key]),lit),noise)


# A wide chart may contain an entire planet's survey. Panning a local
# window only needs its visible rectangle plus one neighbour for seams.
static func _crop(cells:Dictionary,area:Rect2i)->Dictionary:
	if cells.size()<=area.get_area()*2:return cells
	var patch:={}
	for y in range(area.position.y-1,area.end.y+1):
		for x in range(area.position.x-1,area.end.x+1):
			var p:=Vector2i(x,y)
			if cells.has(p):patch[p]=cells[p]
	return patch


func _shift(area:Rect2i,cells:Dictionary,lit:Dictionary,fluid:Dictionary)->Dictionary:
	# Copy the overlap in native pixels. A changed neighbour may alter a
	# ledge, vein or waterline even when this tile did not itself change.
	var common:=area.intersection(_bounds)
	if common.get_area()<area.get_area()/2:
		_paper.fill(Color(0,0,0,0))
		return cells
	if area.position!=_bounds.position:
		var source:=Rect2i((common.position-_bounds.position)*_pitch,common.size*_pitch)
		var saved:=_paper.get_region(source)
		_paper.fill(Color(0,0,0,0))
		_paper.blit_rect(saved,Rect2i(Vector2i.ZERO,source.size),(common.position-area.position)*_pitch)
	var dirty:={}
	for p:Vector2i in _cells:
		if cells.has(p):continue
		if common.has_point(p):
			_paper.fill_rect(Rect2i((p-area.position)*_pitch,Vector2i.ONE*_pitch),Color(0,0,0,0))
		for dir:Vector2i in DIRECTIONS:dirty[p+dir]=true
	for p:Vector2i in cells:
		if cells[p]!=_cells.get(p,""):
			for dir:Vector2i in DIRECTIONS:dirty[p+dir]=true
			dirty[p]=true
		elif not common.has_point(p) or lit.has(p)!=_lit.has(p) or fluid.get(p)!=_liquid.get(p):
			dirty[p]=true
	return dirty


func _refresh(d,area:Rect2i,px:int,record:Dictionary)->bool:
	var cells:=_crop(record,area)
	var lit:={}
	var fluid:={}
	for p:Vector2i in cells:
		var index:int=p.y*d.cave.width+p.x+d.cave.half_width
		if index<d.sight.visible.size() and d.sight.visible[index]:lit[p]=true
		if cells[p] in WATER:
			fluid[p]=clampi(roundi(d.cave.fluid_level(p.x,p.y)*px),1,px)
	if area==_bounds and _pitch==px and _cells==cells and _lit==lit and _liquid==fluid:return false
	var dirty:=cells
	var extent:=area.size*px
	if not _paper or _paper.get_size()!=extent:
		_paper=Image.create(extent.x,extent.y,false,Image.FORMAT_RGBA8)
		_plate=null
	elif _pitch==px:dirty=_shift(area,cells,lit,fluid)
	else:_paper.fill(Color(0,0,0,0))
	_bounds=area
	_pitch=px
	_cells=cells
	_lit=lit
	_liquid=fluid
	for p:Vector2i in dirty:
		if area.has_point(p) and cells.has(p):_cell(d,p,cells[p])
	if DisplayServer.get_name()!="headless":
		if _plate:_plate.update(_paper)
		else:_plate=ImageTexture.create_from_image(_paper)
	return true


func nearby(d,area:Rect2i,px:int)->bool:
	# Re-sample flowing fluids at 10 Hz while stationary. A crossed tile or
	# broken wall refreshes immediately. Cursor and rope move every frame.
	var revision:int=d.sight._revision
	if area==_bounds and _pitch==px and _revision==revision and d.elapsed>=_last_poll and d.elapsed-_last_poll<.1:
		return false
	_last_poll=d.elapsed
	_revision=revision
	var cells:={}
	var cave=d.cave
	for y in range(area.position.y,area.end.y):
		var idx:int=y*cave.width+cave.half_width+area.position.x
		for x in range(area.position.x,area.end.x):
			if d.seen[idx]:
				cells[Vector2i(x,y)]=cave.tile(x,y)
			idx+=1
	return _refresh(d,area,px,cells)


func chart(c:CanvasItem,d,area:Rect2i,px:int,tiles:Dictionary,origin:Vector2)->void:
	if _bounds!=area or px!=_pitch:_refresh(d,area,px,tiles)
	if _plate:c.draw_texture(_plate,origin)


func window(c:CanvasItem,origin:Vector2,clip:Rect2)->void:
	if not _plate:return
	var target:=Rect2(origin,_paper.get_size()).intersection(clip)
	if target.has_area():
		c.draw_texture_rect_region(_plate,target,Rect2(target.position-origin,target.size))


# Insignia shared with the surface log. Index by biome, not depth.
const GLYPHS:=[
	[],[4,14,31,14,4],[17,14,0,17,14],[31,10,4,10,31],
	[4,4,31,4,4],[10,27,27,27,17],[4,21,31,4,14],[1,7,31,14,4],[21,14,31,14,21],
	[17,10,4,4,14],[2,6,14,31,14],[10,21,14,21,10],[4,21,21,14,31],
	[6,12,31,6,12],[4,21,27,21,4],[4,6,23,31,14],[14,17,21,17,14]]
const MAP_GEM := Color("0a172a")

# Tiny native-size icon stamps keep the chef's cyan eyes and gold visor
# legible at the map's 1:1 scale. Dimensions are independent of tile zoom.
const FACE := [
	"....xxxxxxx....", "...xwwwwwwwx...", "..xwwyywwwyyx..",
	"..xbbyyyyybbx..", ".xyybbbbbbbyyx.", ".xbxxxxxxxxxbx.",
	"xgbxxaccxccaxxbgx", "xybxxcccxcccxxbyx", "xgbxxcaxxxacxxbgx",
	".xbxxxxxxxxxbx.", "..xbbbyyybbbx..", "...xxxxxxxxx..."]
# 15×14 derrick. Its suspended line is in column 12.
const WINCH := [
	"..y............", ".xyx...........", "xxxxxxxxxxxxxxx",
	"xyyywyyyyyyywwx", "xgbbgbbgbbgbbbx", ".xsx...xsxxxcxx",
	".xwx..xsx..xax.", ".xsx.xsx....c..", "xxbxxsx.....a..",
	"xygyxx......c..", "xywyxx.....xa..", "xxgxx......xcc.",
	".xsxx..........", "xxxxxx........."]
const CHEST := [
	"..xxxxxxx..", ".xyyyyyyyx.", "xybbbbbbbyx", "xygggggggyx", "xyyywwwyyyx",
	"xgbgywygbgx", "xybbgygbbyx", "xygggggggyx", "xyyyyyyyyyx", ".xxxxxxxxx."]
const COLORS := {"x":"091122","w":"fffbe5","b":"e48e45","y":"ffcd62","g":"89452f","c":"61fff2","a":"069db3","s":"7398b0"}
static var _icons:={}


static func stamp(c:CanvasItem,at:Vector2,name:String,scale:int=1,tint:=Color.WHITE)->void:
	var key:=name+str(scale)
	if not _icons.has(key):
		var rows:Array=FACE if name=="actor" else (WINCH if name=="winch" else CHEST)
		var image:=Image.create(17 if name=="actor" else rows[0].length(),rows.size(),false,Image.FORMAT_RGBA8)
		for y in rows.size():
			var line:String=rows[y]
			var border:=(image.get_width()-line.length())/2
			for x in line.length():
				if COLORS.has(line[x]):image.set_pixel(x+border,y,Color(COLORS[line[x]]))
		if scale>1:image.resize(image.get_width()*scale,image.get_height()*scale,Image.INTERPOLATE_NEAREST)
		_icons[key]=ImageTexture.create_from_image(image)
	var icon:Texture2D=_icons[key]
	c.draw_texture(icon,(at-icon.get_size()*.5).round(),tint)


func cells()->Dictionary:
	return _cells


func known(cell:Vector2i)->bool:
	return _cells.has(cell)


# Cutaway skyline only fills the sky above y = 0. No hidden geology,
# position, or generated feature is looked up to draw this strip.
static var _sky:ImageTexture


static func skyline(c:CanvasItem,clip:Rect2,line:float)->void:
	if line<=clip.position.y:return
	if not _sky:
		var strip:=Image.create(192,36,false,Image.FORMAT_RGBA8)
		for y in 36:
			var tint:=Color("162741").lerp(Color("6c5376"),pow(y/36.,1.5))
			strip.fill_rect(Rect2i(0,y,192,1),tint)
		for i in 29:
			var x:=posmod(hash(i+431),190)+1
			var y:=posmod(hash(i+237),24)+1
			var size:=1 if i%6 else 3
			strip.fill_rect(Rect2i(x-size/2,y,size,1),Color("83abc4"))
			strip.fill_rect(Rect2i(x,y-size/2,1,size),Color("83abc4"))
			strip.set_pixel(x,y,Color("fffad8"))
		for h in 15:
			var half:=floori(sqrt(56.-pow(h-7.,2.)))
			strip.fill_rect(Rect2i(37-half,8+h,half*2+1,1),Color("ffe8aa") if h<9 else Color("ffb67d"))
		for i in 96:
			var back:=roundi(6+5*sin(i*.24)+3*sin(i*.59))
			var front:=roundi(3+3*cos(i*.30)+1.5*cos(i*.53))
			strip.fill_rect(Rect2i(i*2,30-back,2,back+6),Color("25324f"))
			strip.fill_rect(Rect2i(i*2,32-front,2,front+4),Color("17223b"))
		_sky=ImageTexture.create_from_image(strip)
	var h:=minf(36,line-clip.position.y)
	var panel:=Rect2(clip.position.x,line-h,clip.size.x,h)
	c.draw_texture_rect_region(_sky,panel,Rect2(0,36-h,clip.size.x,h))


# Hollow facets are still undiscovered. A gold spark is on its way home.
# A fitted inlay shows its home biome's engraving in the socket.
static func gem(c:CanvasItem,p:Vector2,zone:int,stage:int,lit:bool)->void:
	var size:=8 if lit else 7
	var hue:Color=RIM[zone]
	var color:=hue if lit or stage else hue.darkened(.26)
	for i in range(1-size,size):
		var width:=(size-absi(i))*2
		var y:=p.y+i*2-1
		c.draw_rect(Rect2(p.x-width-1,y,width*2+2,2),MAP_GEM)
		c.draw_rect(Rect2(p.x-width,y,width*2,2),color.lightened(.2) if i<=-1 else color.darkened(.20))
		if width>2:c.draw_rect(Rect2(p.x-width+2,y,width*2-4,2),MAP_GEM)
	if stage==2:
		for j in 5:
			for k in 5:
				if GLYPHS[zone][j] & (16 >> k):
					c.draw_rect(Rect2(p.x-5+k*2,p.y-5+j*2,2,2),hue.lightened(.35))
	elif stage==1:
		c.draw_rect(Rect2(p-Vector2(5,1),Vector2(10,2)),Color("ffc755"))
		c.draw_rect(Rect2(p-Vector2(1,5),Vector2(2,10)),Color("ffc755"))
