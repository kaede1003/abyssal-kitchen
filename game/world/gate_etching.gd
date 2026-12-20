extends RefCounted
## A vault is 17 × 8 tiles. Paint at two texels per world pixel, the same
## density as the cut rock around it. All primitives are used at bake time.
const PALETTES:=[
	"091424 122235 183745 215052 31635f 4b8170 82a976 e3be6c",
	"15182c 23203a 38304b 4a465e 674e61 88675b 4e888e e59d64",
	"24172b 36203e 522f49 7b4352 915653 a76456 c58d67 f8c379",
	"091929 122d39 164546 245952 386753 568055 90a560 e79461",
	"0d192e 142a44 203c57 275270 386581 52809a 74b4bf 9bd9cc",
	"101a32 172a44 1f4059 215b66 29747b 52918d 99a892 f5bc80",
	"141832 282342 3a3354 574168 725479 866788 b37fa0 f2c781",
	"101a37 1b3052 2e4368 3d6089 4e7398 649bb3 88bbc4 cfe6da",
	"08162b 0e2641 183954 1a4b65 195975 277992 508c99 e7bd76",
	"16132d 281f44 443060 543f76 755388 736fa2 c285a1 f1ceb0",
	"140e29 281837 422247 632c55 81385a a24962 c5726f ffbd86",
	"0b1924 192a34 253e40 344f48 466151 65795b 9c9a6c e5ce85",
	"10152d 1b2241 25355f 2b4766 3c6384 4f869f 6ca9b2 96dcf8",
	"0b1628 142437 203444 2a4550 3e5a60 847363 b08058 e9aa5a",
	"1b1129 30172d 492037 67273c 843742 aa4940 e57d42 ffd085",
	"11142e 1a2043 283057 3a4671 525e85 676d99 a0888a eac47c"]
var ink:Color
var dark:Color
var wall:Color
var fog:Color
var air:Color
var lit:Color
var metal:Color
var lamp:Color
var paper:Image
var rand:=RandomNumberGenerator.new()
var lights:=PackedVector2Array()


func begin(n:int)->void:
	var tones:String=PALETTES[n-1]
	var hex:=tones.split(" ")
	ink=Color(hex[0])
	dark=Color(hex[1])
	wall=Color(hex[2])
	fog=Color(hex[3])
	air=Color(hex[4])
	lit=Color(hex[5])
	metal=Color(hex[6])
	lamp=Color(hex[7])
	rand.seed=8191*n+19
	paper=Image.create(680,320,false,Image.FORMAT_RGB8)
	for y in 160:
		var t:=smoothstep(0,92,y)
		var col:=dark.lerp(air,t).lerp(dark,smoothstep(80,162,y))
		box(0,y,340,1,col)
	for j in 110:
		var y:=rand.randf_range(19,107)
		box(rand.randf_range(0,325),y,rand.randf_range(3,28),.5,dark.lerp(air,smoothstep(5,97,y)))


func box(x:float,y:float,w:float,h:float,col:Color)->void:
	var left:=maxi(0,roundi(2*x))
	var top:=maxi(0,roundi(2*y))
	var width:=mini(680,roundi((x+w)*2))-left
	var height:=mini(320,roundi((y+h)*2))-top
	if width>0 and height>0:paper.fill_rect(Rect2i(left,top,width,height),col)


func stroke(a:Vector2,b:Vector2,col:Color,width:=.5)->void:
	var delta:=b-a
	var length:=maxi(1,ceili(maxf(absf(delta.x),absf(delta.y))*2))
	if absf(delta.y)<.25 or absf(delta.x)<.25:
		box(minf(a.x,b.x)-width*.5,minf(a.y,b.y)-width*.5,absf(delta.x)+width,absf(delta.y)+width,col)
		return
	for j in length+1:
		var p:=a+delta*(j/float(length))
		box(p.x-width*.5,p.y-width*.5,width,width,col)


func shape(vertices:PackedVector2Array,col:Color)->void:
	# Half-open scanline rule at shared vertices.
	var lo:=320
	var hi:=0
	for pt in vertices:
		lo=mini(lo,roundi(pt.y*2))
		hi=maxi(hi,roundi(pt.y*2))
	var cuts:=PackedFloat32Array()
	for y in range(maxi(0,lo),mini(320,hi)):
		var row:=y*.5+.25
		var a:=vertices[-1]
		cuts.clear()
		for b in vertices:
			if (a.y>row)!=(b.y>row):cuts.append(a.x+(b.x-a.x)*(row-a.y)/(b.y-a.y))
			a=b
		cuts.sort()
		for j in range(1,cuts.size(),2):
			box(cuts[j-1],row-.25,cuts[j]-cuts[j-1],.5,col)


func oval(x:float,y:float,w:float,h:float,col:Color)->void:
	for j in range(maxi(0,roundi(2*(y-h))),mini(320,roundi(2*(y+h)))):
		var v:=(j*.5-y+.25)/h
		var r:=sqrt(maxf(0,1-v*v))*w
		box(x-r,j*.5,r*2,.5,col)


func rim(p:Vector2,rx:float,ry:float,col:Color,phi:=0.,width:=.5)->void:
	var steps:=maxi(24,ceili(maxf(rx,ry)*1.7))
	var prev:=p+Vector2(rx,0).rotated(phi)
	for i in range(1,steps+1):
		var tip:=p+(Vector2.from_angle(TAU*i/steps)*Vector2(rx,ry)).rotated(phi)
		stroke(prev,tip,col,width)
		prev=tip


