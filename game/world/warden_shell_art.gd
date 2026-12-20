extends RefCounted
## B002. Every closed view is an orthographic Y-axis render of the same
## faceted model. The front rim and the complete shell are separate passes
## from view zero. The socket between those planes hides the actual limbs.
const Frames=preload("res://game/world/warden_shell_frames.gd")
const BASE=preload("res://game/art/keepers/B002_closed.png")
const LIP=preload("res://game/art/keepers/B002_rim.png")
const TILES=preload("res://game/art/keepers/B002_turn.png")
const SHEET_COLS:=10
const SIZE:=Vector2(352,248)
const AXLE:=Vector2(25,-65)*(153./712.)
const SOLE:=39.
const SADDLE:=Vector2(0,3.5)
# Start and end of each reach, final shoulder socket in model space,
# then three independent final rotations at shoulder, knee and ankle.
const STOW:={
	"foot_back":[0.,.36,Vector2(23,-9),.82,1.26,.96],
	"haunch":[.12,.55,Vector2(33,-17),.76,1.25,1.46],
	"foot_far":[.25,.68,Vector2(-30,-16),-.69,-1.14,-1.13],
	"shoulder":[.38,.83,Vector2(-20,-17),-.79,-1.27,-1.22]
}


static func _plane(texture:Texture2D)->Texture2D:
	var image:=texture.get_image()
	if image.is_compressed(): image.decompress()
	image.resize(704,496,Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(image)


# The far rear leg was painted behind the belly. Continue the cut-off
# shin with the matching plate of the near ankle so the heel cannot float
# when the belly rises between steps.
static func _far_shin(piece:Array)->void:
	var painted:Image=preload("res://game/art/keepers/B002.png").get_image()
	if painted.is_compressed():painted.decompress()
	var leg:=Image.create(151,139,false,Image.FORMAT_RGBA8)
	for y in 93:
		var span:=roundi(40.+minf(y,38)*.25)
		var cx:=89-roundi(y*.135)
		leg.blit_rect(painted,Rect2i(607-span,354+y,2*span,1),Vector2i(cx-span,y))
		for x in range(cx-span,cx+span):
			var paint:=leg.get_pixel(x,y)
			leg.set_pixel(x,y,Color(paint*.64,paint.a))
	var foot:Image=piece[1].get_image()
	var origin:=Vector2(345,360)
	leg.blend_rect(foot,Rect2i(Vector2i.ZERO,foot.get_size()),Vector2i(piece[2]-origin))
	leg.fix_alpha_edges()
	piece[1]=ImageTexture.create_from_image(leg)
	piece[2]=origin


static func build(pieces:Array,r)->void:
	var cap_id:int=r.bones.find("shell")
	var neck_id:int=r.bones.find("neck")
	for piece in pieces:
		if piece[0]==r.bones.find("foot_back"):_far_shin(piece)
		if piece[0]==cap_id:
			piece[1]=_plane(LIP)
			piece[2]=Vector2(28,2)
			break
	# The two far feet are occluded by the whole belly. The head and
	# both near paws pass behind the overhanging mineral lip only.
	var at:=pieces.find_custom(func(piece):return piece[0]==neck_id)
	pieces.insert(at,[0,_plane(BASE),Vector2(28,2),0])


static func sealed(s:Dictionary)->bool:
	return s.has("carapace") and s.carapace.fold>=.999


static func turn(c:CanvasItem,run:Dictionary,center:Vector2,ink:Color)->void:
	var index:=Frames.frame(run)
	var bounds:Array=Frames.SILHOUETTES[index]
	var frame:=Rect2(Vector2(index%SHEET_COLS,floori(index/float(SHEET_COLS)))*SIZE,SIZE)
	var scale:=Vector2(-run.face,1.)*float(run.scale)
	var at:Vector2=center+Vector2.DOWN*(SOLE-bounds[0]*Frames.PIXEL)*run.scale
	c.draw_set_transform(at,0.,scale)
	var dims:=SIZE*Frames.PIXEL
	c.draw_texture_rect_region(TILES,Rect2(-dims*.5,dims),frame,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _joint(at:Vector2,to:Vector2,angle:float)->Transform2D:
	return Transform2D(angle,to).translated_local(-at)


## Preserve the lengths of all three bones. A paw first peels off the
## floor, curls its claws, then follows the bent knee behind the rim.
static func _leg(r,bones:Array[Transform2D],plane:Transform2D,upper:int,fold:float)->void:
	var leg:Array=r.feet[upper]
	var clip:Array=STOW[r.bones[upper]]
	var v:=clampf((fold-clip[0])/(clip[1]-clip[0]),0.,1.)
	var a:Vector2=r.pivot[upper]
	var b:Vector2=r.pivot[leg[0]]
	var c:Vector2=r.pivot[leg[1]]
	var paw:Vector2=r.tip[leg[1]]
	var start:=a+Vector2(leg[2],SOLE)-paw
	var side:float=1. if leg[5] else -1.
	var hinge:Vector2=start.lerp(clip[2],smoothstep(.16,1.,v))
	var lift:=sin(PI*v)
	hinge+=Vector2(-side*2.9,-5.7)*lift
	var arm:=_joint(a,hinge,clip[3]*smoothstep(.11,.98,v)+side*.17*lift)
	var shin:=_joint(b,arm*b,clip[4]*smoothstep(.04,.83,v))
	var toe:=_joint(c,shin*c,clip[5]*smoothstep(.17,.92,v)+side*.41*sin(PI*smoothstep(0.,.57,v)))
	bones[upper]=plane*arm
	bones[leg[0]]=plane*shin
	bones[leg[1]]=plane*toe


## A braced jaw closes before the head pulls back on a curved path. The
## belly settles as the final foreleg leaves the floor. These are rigid
## transforms in source space, also used in reverse during the recovery.
static func fold_pose(r,run:Dictionary,plane:Transform2D)->Array[Transform2D]:
	var bones:Array[Transform2D]=[]
	bones.resize(r.bones.size())
	bones.fill(plane)
	var fold:float=run.fold
	var drop:=smoothstep(.30,.56,fold)
	var shift:=SADDLE.lerp(Vector2.DOWN*(SOLE-Frames.SILHOUETTES[0][0]*Frames.PIXEL)-AXLE,drop)
	var shell:=plane.translated_local(shift)
	bones[0]=shell
	bones[r.bones.find("shell")]=shell
	var pull:=smoothstep(.63,1.,fold)
	var brace:=sin(PI*smoothstep(.01,.68,fold))
	var neck:int=r.bones.find("neck")
	var jaw:int=r.bones.find("jaw")
	var joint:Vector2=r.pivot[neck]
	# Track the descending rim until the last claw is out of the way.
	var socket:=joint+Vector2(-7.,10.)*drop
	var path:=socket.lerp(Vector2(19,-7),pull)+Vector2(-3.4,-3.1)*brace+Vector2(0.,3.9)*sin(PI*pull)
	var head:=_joint(joint,path,.13*brace+.15*pull)
	var hinge:Vector2=r.pivot[jaw]
	bones[neck]=plane*head
	bones[jaw]=bones[neck]*_joint(hinge,hinge,.83*smoothstep(.12,.61,fold))
	for upper in r.feet:_leg(r,bones,plane,upper,fold)
	return bones
