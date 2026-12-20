extends RefCounted
## Additive illumination behind the actors. The opaque cores are drawn
## separately above the enemies so the pilot remains readable in a salvo.
const Stage = preload("res://game/world/warden_stage.gd")
const GLOW := {"blade":Color("ff541f"),"pulse":Color("197aff"),"scatter":Color("ff4924"),
	"lance":Color("12e891"),"arc":Color("9d38fd")}
static var _strip:GradientTexture2D

static func ribbon(c:CanvasItem,a:Vector2,b:Vector2,w:float,tint:Color,taper:=false)->void:
	if a.distance_squared_to(b)<1.0:return
	if _strip==null:
		var gradient:=Gradient.new()
		gradient.offsets=PackedFloat32Array([0,.23,.40,.5,.60,.77,1])
		gradient.colors=PackedColorArray([Color(1,1,1,0),Color(1,1,1,.12),Color(1,1,1,.5),
			Color.WHITE,Color(1,1,1,.5),Color(1,1,1,.12),Color(1,1,1,0)])
		_strip=GradientTexture2D.new()
		_strip.width=4
		_strip.height=128
		_strip.gradient=gradient
		_strip.fill_to=Vector2.DOWN
	var side:=a.direction_to(b).orthogonal()*w
	var colors:=PackedColorArray([tint])
	if taper:
		var clear:=Color(tint,0)
		colors=PackedColorArray([clear,tint,tint,clear])
	c.draw_polygon(PackedVector2Array([a+side,b+side,b-side,a-side]),colors,
		PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),_strip)

## Probe only at discharge, once per crossed column. Stop at the first
## surface, so the glitter cannot reach a pool behind a solid shelf.
static func reflectors(d,fx:Dictionary)->Array:
	var result:=[]
	var rays:PackedVector2Array=fx.rays
	var samples:={}
	for i in range(0,rays.size(),2):
		var a:=rays[i]
		var b:=rays[i+1]
		var count:=clampi(ceili(a.distance_to(b)/12.0),1,30)
		for n in range(1,count+1):
			var at:=a.lerp(b,float(n)/count)
			var p:Vector2i=d.tile_at(at)
			if samples.has(p) or d.cave.solid(p.x,p.y):continue
			samples[p]=true
			for y in range(p.y,p.y+4):
				var depth:float=d.cave.fluid_level(p.x,y)
				var wet:=depth>.05
				if not wet and not d.cave.solid(p.x,y):continue
				var top:=20.0*(y+(1.0-depth if wet else 0.0))
				var fall:=top-at.y
				if fall<0.0 or fall>59:break
				var key:=Vector2i(p.x,y)
				if samples.has(key) and key!=p:break
				samples[key]=true
				result.append([Vector2(p.x*20+10,top),wet,fall])
				break
	return result

static func draw(c:CanvasItem,cam:Vector2,events:Array)->void:
	var strength:=1.0 if Game.settings.motion else .33
	for e in events:
		var u:float=e.age/e.ttl
		var fade:float=(1-u)*(1-u)*strength
		if e.kind in ["gem","impact"]:
			var contact:bool=e.kind=="impact" and GLOW.has(e.style)
			var radius:=21 if contact else 40
			Stage.halo(c,e.a-cam,radius,e.color,fade*(.24 if contact else .34))
			continue
		if e.kind!="salvo":continue
		var tone:Color=GLOW[e.id]
		if e.id=="blade":
			var slash:Vector2=e.fan[roundi((1-(1-u)*(1-u))*(e.fan.size()-1))]
			Stage.halo(c,(e.a as Vector2).lerp(slash,.85)-cam,26,tone,fade*.48)
		else:
			var rays:PackedVector2Array=e.rays
			var wide:bool=e.id=="lance"
			var pellet:bool=e.id=="scatter"
			var middle:=rays.size()/4*2 if pellet else 0
			var muzzle:Vector2=e.a+e.direction*minf(14,rays[middle].distance_to(rays[middle+1])*.56)-cam
			Stage.halo(c,muzzle,24 if wide or pellet else 17,e.color,.29*fade)
			for j in range(0,rays.size(),2):
				var a:=rays[j]-cam
				var b:=rays[j+1]-cam
				if j==0 or pellet:
					a+=a.direction_to(b)*minf(12,a.distance_to(b)*.53)
				ribbon(c,a,b,7 if pellet else 15 if wide else 10,Color(tone,fade*(.24 if pellet else .55)))
				Stage.halo(c,b,11 if pellet else 22,tone,fade*.35)
		for s in e.banks:
			var at:Vector2=s[0]-cam
			var glint:float=.64*fade*(1.0-s[2]/60)
			if s[1]:
				for j in 5:
					var dx:=sin(28*u+j*1.71+at.x)*4
					var extent:=Vector2(8-j,0)
					var p:=(at+Vector2(dx,j*1.5)).round()
					c.draw_line(p-extent,p+extent,Color(e.color,glint*(.9-.15*j)),1)
			else:
				# A bank is one horizontal tile. Paint a stepped reflection
				# directly on its lip, with no long polygon over the shaft.
				c.draw_rect(Rect2(at-Vector2(10,2),Vector2(20,4)),Color(tone,glint*.23))
				c.draw_rect(Rect2(at-Vector2(10,0),Vector2(20,1)),Color(e.color,glint*.48))
