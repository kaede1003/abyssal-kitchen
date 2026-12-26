extends RefCounted
## Full silhouettes at their swept radii. A common dark rim separates
## overlapping shots without a lane, placement ring or future path.
const Stage=preload("res://game/world/warden_stage.gd")
const COLOR:={"cap":Color("bbec65"),"drip":Color("7ce9ff"),"shell":Color("50f9d1"),"rock":Color("ffc26f"),
	"shard":Color("abebff"),"bone":Color("bafc85"),"cinder":Color("ff702d"),"spray":Color("75dfff")}
const INK:=Color("191932")
const PEARL:=Color("fff8dc")
const GOLD:=Color("ffcf57")
const TEAL:=Color("62ffe4")


const TEX_SPORE := "res://game/art/v38/vfx/proj_spore.png"
const TEX_WING := "res://game/art/v38/vfx/proj_wing.png"
const TEX_CLOCK := "res://game/art/v38/vfx/proj_clock.png"
const TEX_SHELL := "res://game/art/v38/vfx/proj_shell.png"
const TEX_STONE := "res://game/art/v38/vfx/proj_stone.png"
const TEX_BONE := "res://game/art/v38/vfx/proj_bone.png"
const TEX_PRISM := "res://game/art/v38/vfx/proj_prism.png"


static func _draw_proj(c:CanvasItem,path:String,p:Vector2,size:Vector2,rot:float,hue:Color,glint_r:=0.0)->void:
	Stage.draw_sprite(c,path,p,size,rot,hue.lerp(PEARL,.28))
	if glint_r>0.0:
		Stage.glint(c,p,glint_r,PEARL)


static func _spore(c:CanvasItem,p:Vector2,t:float,hue:Color,scale:float)->void:
	var pulse:=1.0+0.07*sin(t*8.0)
	var d:=18.5*scale*pulse
	_draw_proj(c,TEX_SPORE,p,Vector2(d,d),t*3.7,hue,2.4*scale)


static func _wing(c:CanvasItem,p:Vector2,dir:Vector2,t:float,hue:Color)->void:
	var flap:=18.0+3.6*sin(t*19.0)
	_draw_proj(c,TEX_WING,p,Vector2(21.5,flap),dir.angle(),hue,0.0)
	Stage.glint(c,p+dir*3.2,2.6,PEARL)


static func _clock(c:CanvasItem,p:Vector2,t:float,hue:Color)->void:
	_draw_proj(c,TEX_CLOCK,p,Vector2(20.5,20.5),t*3.0,hue.lerp(GOLD,.32),2.2)


static func _shell(c:CanvasItem,p:Vector2,t:float,r:float,hue:Color)->void:
	var d:=r*2.6
	_draw_proj(c,TEX_SHELL,p,Vector2(d,d),t*5.0,hue,2.1)


static func _stone(c:CanvasItem,p:Vector2,t:float,r:float,hue:Color)->void:
	var d:=r*2.45
	_draw_proj(c,TEX_STONE,p,Vector2(d,d),t*4.0,hue.lerp(PEARL,.18),0.0)


static func head(c:CanvasItem,no:int,l:Dictionary,p:Vector2,dir:Vector2,t:float,hue:Color,motion:bool)->void:
	var r:=clampf(l.r*.8,5.,9.)
	Stage.halo(c,p,r*2.93+4.,hue,.63 if motion else .4)
	var clock:=t if motion else 0.
	if l.shape=="storm":
		match no:
			7:_spore(c,p,clock,hue,1.)
			10:_wing(c,p,dir,clock,hue)
			16:_clock(c,p,clock,hue)
		return
	match l.shape:
		"cap":_spore(c,p,clock,hue,1.19)
		"rock","cinder":_stone(c,p,clock,r,hue)
		"shell":
			if no==15:_stone(c,p,clock,r,hue)
			else:_shell(c,p,clock,r,hue)
		"bone":
			_draw_proj(c,TEX_BONE,p,Vector2(r*2.85,r*1.85),dir.angle()+clock*6.,hue.lerp(PEARL,.38),0.0)
		_:
			# Prismatic liquid with folded flukes.
			_draw_proj(c,TEX_PRISM,p,Vector2(r*3.05,r*2.15),dir.angle(),hue,0.0)
			Stage.dot(c,p+dir*3.,1.15,PEARL)