func beacon(x:float,y:float,strong:=true)->void:
	oval(x,y,2.5,3,dark)
	box(x-1.5,y-2.5,3,4.5,lit)
	box(x-1,y-2,2,3,metal.lerp(lamp,.62))
	box(x-.5,y-1,1,2,lamp)
	box(x-2,y-2.5,4,.5,ink)
	box(x-2,y+1.5,4,.5,ink)
	if strong:lights.append(Vector2(x,y))


func hills(y:float,amp:float,col:Color,rough:=.27)->void:
	var q:=rand.randf_range(2,19)
	var micro:=0.
	for x in range(0,340):
		micro=clampf(micro*.89+rand.randf_range(-rough,rough),-1,1)
		var h:=y+amp*(.54*sin(.047*x+q)+.26*cos(.12*x+q)+.26*micro)
		box(x,h,1,161-h,col)


func boulder(x:float,y:float,r:float,h:float,tone:Color)->void:
	var a:=Vector2(x-r,y)
	var b:=Vector2(x-r*.67,y-h*.83)
	var tip:=Vector2(x+r*.41,y-h)
	var d:=Vector2(x+r*.94,y-h*.63)
	var e:=Vector2(x+r,y)
	var center:=Vector2(x+r*.18,y-h*.48)
	shape([a,b,tip,d,e],tone)
	shape([a,b,tip,center],tone.lerp(air,.26))
	shape([tip,d,e,center],tone.lerp(ink,.42))
	stroke(b,tip,tone.lerp(lit,.38))


func post(x:float,y:float,w:float,h:float,col:Color)->void:
	box(x-w*.5,y,w,h,dark)
	box(x-w*.5+.5,y,w*.7,h,col)
	box(x-w*.5+.5,y,.5,h,col.lerp(lit,.52))
	box(x+w*.15,y,w*.22,h,ink)
	for t:float in [y+1.5,y+h-3.]:
		box(x-w*.64,t,w*1.28,2,ink)
		box(x-w*.64,t,w*1.28,.5,col.lerp(metal,.25))
		box(x-w*.21,t+.5,.7,.7,lit)


func cable(a:Vector2,b:Vector2,dip:float,kind:=0)->void:
	var n:=maxi(5,ceili(a.distance_to(b)/5))
	var prev:=a
	for j in range(1,n+1):
		var v:=j/float(n)
		var at:=a.lerp(b,v)+Vector2.DOWN*(sin(v*PI)*dip)
		stroke(prev+Vector2.DOWN,at+Vector2.DOWN,ink,1.)
		stroke(prev,at,wall.lerp(metal,.29),.7)
		if j%4==2 and j<n:
			match kind:
				1:
					stroke(at,at+Vector2.DOWN*6,dark)
					beacon(at.x,at.y+7)
				2:
					shape([at,at+Vector2(2,7),at+Vector2(4,0)],wall.lerp(metal,.46))
					stroke(at,at+Vector2(2,7),dark)
				3:
					var tip:=at+Vector2(1,rand.randf_range(3,16))
					stroke(at,tip,wall)
					oval(tip.x,tip.y,1.6,1.9,air)
		prev=at


func bridge(a:Vector2,b:Vector2,depth:float)->void:
	var n:=maxi(3,roundi(a.distance_to(b)/7.))
	for side:float in [0.,depth]:
		stroke(a+Vector2.DOWN*side,b+Vector2.DOWN*side,ink,3.)
		stroke(a+Vector2.DOWN*(side-1.3),b+Vector2.DOWN*(side-1.3),air,.7)
	for i in n:
		var p:=a.lerp(b,i/float(n))+Vector2.DOWN*(depth*(i%2))
		var tip:=a.lerp(b,(i+1.)/n)+Vector2.DOWN*(depth*(1-i%2))
		stroke(p,tip,dark,2.)
		stroke(p,tip,wall)
		box(p.x-.6,p.y-.6,1.2,1.2,lit)


func crystal(x:float,y:float,r:float,h:float,angle:float,tone:Color)->void:
	var main:=Vector2(sin(angle),-cos(angle))
	var ortho:=main.orthogonal()
	var root:=Vector2(x,y)
	var tip:=root+main*h
	var a:=root+main*h*.71-ortho*r
	var b:=a+ortho*r*2
	var mid:=root+main*h*.62+ortho*r*.22
	shape([root-ortho*r,a,tip,b,root+ortho*r],tone)
	shape([tip,b,mid,a],tone.lerp(metal,.39))
	shape([root-ortho*r,a,mid,root],tone.lerp(air,.67))
	shape([root,mid,b,root+ortho*r],tone.lerp(ink,.36))
	stroke(a,tip,tone.lerp(lamp,.44))
	stroke(mid,root,tone.lerp(metal,.24))


func sprig(p:Vector2,length:float,dir:float,tone:Color)->void:
	var prev:=p
	for i in 7:
		var tip:=prev+Vector2(sin(dir+i*.31),-cos(dir+i*.31))*length/7.
		var flank:=(tip-prev).normalized().orthogonal()
		stroke(prev,tip,tone,1.3)
		for side:float in [-1.,1.]:
			var leaf:=tip+(flank*side*1.6-flank.orthogonal())*length*(9-i)/37.
			stroke(tip,leaf,tone,2.3-i*.2)
			stroke(tip+Vector2.UP,leaf+Vector2.UP,tone.lerp(air,.31))
		prev=tip
