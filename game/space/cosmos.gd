extends RefCounted
## Cached nebula and a parallax star field. Coordinates are 1440 × 810.
static var sky: Texture2D

static func nebula() -> Texture2D:
	if sky!=null:
		return sky
	var tex := Image.create(480,270,false,Image.FORMAT_RGB8)
	var noise:=FastNoiseLite.new()
	noise.seed=808
	noise.fractal_octaves=4
	noise.frequency=0.015
	for x in range(480):
		for y in range(270):
			var n:=noise.get_noise_2d(x,float(y)*1.7)
			var s:float=(x*.43+y-224.0)/84.0
			var u:=clampf(1.0-absf(s)+n*.64,0.0,1.0)
			var a:=Color("070e20").lerp(Color("242044"),clampf(.1+n*.32+u,.0,1.0))
			var b:=Color("1f5671").lerp(Color("754174"),clampf((x-150)/180.0,0,1))
			tex.set_pixel(x,y,a.lerp(b,u*u*(n*.39+.44)))
	sky=ImageTexture.create_from_image(tex)
	return sky

static func stars(c: CanvasItem, t: float, travel: float=0.0) -> void:
	c.draw_texture_rect(nebula(),Rect2(0,0,1440,810),false)
	for j in range(1650):
		var px:=fposmod(122.1683*j+sin(j*73.12)*120.-travel*0.1,1440.)
		var py:=fposmod(92.171*j+cos(j*44.79)*156.,810.)
		var a:=.12+.22*pow(sin(j*1.79),2.)
		var tint:=Color(.66,.8,1.,a) if j%3 else Color(1.,.78,.43,a)
		c.draw_rect(Rect2(floorf(px),floorf(py),1.4,1.4),tint)
	for i in range(420):
		var size:=1+(i%3)
		var x:=floorf(fposmod(i*73.449-sin(i*18.81)*90-t*size*3-travel*size,1440))
		var y:=floorf(fposmod(i*153.112-sin(i*61.12)*124,810))
		var bright:=0.5+0.32*sin(i*1.8+t*.7)
		var tint:=Color(["e5fdff","d5dafa","f9ce97","91cad9"][i%4],bright)
		c.draw_rect(Rect2(x,y,size,size),tint)
		if i%24==7:
			c.draw_rect(Rect2(x-4,y,11,2),tint)
			c.draw_rect(Rect2(x,y-4,2,11),tint)
			c.draw_rect(Rect2(x-1,y-1,4,4),Color("fff4d5"))
