extends RefCounted
## The luminous parts of the harvest move with the live plant. The shallow
## reliefs in rock are a second layer, clipped to the surviving stone face.
const Atlas=preload("res://game/world/cavern_atlas.gd")
const GLOW:=[
	Color.WHITE,Color("8afbe1"),Color("ffbf70"),Color("ffd883"),Color("86ffd4"),
	Color("5cf6f1"),Color("ff967b"),Color("ff99de"),Color("bef3ff"),
	Color("68e8ff"),Color("c7a4ff"),Color("ff7897"),Color("c9ef6a"),
	Color("67deff"),Color("ffbf78"),Color("ff8c45"),Color("bb9bff"),
]
const LEAF:=[
	Color.WHITE,Color("4baf74"),Color("be7a56"),Color("df9047"),Color("55aa64"),
	Color("4b989f"),Color("d06779"),Color("ad62b0"),Color("72b3d2"),
	Color("3076ac"),Color("7c6bc5"),Color("ab3c68"),Color("719241"),
	Color("606bb0"),Color("b77046"),Color("c34334"),Color("8861cc")
]
const TEX_BLOOM_PATH:="res://game/art/v38/props/cavern_bloom.png"
static var _bloom_tex:Texture2D
const DARK:=Color("10172c")


static func texture()->Texture2D:
	if _bloom_tex!=null:return _bloom_tex
	if ResourceLoader.exists(TEX_BLOOM_PATH,"Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(TEX_BLOOM_PATH+".import")):
		var res=load(TEX_BLOOM_PATH)
		if res is Texture2D:
			_bloom_tex=res
	if _bloom_tex==null:
		var abs_path:=ProjectSettings.globalize_path(TEX_BLOOM_PATH)
		if FileAccess.file_exists(abs_path):
			var img:=Image.load_from_file(abs_path)
			if img!=null and not img.is_empty():
				_bloom_tex=ImageTexture.create_from_image(img)
	return _bloom_tex


static func halo(c:CanvasItem,where:Vector2,span:Vector2,tint:Color,amount:float)->void:
	if Atlas.halo and amount>.001:
		c.draw_texture_rect(Atlas.halo,Rect2(where-span,span*2),false,Color(tint,amount))


## A bloom remains dim beside the ship and catches more light in the dark.
## Its shape, colour, fruit and removal are owned by the original plant.
static func plant(c:CanvasItem,root:Vector2,stem,t:float)->void:
	var id:int=stem.form
	var code:int=stem.variation
	var zone:int=stem.habitat
	if id<8 or not zone:return
	var wet:=id in [18,19]
	var flower:=id>=8 and id<12
	var cap:=id>=12 and id<16
	var pearl:=id in [20,22,26]
	var fruit:bool=not stem.meal.is_empty()
	if not flower and not cap and not wet and not pearl and not fruit and (id<30 or code%6!=0):return
	if wet and code%3!=1:return
	var light:Color=GLOW[zone]
	var offset:=Vector2.ZERO
	if flower:
		light=light.lerp(Color("ff9968"),.75)
		offset=Vector2(1.5,-13)
	elif cap:
		light=light.lerp(Color("ffc171"),.50)
		offset=Vector2(-3.0,-9.5)
	elif wet:
		offset=Vector2(0,-10)
	elif id>=30:
		offset=Vector2(0,stem.height*.88 if fruit else stem.height*.63)
	elif id>=28:
		offset=Vector2(-1,-stem.height*.56)
		light=light.lerp(Color("ffad54"),.36)
	else:
		offset=Vector2(0,stem.height*.78)
	offset.x+=roundf(stem.lean*8)*.5
	var pos:=root+offset
	var pulse:=.5+.5*sin(t*1.66+code%59)
	var strength:=.63 if not fruit and not pearl else .92
	halo(c,pos,Vector2(24,21),light,(.205+.09*pulse)*strength)
	halo(c,pos,Vector2(9,7),light,(.26+.13*pulse)*strength)
	if flower:
		var btex:=texture()
		if btex!=null:
			var sz:=10.5+1.4*pulse
			c.draw_set_transform(pos,stem.lean*0.35,Vector2.ONE)
			c.draw_texture_rect(btex,Rect2(-sz*0.5,-sz*0.5,sz,sz),false,Color(light.lerp(Color.WHITE,.45),.88*strength))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if cap or flower:
		var edge:=-3.0 if flower else 1.0
		halo(c,root+Vector2(edge,1),Vector2(14,5),light,.29*strength)
	if code%3!=0 and not pearl:return
	# Two grains of slow, drifting pollen; the brighter migrates first.
	for i in 2:
		var phase:=fposmod(t*.23+code*.17+i*.53,1.0)
		var dust:=(pos+Vector2(6.5*sin(phase*3.9+i*3.4+code%47),-3-9.5*phase)).snapped(Vector2.ONE*.5)
		var a:=sin(phase*PI)*.72
		halo(c,dust,Vector2(4,4),light,.32*a)
		c.draw_rect(Rect2(dust,Vector2(1,.75)),Color(light.lerp(Color("ffffdf"),.65),a))


static func _bake(_zone:int,_key:int)->Texture2D:
	return texture()


static func motif(c:CanvasItem,b,at:Vector2,theme:int,district:int,t:float)->void:
	if b.kind!="rock" or b.cell.y<=1 or b.socket or b.cracked:return
	if not (b.above or b.left or b.right or b.below):return
	var n:int=b.variation
	var zone:int=b.habitat
	if district>0 and theme:
		var cover:=preload("res://game/world/cavern_sculpt.gd").local_weight(b.cell.y,district)
		if (n/17)%100<12+cover*72:zone=theme
	# A single piece of stone is distinct at the end of a terrace.
	# Keep fossil whorls rare, and never repeat the stamp on both
	# halves of a two-cell seam.
	var pick:=absi(hash(Vector3i(b.cell.x,b.cell.y,district+7499)))
	var limit:int=93 if zone in [2,3] else (73 if zone in [5,6,7,9,14] else 78)
	if pick%100<limit:return
	for other:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
		var q:Vector2i=b.cell+other
		if absi(hash(Vector3i(q.x,q.y,district+7499)))%100>=pick%100:return
	var under:bool=b.below and not b.above
	if under and zone in [1,4,12] and b.lower_growth>=0:return
	var btex:=texture()
	if btex==null:return
	var side_x:=1.0 if (n>>13)%2 else -1.0
	var side_y:=-1.0 if under else 1.0
	var rot:=0.0
	if not b.above and not b.below:
		rot=PI*0.5 if b.left else -PI*0.5
		side_y=1.0
	var zone_tint:Color=LEAF[zone].lerp(GLOW[zone],.52).lerp(Color.WHITE,.22)
	var alpha:=0.82 if b.above else 0.70
	if zone in [2,3]:alpha*=0.64
	var span:=18.0+float((n>>9)%4)*1.4
	var center:=at+Vector2(10.0,10.0)
	c.draw_set_transform(center,rot,Vector2(side_x,side_y))
	c.draw_texture_rect(btex,Rect2(-span*0.5,-span*0.5,span,span),false,Color(zone_tint,alpha))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if zone in [5,6,7,9,10,11,14,15,16]:
		var phase:=.5+.5*cos(t*1.6+n%37)
		halo(c,at+Vector2(10,8),Vector2(19,15),GLOW[zone],.065+.056*phase)
