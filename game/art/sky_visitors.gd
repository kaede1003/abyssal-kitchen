extends RefCounted
## A low pass between the cloud decks and the rain. Every bone follows the
## continuous surface clock. Scrubbing a recording never consumes game RNG.
const HEIGHT := [75.,86.,89.,76.,103.,78.,95.,76.]
const SPEED := [19.,11.,12.,9.,18.,7.,8.,23.]
# Edge, shadow, scales, rim, bioluminescence. The colors on the belly pick
# up the ground light while the dorsal edge fades towards the night sky.
const COATS := [
	["261d43","6a3961","da6564","ffcf8b","fff7b0"],
	["492036","853935","bc522c","ffad53","fff2ab"],
	["241c43","6e365e","ef8379","fbde82","fff4a3"],
	["16285b","345895","568dce","c9f8ff","87ffeb"],
	["071e47","1d5785","48c9b6","b9ffff","fff8aa"],
	["27164c","582f8a","a068ec","e6bcff","80efff"],
	["371c45","6d2957","a44885","fc95ec","e5ff84"],
	["3c152d","862036","f55128","ffb643","fff68a"]
]


static func draw(c:CanvasItem,t:float,id:int,pan:float,seed_id:int,sky:Dictionary)->void:
	if id<0 or id>=COATS.size():return
	var clock:=float(sky.get("clock",t))
	var night:=float(sky.get("night",0.))
	var gust:=float(sky.get("force",0.))
	var wind:=float(sky.get("wind",0.))
	var offset:=float(posmod(seed_id*29+id*103,291))
	var beat:=clock+offset*.59
	# A crossing wraps only once the entire procession has left the frame.
	var x:=fposmod(153.+offset+SPEED[id]*clock-pan*.11,636.)-65.
	var y:float=HEIGHT[id]+6.*sin(.48*beat)+3.5*sin(.87*beat)+gust*5.
	var a:=Brush.new()
	a.canvas=c
	a.time=beat
	a.gust=gust
	a.wind=wind
	a.night=night
	var light:=Color.WHITE.lerp(Color("9699d0"),.54*night)
	var warm:=maxf(float(sky.get("sunset",0.)),float(sky.get("dawn",0.)))
	light=light.lerp(Color("ffd9bd"),.34*warm)
	for k in 5:
		var tone:=Color(COATS[id][k])
		a.coat.append(tone*light if k<4 else tone)
	a.anchor=Vector2(x,y)
	a.kind=id
	match id:
		0,7:a.swifts(id==7)
		1:a.sand_drake()
		2:a.moths()
		3:a.whales()
		4:a.rays()
		5:a.lodestones()
		6:a.bells()


