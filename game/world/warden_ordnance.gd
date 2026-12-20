extends RefCounted
## Sweep a round projectile over local map objects, never over the whole
## cave. The first contact is expressed as travelled fraction and a normal.
const NONE:=Vector3(2.,0.,0.)
const HARD_PROPS:=["pot","crate","chest","door","rotor","tablet"]
const CRYSTAL:=["relic","ore","chip","icicle","crystal","spire"]


static func _sweep(a:Vector2,b:Vector2,lo:Vector2,hi:Vector2,r:float)->Vector3:
	var delta:=b-a
	var first:=a-a.clamp(lo,hi)
	if first.length_squared()<=r*r:
		# A cast released by a ceiling, wall or pedestal must be able to
		# pull away. Do not immediately hit its own launch face.
		if first.is_zero_approx():
			var gap:=(a-lo).min(hi-a)
			var offset:=a-(lo+hi)*.5
			first=Vector2(signf(offset.x),0.) if gap.x<gap.y else Vector2(0.,signf(offset.y))
			if first.is_zero_approx():first=-delta
			if minf(gap.x,gap.y)<.01 and delta.dot(first)>0.:return NONE
		elif delta.dot(first)>=0.:return NONE
		var n:=first.normalized()
		return Vector3(0.,n.x,n.y)
	var hit:=NONE
	if not is_zero_approx(delta.x):
		var sx:=-signf(delta.x)
		var u:=((lo.x if sx<0. else hi.x)+sx*r-a.x)/delta.x
		var y:=a.y+u*delta.y
		if u>=0. and u<=1. and y>=lo.y and y<=hi.y:return Vector3(u,sx,0.)
	if not is_zero_approx(delta.y):
		var sy:=-signf(delta.y)
		var u:=((lo.y if sy<0. else hi.y)+sy*r-a.y)/delta.y
		var x:=a.x+u*delta.x
		if u>=0. and u<=1. and x>=lo.x and x<=hi.x:return Vector3(u,0.,sy)
	# A diagonal near miss must not hit the empty corner of the expanded
	# square. Check the four circular caps on the actual tile instead.
	for corner:Vector2 in [lo,Vector2(lo.x,hi.y),hi,Vector2(hi.x,lo.y)]:
		var u:=Geometry2D.segment_intersects_circle(a,b,corner,r)
		if u<0. or u>=hit.x:continue
		var n:=corner.direction_to(a.lerp(b,u))
		if n.dot(delta)<-.00001:hit=Vector3(u,n.x,n.y)
	return hit


static func _piece(mine,cell:Vector2i)->String:
	if not "sites" in mine or not mine.sites:return ""
	var sites=mine.sites
	var part:Dictionary=sites.pieces.get(cell,{})
	if part.get("kind","") not in HARD_PROPS:return ""
	var status:int=sites._status(mine,sites.rooms[part.which],part)
	if status<0 or status==2:return ""
	return "wood" if part.kind in ["chest","crate"] else "bronze"


static func trace(d,a:Vector2,b:Vector2,r:float)->Dictionary:
	if a.is_equal_approx(b):return {}
	var low:Vector2i=d.tile_at(a.min(b)-Vector2.ONE*r)
	var high:Vector2i=d.tile_at(a.max(b)+Vector2.ONE*r)
	var mine=d.cave
	var flora=d.flora if "flora" in d else null
	var best:=NONE
	var material:=""
	var struck:=Vector2i.ZERO
	var brush=null
	var bounds:=Rect2()
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var cell:=Vector2i(x,y)
			var corner:=Vector2(cell*20)
			var block:bool=mine.solid(x,y)
			var prop:=_piece(mine,cell)
			var stem=flora._occupied.get(cell) if flora else null
			var hit:=NONE
			var shape:=Rect2(corner,Vector2(20,20))
			var kind:=""
			if block:
				hit=_sweep(a,b,corner,corner+Vector2(20.,20.),r)
				if hit.x>=best.x:continue
				var tile:String=mine.tile(x,y) if mine.has_method("tile") else "rock"
				kind=prop if not prop.is_empty() else ("crystal" if tile in CRYSTAL else "stone")
			elif not prop.is_empty():
				shape=Rect2(corner+Vector2(2,3),Vector2(16,17))
				hit=_sweep(a,b,shape.position,shape.end,r)
				kind=prop
			elif stem and not stem.broken:
				# Rooted plants lean cosmetically. Their contact volume stays
				# fixed when motion is reduced, and across save / restore.
				var root:Vector2=stem.root
				var tip:=root+Vector2(0,stem.height if stem.hanging() else -stem.height)
				var size:=Vector2(minf(7.,stem.radius*.57),0)
				shape=Rect2(root.min(tip)-size,Vector2(size.x*2.,stem.height))
				hit=_sweep(a,b,shape.position,shape.end,r)
				kind="wood" if stem.woody() else "leaf"
			if hit.x>=best.x:continue
			best=hit
			bounds=shape
			material=kind
			struck=cell
			brush=stem if kind in ["leaf","wood"] and prop.is_empty() else null
	if "caches" in d:
		for cache:Dictionary in d.caches:
			if cache.x<low.x or cache.x>high.x or cache.y<low.y or cache.y>high.y:continue
			var cell:=Vector2i(cache.x,cache.y)
			var pivot:=Vector2(cell*20)+Vector2(10,10)
			var fruit:bool=cache.get("kind")=="fruit"
			var box:=Vector2(4,4) if fruit else Vector2(8,7.5)
			var hit:=_sweep(a,b,pivot-box,pivot+box,r)
			if hit.x>=best.x:continue
			best=hit
			bounds=Rect2(pivot-box,box*2.)
			material="leaf" if fruit else "bronze"
			struck=cell
			brush=null
	if best==NONE:return {}
	var outward:=Vector2(best.y,best.z)
	var center:=a.lerp(b,best.x)
	var at:=center.clamp(bounds.position,bounds.end)
	if at.is_equal_approx(center):
		# A newly settled tile can engulf a previously airborne centre.
		# Snap the impact to its near face, never to an interior point.
		if absf(outward.x)>absf(outward.y):at.x=bounds.end.x if outward.x>0. else bounds.position.x
		else:at.y=bounds.end.y if outward.y>0. else bounds.position.y
	return {"at":at,"center":center,"normal":outward,"kind":material,"cell":struck,"brush":brush}


static func shake(d,hit:Dictionary,axis:Vector2)->void:
	# A hit bends the living growth without opening a quest cache,
	# awarding resources, mining a vein or writing to the harvest ledger.
	var stem=hit.brush
	if stem and Game.settings.get("motion",true):
		stem.force=signf(axis.x)*1.13 if absf(axis.x)>.1 else .83
		if not d.flora._stirred.has(stem):d.flora._stirred.append(stem)
