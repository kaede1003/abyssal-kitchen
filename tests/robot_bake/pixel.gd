extends RefCounted
## Integer scan conversion, nearest-neighbor sprites, no imported image data.
const INK = {
	"k":"22192d","k1":"31213a","k2":"47304b","s":"4b2434",
	"h0":"372036","h1":"522238","h2":"713037","h3":"8f4137","h4":"b65736","h5":"d67843","h6":"efa95d","h7":"ffd88c",
	"s0":"733445","s1":"a84d47","s2":"d16e52","s3":"ed945e","s4":"ffb676","s5":"ffd39a","s6":"ffe7b7","s7":"fff0cf","blush":"f38468",
	"c0":"55405b","c1":"8f7280","c2":"b29791","c3":"d7b79b","c4":"efd4ac","c5":"fff0c3","c6":"fff8db","w":"ffffed",
	"t0":"102638","t1":"1e4253","t2":"135d6a","t3":"1b8793","t4":"23aaa9","t5":"40cdd0","t6":"96f6eb","t7":"d8fff3",
	"o0":"682436","o1":"9b2e32","o2":"c84026","o3":"e65822","o4":"ff762b","o5":"ff9430","o6":"ffc052","o7":"ffdb85",
	"g0":"633337","g1":"935036","g2":"bd6a34","g3":"dd9336","g4":"ffbc45","g5":"ffdb6a","g6":"fff6b6",
	"l0":"322033","l1":"4c2933","l2":"663637","l3":"88473a","l4":"a95d40","l5":"c88351","l6":"e3a764","l7":"fcc688",
	"d0":"181c31","d1":"292b46","d2":"393e58","d3":"555973","d4":"788197","d5":"95a9b9","d6":"c0d8da","d7":"eaf6ec",
	"u0":"18263d","u1":"243754","u2":"334967","u3":"486180","u4":"6385a0","u5":"8aafc1",
	"r0":"652137","r1":"992639","r2":"c83c37","r3":"e4503e","r4":"ff7552","r5":"ff9981","r6":"ffc1a4",
	"v0":"291d46","v1":"373269","v2":"5b468f","v3":"765bb4","v4":"a489d8","v5":"d1b8f8","v6":"f4e0ff",
	"m0":"213341","m1":"1a5448","m2":"367448","m3":"53a452","m4":"80ca5d","m5":"b0ec6b","m6":"e4ff9a"
}
static var _palette := {}
var pic: Image
var mat := Transform2D.IDENTITY
var stack := []

func _init(width:int=128, height:int=112) -> void:
	pic = Image.create(width, height, false, Image.FORMAT_RGBA8)
	if _palette.is_empty():
		for key in INK:
			_palette[key] = Color(INK[key])

func palette(cols:Dictionary) -> void:
	for key in cols: _palette[key] = Color(cols[key])

func begin(x:float,y:float,a:float=0,mirror:bool=false) -> void:
	stack.append(mat)
	var next := Transform2D(a,Vector2(round(x),round(y)))
	if mirror: next.x = -next.x
	mat *= next

func end() -> void:
	mat = stack.pop_back()

func pt(x:float,y:float) -> Vector2i:
	return Vector2i((mat * Vector2(x,y)).round())

func _put(x:int,y:int,c:Color) -> void:
	if x>=0 and y>=0 and x<pic.get_width() and y<pic.get_height():
		pic.set_pixel(x,y,c)

func dot(col:String,x:float,y:float) -> void:
	var v := pt(x,y)
	_put(v.x,v.y,_palette[col])

func _line(col:Color,a:Vector2i,b:Vector2i,brush:int=1) -> void:
	var delta := b-a
	var n := maxi(absi(delta.x),absi(delta.y))
	for i in n+1:
		var j := a if n==0 else a+Vector2i((Vector2(delta)*float(i)/n).round())
		if brush<=1:
			_put(j.x,j.y,col)
		else:
			var off := floori(brush*0.5)
			for yy in brush:
				for xx in brush:
					if brush>2 and (Vector2(xx,yy)-Vector2.ONE*(brush-1)*0.5).length() > brush*0.52: continue
					_put(j.x+xx-off,j.y+yy-off,col)

func l(col:String,pts:Array,brush:int=1) -> void:
	var c:Color = _palette[col]
	var last := pt(pts[0],pts[1])
	for i in range(2,pts.size(),2):
		var b := pt(pts[i],pts[i+1])
		_line(c,last,b,brush)
		last=b

func p(col:String,pts:Array,edge:String="") -> void:
	var c:Color = _palette[col]
	var height := pic.get_height()
	var low := height
	var high := 0
	var verts := PackedVector2Array()
	for i in range(0,pts.size(),2):
		var v := pt(pts[i],pts[i+1])
		low=mini(low,v.y)
		high=maxi(high,v.y)
		verts.append(v)
	for y in range(maxi(0,low),mini(height,high+1)):
		var xs := []
		var a := verts[verts.size()-1]
		for b in verts:
			if (a.y<=y and b.y>y) or (b.y<=y and a.y>y):
				xs.append(a.x + (b.x-a.x) * (y-a.y) / (b.y-a.y))
			a = b
		xs.sort()
		for i in range(1,xs.size(),2):
			for x in range(maxi(0,roundi(xs[i-1])),mini(pic.get_width(),roundi(xs[i])+1)):
				pic.set_pixel(x,y,c)
	var border:Color = c if edge=="" else _palette[edge]
	for i in verts.size():
		_line(border,Vector2i(verts[i-1]),Vector2i(verts[i]))

func b(col:String,x:float,y:float,width:int,height:int) -> void:
	if is_zero_approx(mat.y.x) and is_zero_approx(mat.x.y):
		var a := pt(x,y)
		var z := pt(x+width-1,y+height-1)
		pic.fill_rect(Rect2i(a.min(z),Vector2i(width,height)),_palette[col])
	else:
		p(col,[x,y,x+width-1,y,x+width-1,y+height-1,x,y+height-1])

func o(col:String,x:float,y:float,rx:float,ry:float,edge:String="") -> void:
	var v := pt(x,y)
	var radius := ceili(maxf(rx,ry))
	var axis := mat.basis_xform(Vector2.RIGHT)
	var up := mat.basis_xform(Vector2.DOWN)
	var c:Color = _palette[col]
	var border:Color = c if edge=="" else _palette[edge]
	for j in range(-radius,radius+1):
		for i in range(-radius,radius+1):
			var q := Vector2(i,j)
			var dx := axis.dot(q)
			var dy := up.dot(q)
			if dx*dx/((rx+0.32)*(rx+0.32))+dy*dy/((ry+0.32)*(ry+0.32))>1: continue
			var rim := dx*dx/pow(maxf(0.1,rx-0.65),2)+dy*dy/pow(maxf(0.1,ry-0.65),2)>1
			_put(v.x+i,v.y+j,border if rim else c)

func spark(x:int,y:int,col:String="c6",radius:int=2) -> void:
	l(col,[x-radius,y,x+radius,y])
	l(col,[x,y-radius,x,y+radius])
	dot("w",x,y)

func stamp(other:Image,x:int,y:int) -> void:
	var at := pt(x,y)
	pic.blend_rect(other,Rect2i(Vector2i.ZERO,other.get_size()),at)

func save(path:String) -> void:
	assert(pic.save_png(path)==OK)