class Brush:
	var canvas:CanvasItem
	var coat:Array[Color]=[]
	var anchor:Vector2
	var kind:int
	var pos:Vector2
	var scale:float
	var time:float
	var gust:float
	var wind:float
	var night:float
	var alpha:=1.

	func at(dx:float,dy:float,s:float,opacity:float)->bool:
		pos=anchor+Vector2(dx,dy)
		# Arc over the shield. Crossing at its crest would hide the visitors
		# against the gold rim, and make them look tethered to the hull.
		if kind!=0:
			var lift:=1.-smoothstep(69.,191.,absf(pos.x-240.))
			pos.y=lerpf(pos.y,46.+.46*(pos.y-HEIGHT[kind]),lift)
		pos=pos.snapped(Vector2.ONE/3.)
		scale=s
		alpha=opacity*(1.-gust*.14)
		return pos.x>-40. and pos.x<537.

	func block(x:float,y:float,w:float,h:float,k:int,opacity:=1.)->void:
		var p:=Vector2(roundf(x),roundf(y))
		canvas.draw_rect(Rect2(pos+p*scale,Vector2(w,h)*scale),Color(coat[k],opacity*alpha))

	func glow(x:float,y:float,k:int,r:float)->void:
		for i in range(1,4):
			var half:=i*r/3.
			block(x-half,y-half,half*2.+1.,half*2.+1.,k,(.05+.055*night)*(4-i))
		block(x,y,1,1,4)

	# Split streamers follow each stroke with progressively later phases.
	func swifts(fire:bool)->void:
		var clock:=time*(2.7 if fire else 4.2)
		for bird in range(2 if fire else 3):
			var size:=1.14 if fire else .85
			var p:=clock-bird*1.4
			var dy:=sin(p)*1.7+sin(p*.19)*3.
			if not at(-(37. if fire else 27.)*bird,dy+[0.,-9.,6.][bird],size*(1.-.18*bird),.94-.09*bird):continue
			var plume:=3 if fire else 2
			for ribbon in plume:
				var count:=31-ribbon*4 if fire else 15
				for j in count:
					var v:=float(j)/count
					var y:float=sin(p-j*.25)*v*(4. if fire else 2.)+v*(ribbon*4.-2.)
					block(-3-j,y,2,2 if v<.64 else 1,2 if fire else 0,1.-.29*v)
					if ribbon==0 and j%2==0:block(-3-j,y,1,1,3)
					if fire and v>.65 and j%5==0:block(-5-j,y+4.*sin(p*.6+j),1,1,4,.6)
			for far in [true,false]:
				if not far:
					block(-5,-2,13,5,0)
					block(2,-4,5,3,0)
					block(6,-2,5,1,3)
					block(-3,-2,10,3,1)
					block(3,-3,4,1,2)
					block(4,-2,1,1,4)
					block(-2,1,7,1,3)
				for i in 14:
					var u:=float(i)/13.
					var lift:float=sin(p-.65*u)*(.64 if far else 1.)
					var x:=(-1 if not far else 1)*roundi(i*.45)-i*u*.49
					var y:=i*(-.24-lift*.89)
					var length:=1+roundi((1.-u)*(5. if far else 8.))
					block(x-length,y,length+2,2,0)
					block(x-length+1,y,length,1,1 if far else 2)
					if not far:block(x,y,1,1,3)
			if fire:
				for j in 3:
					block(1-2*j,-4-j,4,1,3)
					block(-3*j,-6-j,1,1,4)
				glow(4,-2,3,3.)

	func sand_drake()->void:
		if not at(0,0,1.02,.96):return
		for j in range(23,-1,-1):
			var u:=float(j)/23.
			var y:=sin(time*2.05-j*.40)*(.8+u*5.)+u*3.
			var h:=roundi(4.-3.*u)
			block(-j*2,y-h,3,2*h+1,0)
			block(-j*2+1,y-h,2,2*h,1)
			block(-j*2,y-h,2,h,2)
			if j%3==0:
				block(-j*2-2,y-h-3,2,5,1)
				block(-j*2-3,y-h-3,2,1,3)
			block(-j*2,y-h,2,1,3)
			if j%2==0:block(-j*2,y+h-1,1,1,4,.76)
		for j in 7:
			block(-3-j,-3-j*.7,4,1,3)
			block(1-j,2+j,3,1,1)
		block(0,-4,8,8,0)
		block(3,-1,9,4,0)
		block(0,-4,7,5,2)
		block(7,-1,5,2,3)
		block(1,-4,7,1,3)
		block(4,2,8,1,2)
		block(8,0,5,1,0)
		block(10,-1,1,1,4)
		for j in 6:
			block(-8-j,-2-j,5,1,1)
			block(-8-j,-2-j,1,1,3)
		glow(5,-2,4,2.)
		# Sand curls away into the lee of the animal.
		for j in 20:
			var u:=fposmod(j*.39+time*.8,1.)
			block(-30-u*32,4+u*(j%11)+sin(time+j)*4,2,1,3,.9-u*.8)

	func moths()->void:
		for moth in 3:
			var p:=time*1.2+moth*2.9
			if not at(-moth*28.+4.*cos(p),sin(p*.68)*16.,.90-.085*moth,.94-.08*moth):continue
			for side in [-1,1]:
				var spread:=.48+.52*(.5+.5*cos(time*6.25+moth+side*.45))
				for j in 13:
					var u:=j/12.
					var x:float=side*(1.+j*spread)
					var y:float=-u*11.+sin(p)*u*2.
					var span:=roundi(1.+sin(PI*u)*7)
					block(x,y,2,span+1,0)
					block(x,y+1,1,span-1,3 if j%4==0 else 2)
					if j<10:block(x,y+span+1,1,roundi((1.-u)*6),1)
					if j in [6,9]:block(x,y+2,2,2,4)
				block(side,-4,1,2,0)
				block(2*side,-5,1,1,0)
			block(-1,-3,3,8,0)
			glow(0,3,3,2.+2.*night)
			for i in 4:
				var u:=fposmod(i*.25+time*.49,1.)
				block(-13*u,4.+u*11.,1,1,4,.9-u*.87)

	# Long body, flexible tailstock, articulated flukes and a short flipper.
	func whales()->void:
		for calf in 2:
			var p:=time*1.35+calf
			if not at(-calf*50.,calf*18.+2.*sin(p),1.05-.45*calf,.92-.1*calf):continue
			for j in 40:
				var u:=j/39.
				var y:=u*u*5.*sin(p-u*2.8)
				var h:=1.+roundf(7.*sin(PI*pow(u,.62))*(1.-u))
				block(13-j,y-h,1,2*h+1,0)
				block(13-j,y-h+1,1,maxf(1,2*h-1),1)
				block(13-j,y-h,1,1,3)
				if h>=3:
					block(13-j,y,1,h,2)
					if j%5==0:block(13-j,y+2,1,1,4)
			for j in 10:
				var y:=5.*sin(p-2.8)+sin(p-j*.18)*j*.45
				block(-26-j,y-j*.56,2,3,1)
				block(-26-j,y+j*.34,2,2,2)
				block(-26-j,y-j*.56,1,1,3)
				block(-2-j,j*(.56+.3*sin(p)),3,2,1)
			for j in 8:
				block(7.-j,4.+roundf(j*.25),1,1,3,.78)
			block(3,-3,4,2,0)
			glow(5,-2,4,2.)
			for j in 5:
				block(-8-j,-3-j*.45,4-j*.57,1,1,1)
				block(-8-j,-3-j*.45,1,1,3)
			for i in 7:
				var u:=fposmod(time*.4+i*.164,1.)
				block(1.-u*19+i*.83,-7.-u*(7.+i),1,2,4,.78-u*.7)

	func rays()->void:
		for ray in 3:
			var p:=time*2.23-ray
			if not at(-ray*37.,ray*7.+sin(p*.48)*8.,.92-.13*ray,.93-.1*ray):continue
			for j in 24:block(-9-j,4.*sin(p*.7-j*.24)*j/24.,1,1,0)
			for side in [-1,1]:
				for j in 16:
					var u:=j/15.
					var span:=1.+roundi(14.*(1.-u))
					var y:float=side*j*(.68+.21*sin(p-u*3.))
					var x:=4.-u*u*13.
					block(x-span,y,span+1,2,0)
					block(x-span+1,y,span-1,1,1 if side<0 else 2)
					block(x,y,1,1,3)
					if j%4==1:block(x-3,y,1,1,4)
				block(3,side*2,5,1,2)
				block(6,side*3,2,1,3)
			block(-6,-1,10,2,1)
			block(-7,-1,9,1,3)
			glow(3,0,4,2.)

	func lodestones()->void:
		if not at(0,0,.92,.98):return
		for j in 3:
			var p:=time*(.8+.25*gust)+j*TAU/3.
			var x:=cos(p)*23.
			var y:=sin(p)*9.
			var charge:=pow(maxf(0.,cos(p*2.)),4.)
			for i in 24:
				var u:=float(i)/24.
				var arc:=sin(PI*u)*(2.7*sin(j+i*.36+time*4.)+sin(i*1.8))
				block(x*u,y*u+arc,2,1,3,.19+.81*charge)
			block(x-3,y-2,7,5,0)
			block(x-2,y-4,5,7,1)
			block(x-2,y-3,2,5,2)
			block(x-1,y-4,3,1,3)
			glow(x,y,2,2.+3.*charge)
		for j in range(-8,9):
			var h:=roundi(5.-absf(j)*.47)
			block(-h,j,2*h+1,1,0)
			block(1-h,j,h,1,2)
			block(1-h,j,1,1,3)
			if absi(j)<6:block(h-1,j,1,1,1)
		for j in range(3):
			block(-2+j,-j+1,2,1,3)
			block(2-j,-j+1,2,1,3)
			block(-2+j,2+j,2,1,3)
			block(2-j,2+j,2,1,3)
		glow(0,0,2,5.+sin(time*3.))

	func bells()->void:
		for bell in 3:
			var p:=time*2.2+bell
			if not at(-bell*32.,sin(p)*4.+cos(p*.35)*12.,.95-.15*bell,.94-.09*bell):continue
			for j in 5:
				for i in (13 if j%2 else 19):
					var curl:=float(i)/18.*sin(p-i*.41+j*.35)*4.
					var x:float=(j-2)*3.+curl-i*(.2-wind*.13)
					block(x,i,1,1,4 if i%6==0 else 2)
			var w:=roundi(9.+1.4*cos(p))
			for i in range(-w,w+1):
				var h:=1.+roundf((7.-cos(p))*sqrt(maxf(0.,1.-pow(float(i)/w,2))))
				block(i,-h,1,h+2,0)
				block(i,-h+1,1,h,1 if i>1 else 2)
				if i%4==0:block(i,-h+2,1,2,3,.9)
				block(i,-h,1,1,3)
				if i%4:block(i,1,1,1,4)
			glow(-3,-4,3,3.+2.*night)
			glow(1,3,4,2.4)
