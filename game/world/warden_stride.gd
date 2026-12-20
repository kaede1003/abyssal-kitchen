extends RefCounted
## Bind measurements are source pixels. Each row describes a complete chain
## [upper, lower, shoulder, knee, ankle, contact, stance x, phase, bend, fore].
## Stance positions use world units, looking left. The last joint stays level
## even when an upper arm or thigh is rotated far away from its bind pose.
const LEGS := {
	1:[
		["arm","foot",343,382,394,386,347,462,337,510, 9.,.0,1,true],
		["paw","wrist",204,389,159,391,130,448,119,501,-35.,.06,-1,true],
		["heel","calf",419,415,460,411,459,452,461,482,35.,.42,1,false],
		["heel_far","calf_far",266,416,308,435,285,456,266,477,0.,.48,1,false]],
	2:[
		["shoulder","foot",292,347,298,403,270,451,242,501,-20.,.0,1,true],
		["foot_far","claw_far",137,401,99,421,87,454,75,484,-51.,.50,-1,true],
		["haunch","heel",596,364,611,412,623,447,630,486,54.,.60,1,false],
		["foot_back","claw_back",436,380,449,420,425,456,413,478,15.,.10,1,false]],
	4:[
		["arm","paw",360,376,344,464,278,594,285,687,-10.,.0,1,true],
		["far","paw_far",144,437,91,518,81,593,87,677,-45.,.5,-1,true],
		["foot","hock",568,462,588,523,615,618,600,680,45.,.58,1,false],
		["rear","hock_far",433,550,444,595,420,640,409,665,13.,.08,1,false]],
	8:[
		["foot_near","knee_near",173,469,72,491,28,597,11,647,-24.,.0,-1,true],
		["foot_far","knee_far",140,457,39,479,-5,585,-22,635,-39.,.50,-1,true],
		["haunch","shin",378,457,496,520,560,614,614,676,41.,.46,1,false],
		["haunch_far","shin_far",361,467,427,538,478,614,521,675,25.,.96,1,false]],
	11:[
		["arm","elbow",190,231,145,265,100,296,91,325,-14.,.0,-1,true],
		["arm_far","elbow_far",149,226,104,253,68,282,42,303,-21.,.47,-1,true],
		["hip","foot",302,217,361,260,408,284,445,309,20.,.56,1,false],
		["hip_far","foot_far",287,231,346,274,393,298,430,323,11.,.07,1,false]],
	111:[
		["arm","elbow",179,128,101,156,71,186,40,218,-16.,.0,-1,true],
		["arm_far","elbow_far",148,154,116,180,91,206,82,228,-11.,.47,-1,true],
		["hip","foot",303,111,379,154,411,186,446,208,19.,.56,1,false],
		["hip_far","foot_far",274,135,350,178,382,210,417,232,7.,.07,1,false]],
	15:[
		["shin_l","boot_l",238,421,224,476,229,554,202,608,-26.,.0,-1,true],
		["shin_r","boot_r",359,414,385,465,411,540,421,623,28.,.50,1,true]]
}

## Independent paint planes, cut in order to preserve overlap, then sorted
## back to front. The last radius keeps the shoulder socket on both planes.
const CUTS := {
	1:[
		["arm",[306,389,315,362,336,350,358,353,368,364,402,372,409,388,400,413,369,455,370,465,408,474,414,523,252,528,247,477,300,468,329,450,354,404,319,405],1,[[358,410,-100],[410,443,-78],[443,465,42]],66],
		["paw",[0,363,205,364,230,385,225,418,181,408,164,448,208,465,216,519,0,520],0,[],34],
		["heel",[375,462,402,425,418,396,442,386,469,393,481,408,484,450,530,481,516,503,413,496,408,472],1,[],49],
		["heel_far",[204,449,250,449,230,438,222,410,288,420,321,451,322,482,204,485],0,[],43]],
	2:[
		["shoulder",[151,513,150,470,201,429,221,387,226,354,248,323,273,316,306,319,333,340,356,377,353,419,346,508],1,[],79],
		["haunch",[556,497,543,420,556,380,581,356,611,354,640,365,667,393,712,452,712,510],1,[],61],
		["foot_far",[0,500,0,417,50,417,67,428,89,407,108,391,133,381,165,392,183,420,148,497],0,[],42],
		["foot_back",[350,491,351,450,382,449,401,436,443,432,477,434,491,486],0,[],41],
		["neck",[0,258,116,260,162,263,196,267,235,283,245,302,233,354,216,398,194,423,153,402,108,380,66,428,0,430],0,[],24],
		["shell",[50,0,712,0,712,390,652,393,630,366,609,351,588,351,561,386,532,391,500,389,462,401,447,376,417,368,396,355,383,354,348,330,322,309,273,294,240,292,224,271,192,271,177,260,135,264,104,261,85,268,60,267],1,[],0]],
	4:[
		["arm",[195,701,197,603,219,591,215,553,279,486,269,437,292,403,297,355,318,326,363,314,391,328,414,356,429,411,475,462,442,517,407,553,377,608,351,637,351,667,362,702],1,[],92],
		["foot",[491,686,523,613,507,582,517,517,516,461,541,421,588,421,649,451,695,499,695,701],1,[],74],
		["rear",[350,676,363,555,426,520,478,547,490,677],0,[],53]],
	8:[
		["foot_near",[0,663,0,559,40,530,52,481,78,474,128,460,173,450,187,461,189,497,101,504,78,523,49,585,32,651],1,[],36],
		["foot_far",[0,420,62,420,120,452,157,457,166,478,104,515,141,580,66,599,43,536,0,509],0,[],28],
		["haunch",[340,464,403,428,437,459,451,493,498,469,535,523,562,567,643,676,588,710,472,550,441,523,392,507],1,[],68],
		["haunch_far",[306,462,355,445,447,499,477,570,556,680,487,702,415,547,343,522],0,[],59]],
	11:[
		["arm",[66,327,83,284,110,272,147,252,171,225,195,205,224,209,252,230,217,254,190,278,140,279,124,295,105,327],1,[],57],
		["arm_far",[20,327,21,267,94,258,119,241,144,219,162,218,177,245,94,293,75,327],0,[],35],
		["hip",[271,219,276,202,319,201,336,219,400,247,480,313,421,324,377,277,320,248],1,[],48],
		["hip_far",[258,232,287,211,401,275,394,305,335,279,281,265],0,[],37]],
	111:[
		["arm",[23,232,34,176,106,150,140,139,160,117,184,108,229,131,193,170,139,166,104,169,74,206,60,229],1,[],51],
		["arm_far",[68,243,63,206,126,163,139,139,211,149,223,179,138,183,88,244],0,[],33],
		["hip",[258,128,268,101,298,88,331,98,359,136,399,143,466,203,433,219,390,191,366,170,321,166],1,[],47],
		["hip_far",[246,130,287,117,398,176,380,206,299,178,262,158],0,[],34]],
	15:[
		["shin_l",[100,622,104,548,159,532,164,458,187,426,221,395,249,402,283,446,303,467,307,532,318,619],0,[],70],
		["shin_r",[318,641,314,450,317,409,338,385,375,386,419,423,448,471,535,570,525,641],1,[],74],
		["far",[0,288,97,310,144,312,189,334,202,364,191,420,165,437,153,536,0,532],0,[],55]]
}

static func hinges(no: int) -> bool:
	return LEGS.has(no)


## The mantis shares a skin with the abdomen. Its stilts already have
## their own bones, without the extra toe plates used by quadrupeds.
static func supports(no:int)->bool:
	return no==3 or hinges(no)


static func contacts(no:int,r)->PackedInt32Array:
	var tips:=PackedInt32Array()
	if no==3:
		for key in ["spur_l","spur_r","heel_l","heel_r"]:tips.append(r.bones.find(key))
	else:
		for upper in r.feet:tips.append(r.feet[upper][1])
	return tips

static func prepare(no: int, source: Array, feet: Dictionary) -> Array:
	var spec := source.duplicate(true)
	if spec.size() < 4: spec.append([])
	if no == 8: spec[3].pop_front()
	if no == 4:
		spec[3] = [["far",[0,458,76,416,130,395,184,431,218,477,210,548,181,584,178,725,0,725],0,[],49]]
	for layer in CUTS[no]: spec[3].append(layer)
	for leg in LEGS[no]:
		var chain := []
		for j in 3:
			var name: String = leg[j] if j<2 else "toe_"+leg[0]
			var id: int = spec[2].find_custom(func(row): return row[0]==name)
			var parent := "body" if not j else String(spec[2][chain[-1]-1][0])
			if not j and id>=0: parent = spec[2][id][1]
			var at := 2 + j*2
			var row := [name,parent,leg[at],leg[at+1],leg[at+2],leg[at+3],48]
			if id<0:
				id = spec[2].size()
				spec[2].append(row)
			else:
				spec[2][id] = row
			chain.append(id+1)
		feet[chain[0]] = [chain[1],chain[2],leg[10],leg[11],leg[12],leg[13]]
	return spec


## The far foreleg crosses the near shin in the hart painting. Reuse the
## uninterrupted articulated surface behind it, with an independent bind
## origin, pose and softer shade. Each wolf's far hock is also occluded.
static func overlap(no: int, r, pieces: Array, source: Image) -> void:
	for rect in {
		1:[Rect2i(0,469,534,60)],
		2:[Rect2i(0,454,712,62)],
		4:[Rect2i(0,611,695,121)],
		8:[Rect2i(0,521,669,220)],
		11:[Rect2i(0,275,448,50),Rect2i(0,243,112,34),Rect2i(355,265,63,28)],
		111:[Rect2i(0,188,430,100)],
		15:[Rect2i(0,518,639,152)]}[no]:
		source.fill_rect(rect,Color.TRANSPARENT)
	if no not in [8,11,111]: return
	var near := "foot_near" if no==8 else "hip"
	var far := "foot_far" if no==8 else "hip_far"
	var from: int = r.bones.find(near)
	var to: int = r.bones.find(far)
	var sample: Array
	for piece in pieces:
		if piece[0]==from: sample=piece
	for piece in pieces:
		if piece[0]!=to: continue
		piece[1] = sample[1]
		piece[2] = sample[2]+(r.pivot[to]-r.pivot[from])/r.unit


static func weights(r, skin, p: Vector2) -> void:
	var a: int = skin.root
	var b: int = r.feet[a][0]
	var c: int = r.feet[a][1]
	var axis: Vector2 = r.pivot[c]-r.pivot[b]
	var u: float = axis.dot(p-r.pivot[b])/maxf(1.,axis.length_squared())
	var low := smoothstep(-.34,.31,u)
	var end := smoothstep(.57,1.14,u)
	skin.weights.append(Vector3(1.-low,low-end,end))
	skin.joints.append(a)
	skin.joints.append(b)
	skin.joints.append(c)


static func ground(g: Dictionary, x: float) -> float:
	if g.has("treads"):
		var slot:=clampi(floori((x-g.edge_x)/20.),0,g.treads.size()-1)
		return g.treads[slot]
	var heights: Variant = g.get("feet", [])
	if heights.size()<5: return g.floor
	var lane := clampf(2.+2.*x/maxf(.01,g.span),0.,4.)
	var i := mini(3,floori(lane))
	return lerpf(heights[i],heights[i+1],lane-i)


## A swing travels one stride in world space. Anticipate the next ledge
## before the toe crosses its edge, and lower it only near touchdown.
## Read the same trajectory in reverse for backpedalling.
static func edge_height(no:int,g:Dictionary,lag:float,dx:float,face:float,lift:float)->float:
	var here:=ground(g,dx)
	if lift<=.0 or not g.has("treads") or not g.has("pins") or g.has("release"):return here
	var support:float=SUPPORT[no]
	var w:=clampf((cycle(no,g,lag)-support)/(1.-support),0.,1.)
	var u:=w*w*w*(10.+w*(-15.+6.*w))
	var extent:float=face*g.stride
	var start:=dx-extent*u
	var y0:=ground(g,start)
	var y1:=ground(g,start+extent)
	var highest:=minf(y0,y1)
	for offset:float in [.25,.5,.75]:highest=minf(highest,ground(g,start+extent*offset))
	if highest==maxf(y0,y1):return here
	var height:=highest+(y0-highest)*(1.-smoothstep(0.,.31,w))+(y1-highest)*smoothstep(.69,1.,w)
	return minf(height,here)


static func twin_offsets(g: Dictionary, face: float) -> PackedVector2Array:
	var k: float = g.get("scale",1.)
	var gap := (30.+minf(1.,g.get("speed",0.)/140.)*2.)*k
	var shift := PackedVector2Array()
	for side: float in [1.,-1.]:
		var x := gap*face*side
		var y := (0. if side>0. else 5.)*k
		if g.get("grounded",false):
			y += clampf(ground(g,x)-g.floor,-14.*k,14.*k)
		shift.append(Vector2(x,y))
	return shift


## The two-link solution sits in an untilted plane. Place the sole first,
## subtract the toe lever, then bend the knee towards the outside of the
## silhouette. Axial stretch is reserved for a high step, never toe rotation.
static func _segment(a: Vector2, b: Vector2, at: Vector2, end: Vector2) -> Transform2D:
	var rest := b-a
	var aim := end-at
	var length := aim.length()/maxf(.01,rest.length())
	var basis := Transform2D(aim.angle(),Vector2(length,1.),0.,at)
	return basis.rotated_local(-rest.angle()).translated_local(-a)


static func _ik(r, bones: Array[Transform2D], plane: Transform2D, upper: int, point: Vector2, roll: float) -> void:
	var leg: Array = r.feet[upper]
	var lower: int = leg[0]
	var toe: int = leg[1]
	var a: Vector2 = r.pivot[upper]
	var b: Vector2 = r.pivot[lower]
	var c: Vector2 = r.pivot[toe]
	var sole: Vector2 = r.tip[toe]
	var hip: Vector2 = plane.affine_inverse() * (bones[r.parent[upper]]*a)
	var heel := point-(sole-c).rotated(roll)
	var path := heel-hip
	var reach := maxf(path.length(),.01)
	var side := path/reach
	var first := a.distance_to(b)
	var last := b.distance_to(c)
	var normal := .75 if r.bones.has("antler") else .89
	var ratio := maxf(normal,reach/(first+last)*1.013)
	first *= ratio
	last *= ratio
	var along := clampf((reach*reach+first*first-last*last)/(2.*reach),0.,reach)
	var flex := minf(sqrt(maxf(0.,first*first-along*along)),.84*minf(first,last))
	var knee := hip + side*along + side.orthogonal()*flex*float(leg[4])
	bones[upper] = plane*_segment(a,b,hip,knee)
	bones[lower] = plane*_segment(b,c,knee,heel)
	bones[toe] = plane*Transform2D(roll,point).translated_local(-sole)


## A support foot moves backwards at exactly the speed of the root, then
## leaves the ground, passes the other limb and decelerates into contact.
## Species differ in support ratio, apex height and running cadence.
const SUPPORT := {1:.63,2:.68,3:.56,4:.55,8:.46,11:.45,111:.45,15:.62}
const CLEAR := {1:6.,2:7.,3:11.,4:13.,8:14.,11:6.,111:5.,15:12.}


static func cycle(no: int, g: Dictionary, lag: float) -> float:
	return fposmod(float(g.phase)/TAU + lag + (.29 if no==111 else 0.), 1.)


## From lift-off to the next plant, a fifth-order path matches the
## horizontal velocity and acceleration of both stationary endpoints.
static func step_at(no:int,g:Dictionary,lag:float)->Vector3:
	var u:=cycle(no,g,lag)
	var support:float=SUPPORT[no]
	var w:=clampf((u-support)/(1.-support),0.,1.)
	var blend:=w*w*w*(10.+w*(-15.+6.*w))
	var direction:float=1. if g.get("signed_phase",false) else g.get("direction",1.)
	var h:=pow(maxf(0.,sin(PI*w)),1.5)
	var x:float=(u-support*.5-blend)*g.stride/g.scale*direction
	var roll:=(-.18*sin(TAU*w)-.04*h)*direction
	return Vector3(x,h,roll)


static func step(no:int,g:Dictionary,lag:float)->Vector3:
	var pins:Dictionary=g.get("pins",{})
	var id:=str(no*100+roundi(lag*100.))
	if pins.has(id):
		var pin:Array=pins[id]
		return Vector3(pin[0],pin[1],pin[2])
	return step_at(no,g,lag) if g.speed>.001 else Vector3.ZERO


## The mantis's two front stilts have a separate thigh and shin. Its
## short hind legs are single blades with sockets tucked under the tail.
## These are the same tip bones as in the attack rig, so existing recorded
## attacks retain their topology, masks, and bind-pose data.
const STILTS:=[
	["spur_l","foot_l",-39.,.0],
	["spur_r","foot_r",26.,.49],
	["heel_l","",-18.,.51],
	["heel_r","",46.,.03]]


static func _stilts(r,bones:Array[Transform2D],plane:Transform2D,s:Dictionary,center:Vector2)->void:
	var g:Dictionary=s.gait
	if not g.grounded:return
	# Only offline, stationary attack samples retain their authored stilts.
	# A real foot remains locked after the braking pins have settled.
	if not g.get("signed_phase",false) and g.speed<=.001 and (s.has("beat") or s.has("combo") or s.has("crush")):return
	var inverse:=plane.affine_inverse()
	for row in STILTS:
		var lower:int=r.bones.find(row[0])
		var upper:int=r.bones.find(row[1])
		var b:Vector2=r.pivot[lower]
		var c:Vector2=r.tip[lower]
		var advance:=step(3,g,row[3])
		var x:float=row[2]+advance.x
		var dx:=plane.origin.x-center.x+plane.x.x*x
		var y:float=(edge_height(3,g,row[3],dx,-signf(plane.x.x),advance.y)-s.height+center.y-plane.origin.y)/g.scale
		var toe:=Vector2(x,clampf(y,40.,81.)-advance.y*CLEAR[3])
		if upper<0:
			var root:Vector2=b
			var parent:=0
			if row[0]=="heel_r":
				# Hide the proximal end under the moving last abdominal band.
				parent=r.bones.find("tail")
				root=(Vector2(402,486)-r.center)*r.unit
			var hip:Vector2=inverse*(bones[parent]*root)
			bones[lower]=plane*_segment(b,c,hip,toe)
			continue
		var a:Vector2=r.pivot[upper]
		var hip:Vector2=inverse*(bones[0]*a)
		var axis:=hip.direction_to(toe)
		var d:=maxf(.01,hip.distance_to(toe))
		var l1:=a.distance_to(b)
		var l2:=b.distance_to(c)
		var k:=maxf(1.,d/(l1+l2)*1.01)
		var along:=clampf((d*d+k*k*(l1*l1-l2*l2))/(2.*d),-l1*k,l1*k)
		var side:=1. if row[0]=="spur_l" else -1.
		var across:=sqrt(maxf(0.,l1*l1*k*k-along*along))
		var knee:=hip+axis*along-axis.orthogonal()*(across*side)
		bones[upper]=plane*_segment(a,b,hip,knee)
		bones[lower]=plane*_segment(b,c,knee,toe)


## The painted arm is a rigid plate with a fixed shoulder-to-knuckle
## length. Rotate that lever about the chest socket even during the
## upswing. Solve its descending arc against the sampled ground before
## lowering the fist, instead of shortening the upper arm to reach it.
static func _hammer(r,bones:Array[Transform2D],plane:Transform2D,upper:int,s:Dictionary,center:Vector2,rest:Vector2)->Vector2:
	var g:Dictionary=s.gait
	var beat:Dictionary=s.beat
	var k:float=g.scale
	var shoulder:Vector2=plane.affine_inverse()*(bones[r.parent[upper]]*r.pivot[upper])
	var toe:int=r.feet[upper][1]
	var radius:float=r.pivot[upper].distance_to(r.tip[toe])
	var x:float=shoulder.x-32.
	var floor_y:=rest.y
	for j in 3:
		var dx:=plane.origin.x-center.x+plane.x.x*x
		floor_y=(ground(g,dx)-s.height+center.y-plane.origin.y)/k
		var dy:=clampf(floor_y-shoulder.y,-radius,radius)
		x=shoulder.x-sqrt(maxf(0.,radius*radius-dy*dy))
	var plant:=Vector2(x,floor_y)
	var raise:float=beat.load
	var impact:float=beat.impact
	var amount:=smoothstep(.0,.42,maxf(raise,impact))
	var stance:=rest.lerp(plant,smoothstep(.03,.83,impact))
	var sweep:=smoothstep(.0,1.,raise)
	var angle:=lerpf((stance-shoulder).angle(),4.69,sweep)
	var at:=shoulder+Vector2.from_angle(angle)*radius
	# Hold the fist on the actual ledge after impact, including a step
	# just outside the lever's reach. The support hand never leaves it.
	at=at.lerp(stance,1.-smoothstep(0.,.075,raise))
	return rest.lerp(at,amount)

static func plant(no: int,r,bones: Array[Transform2D],plane: Transform2D,s: Dictionary,center: Vector2) -> void:
	if no==3:
		_stilts(r,bones,plane,s,center)
		return
	var g: Dictionary = s.gait
	var k: float = g.scale
	var face := -signf(plane.x.x)
	var air: bool = not g.grounded
	var drop := smoothstep(-96.,184.,g.vy)
	var home: float = {1:37.,2:39.,4:54.,8:49.,11:20.,111:15.,15:61.}[no]
	var away := (float(g.floor)-float(s.height))/k-(20. if no==111 else home)
	var flight := smoothstep(0.,12.,away)
	for upper in r.feet:
		var leg: Array = r.feet[upper]
		var front: bool = leg[5]
		var side := -1. if front else 1.
		var u := cycle(no,g,leg[3])
		var advance:=step(no,g,leg[3])
		var x:float=leg[2]+advance.x
		var paw_lift:=0.
		if no==8 and s.has("combo") and not air:
			# Alternating forelegs lead the two landings. Do this before
			# sampling the floor so extended hooves find the correct ledge.
			var clock:float=s.combo.clock
			var near:bool=leg[3]<.28
			for pass_no in 2:
				var offbeat:=near==(pass_no==1)
				var age:=clock-(1.21 if pass_no else .31)
				var lead:=age+(.052 if offbeat else 0.)
				var up:=smoothstep(-.37,-.12,lead)*(1.-smoothstep(.005,.151,lead))
				var push:=smoothstep(-.07,.123,lead)*(1.-smoothstep(.249,.49,lead))
				if front:
					x+=(4.5 if offbeat else 6.8)*up-(4.2 if offbeat else 12.6)*push
					paw_lift+=up*(9. if offbeat else 16.)
				else:
					x+=push*(3.5 if offbeat else 1.8)-up*3.
			# The stationary wind-up has its own weight shift. On a live
			# dash the planted hooves are already driving that translation.
			if g.has("pins"):
				var release:=smoothstep(.15,.33,g.get("stop_time",.0))
				var reach:=maxf(smoothstep(.0,10.,paw_lift),release)
				x=lerpf(leg[2]+advance.x,x,reach)
		if no==4 and s.has("beat") and front and r.bones[upper]=="far":
			x+=9.*float(s.beat.lead)-6.*float(s.beat.wind)
		var dx := plane.origin.x-center.x-face*x*k
		var y := (edge_height(no,g,leg[3],dx,face,advance.y)-float(s.height)+center.y-plane.origin.y)/k
		var curve:=advance.y
		var angle:=advance.z
		var tip: Vector2 = r.tip[leg[1]]
		if air and g.action=="climb" and g.has("grip"):
			# Reach for the actual wall in pairs, peel one paw at a time.
			var grip: float = (g.grip-s.x)*-face/k
			var arm: Vector2 = plane.affine_inverse()*(bones[0]*r.pivot[upper])
			var near := grip*side>0.
			var grip_point := arm+Vector2(clampf(grip-arm.x,-19.,19.), 6.)
			grip_point.y += 8.*sin(u*TAU)+side*6.
			if near and absf(grip-arm.x)<26.:
				grip_point.x = grip - side*curve*4.
			_ik(r,bones,plane,upper,grip_point,side*1.1)
			continue
		if air:
			var hold := Vector2(x,y-curve*float(CLEAR[no]))
			var toe_angle := angle
			var tuck := 1.-drop
			var lead := 1.-smoothstep(.11,.4,leg[3])
			x = lerpf(leg[2],tip.x,.6*tuck)
			y = tip.y - (CLEAR[no]*.75 + lead*3.)*tuck
			x += side*(.5*tuck+drop*2.)
			if no in [8,11,111]:
				x += side*(4.*tuck+2.*lead)
				y = tip.y - (CLEAR[no]*(.58 if front else .28)+lead*1.8)*tuck
			elif no in [2,15]:
				y = tip.y-3.8*tuck
			if no == 1 and not front:
				y += 5.*tuck
				x += 4.*tuck
			angle = lerpf(toe_angle,side*(.16+.09*lead)*tuck,flight)
			x = lerpf(hold.x,x,flight)
			y = lerpf(clampf(hold.y,home-21.,home+20.),y,flight)
		else:
			y = clampf(y,home-21.,home+20.) - curve*float(CLEAR[no])
			if no==4 and s.has("beat") and upper==r.bones.find("arm"):
				var at:=_hammer(r,bones,plane,upper,s,center,Vector2(x,y))
				var socket:Vector2=plane.affine_inverse()*(bones[r.parent[upper]]*r.pivot[upper])
				var axis:Vector2=tip-r.pivot[upper]
				angle=axis.angle_to(at-socket)
				x=at.x
				y=at.y
			if no==1:
				x += side*3.*float(s.q)
			if no==8 and front and s.has("combo"):
				y-=paw_lift
				angle+=paw_lift*.023
			elif no==8 and front:
				y -= 11.*float(s.q)
				x += 4.*float(s.q)-4.*float(s.hit)
		if s.has("crush") and front and no in [4,8]:
			var drive:=preload("res://game/world/warden_fracture_pose.gd").phase(s.crush)
			if no==4 and upper==r.bones.find("arm"):
				x-=11.*drive.x
				y-=32.*drive.x
				x=lerpf(x,clampf((s.crush.x-s.x)*-face,-65.,-12.),drive.y)
				y=lerpf(y,clampf(s.crush.y-s.height,-32.,32.),drive.y)
				angle+=.82*drive.x+.41*drive.y
			elif no==8 and leg[3]<.3:
				x+=6.*drive.x-11.*drive.y
				y-=7.*drive.x
		_ik(r,bones,plane,upper,Vector2(x,y),angle)


static func _bend(pose:Dictionary,bone:String,radians:float)->void:
	var prev: Variant = pose.get(bone,0.)
	if prev is Array: prev[0] += radians
	else: pose[bone] = float(prev)+radians


## Tilt from a clip is in local art space, the measured ground angle is
## applied separately in world space. Only the trunk carries both signals.
static func animate(no:int,pose:Dictionary,s:Dictionary,t:float)->void:
	var g:Dictionary=s.gait
	var track:Dictionary=g.get("motion",{})
	var swing:float=track.get("swing",0.)
	var pitch:float=track.get("tilt",0.)
	var flow:float=track.get("sway",0.)
	var height:float=track.get("rise",0.)
	var breath:float=track.get("breath",.5)-.5
	var load:float=track.get("squash",0.)
	var phase:float=g.phase+(.29*TAU if no==111 else 0.)
	var land:float=g.lift
	var speed:=smoothstep(0.,66.*float(g.scale),g.speed)
	var up:=0. if g.grounded else smoothstep(0.,220.,-float(g.vy))
	var down:=0. if g.grounded else smoothstep(0.,260.,g.vy)
	var reach:=sin(phase)*speed
	var lag:=sin(phase-.89)*speed
	var hit:float=s.hit
	var q:float=s.q
	if hinges(no):
		pitch += .145*up-.17*down
		height -= land*(5.5 if no in [4,8,15] else 3.)
		load += .075*land
	match no:
		1:
			pitch += .046*reach-.082*q
			height -= 2.9*q+1.2*breath
			_bend(pose,"spine",.085*swing+.097*up-.13*land)
			_bend(pose,"crown",.24*down-.19*up-.29*land-.14*lag)
			_bend(pose,"stem",.14*lag+.19*land)
			_bend(pose,"leaf",.22*up-.18*down)
		2:
			_bend(pose,"neck",.094*lag-.15*land+.053*swing)
			_bend(pose,"jaw",-.17*up+.09*down)
			_bend(pose,"shell",.048*reach-.07*land)
			pose.shell[2] += 2.4*land-1.3*breath
			height -= 1.7*q
		3:
			_bend(pose,"thorax",.072*swing-.16*down)
			for side in ["l","r"]:
				var k:=1. if side=="l" else -1.
				_bend(pose,"sickle_"+side,k*(.21*reach-.27*q+.39*hit))
				_bend(pose,"hook_"+side,k*(.27*lag-.24*hit))
				_bend(pose,"blade_"+side,k*.24*swing)
				_bend(pose,"spur_"+side,k*.25*reach)
				_bend(pose,"heel_"+side,-k*.19*lag)
		4:
			_bend(pose,"chest",.08*reach+.079*swing+.09*q-.15*hit)
			_bend(pose,"neck",-.064*lag-.19*land)
			_bend(pose,"crown",-.083*lag+.073*up)
			_bend(pose,"fruit_l",.28*swing-.32*land)
			_bend(pose,"fruit_r",-.29*lag+.3*land)
			height -= 1.5*breath+2.*hit
		5:
			_bend(pose,"neck",.096*reach+.095*up-.095*down)
			_bend(pose,"throat",.12*swing)
			_bend(pose,"foot",-.23*lag+.31*up)
			_bend(pose,"leg",.27*lag-.2*down)
			_bend(pose,"coil",-.17*lag)
			_bend(pose,"loop",.22*reach)
			_bend(pose,"plume",.26*lag)
		6:
			_bend(pose,"shell",.046*swing)
			_bend(pose,"mast",-.13*lag+.15*down-.16*up)
			_bend(pose,"bow",-.09*lag)
			_bend(pose,"flag",-.21*swing)
			_bend(pose,"neck",-.073*reach-.099*land)
			pose.wake[2] += 1.4*lag
			_bend(pose,"tail",.12*swing)
		7:
			# The canopy's depth and rim are already in the projected cel.
			pose.canopy[2] += 1.65*swing
			_bend(pose,"skirt",-.14*lag)
			_bend(pose,"train",-.16*reach)
			for side in ["l","r"]:
				_bend(pose,"tail_"+side,-.19*swing+.13*down)
				_bend(pose,"whip_"+side,-.17*lag)
				_bend(pose,"curl_"+side,.21*reach)
		8:
			_bend(pose,"neck",.08*lag-.13*land-.15*q+.099*hit)
			_bend(pose,"antler",-.072*swing-.11*land)
			_bend(pose,"mane",-.15*reach+.22*up)
			_bend(pose,"tail",-.17*lag+.26*up-.22*down)
			_bend(pose,"tassel",.19*swing-.31*land)
			height -= 1.7+1.3*q
		9:
			pitch += .13*up-.15*down
			_bend(pose,"town",-.06*swing)
			_bend(pose,"tail",.18*lag)
			_bend(pose,"fluke",.22*reach)
			_bend(pose,"fin",.37*swing+.26*q-.35*hit)
			_bend(pose,"far",-.24*swing)
		10:
			var flap:=sin(t*7.8-.68)
			for side in ["l","r"]:
				var k:=1. if side=="l" else -1.
				_bend(pose,"wing_"+side,k*(.24*flap+.14*reach))
				_bend(pose,"cusp_"+side,k*(.24*sin(t*7.8-1.45)+.12*lag))
				_bend(pose,"fan_"+side,k*(-.19*flap+.16*swing))
				_bend(pose,"veil_"+side,k*.08*flap)
			_bend(pose,"silk",.2*swing)
		11,111:
			pose.body = [.078*reach+.091*q-.118*hit,0.,0.]
			height = .55*height+1.8*speed*sin(2.*phase-.74)-1.4*q
			_bend(pose,"mane",.13*lag+.15*up-.25*land)
			_bend(pose,"flow",-.21*reach+.32*up-.17*down)
			_bend(pose,"fire",-.21*lag+.26*land)
		12:
			_bend(pose,"back",.119*reach)
			_bend(pose,"skull",-.095*lag)
			_bend(pose,"fore",-.038*reach)
			_bend(pose,"oar",.22*swing)
			_bend(pose,"lantern",-.22*lag)
			_bend(pose,"cloak",-.16*swing)
		13:
			var drive:=.32*sin(t*7.4-.26)+.17*swing+.18*hit
			_bend(pose,"wing",drive)
			_bend(pose,"far",-.8*drive)
			_bend(pose,"quills",.21*sin(t*7.4-1.)+.13*lag)
			_bend(pose,"talon",.33*up-.31*down)
			_bend(pose,"stream",-.16*lag+.13*up)
		15:
			pitch += .047*reach
			_bend(pose,"arm",.31*reach-.22*q+.18*hit)
			_bend(pose,"piston",-.23*lag+.26*q-.21*hit)
			_bend(pose,"anvil",.13*swing)
			_bend(pose,"far",-.32*reach+.21*hit)
			_bend(pose,"hammer",.17*lag)
			_bend(pose,"kettle",-.049*lag+.045*swing)
			pose.kettle[2] += 3.7*land-1.7*breath
		16:
			_bend(pose,"housing",-.067*swing)
			_bend(pose,"swing",.22*lag+.26*swing)
			_bend(pose,"banner_l",-.21*reach+.14*up)
			_bend(pose,"banner_r",-.19*lag+.14*up)
	# Pelvis first, shoulders and head a fraction of a stride later.
	# Compression peaks as the diagonal support pair carries the weight.
	# Never layer a second driver over a locked attack or a wall strike.
	if g.grounded and speed>.0 and supports(no) and not (s.has("beat") or s.has("combo") or s.has("crush") or s.has("carapace")):
		var compress:float=cos((phase-PI*float(SUPPORT[no]))*2.)*speed
		var rebound:float=sin((phase-PI*float(SUPPORT[no]))*2.)*speed
		match no:
			1,2,15:
				height-=compress*(1.9 if no==15 else 1.23)
				flow+=1.2*lag
				pitch+=.038*reach
			3:
				height-=2.5*compress+1.4*speed
				flow+=1.6*lag
				pitch+=.066*reach-.05*speed
				_bend(pose,"thorax",.068*lag-.036*rebound)
				_bend(pose,"neck",-.068*lag+.084*reach)
				_bend(pose,"wing_l",.17*lag-.12*compress)
				_bend(pose,"wing_r",-.15*lag+.13*compress)
				_bend(pose,"tail",-.105*reach+.068*rebound)
			4:
				height-=2.45*compress+.85*speed
				flow+=1.65*reach
				pitch+=.052*lag
				_bend(pose,"chest",-.065*lag+.044*rebound)
				_bend(pose,"crown",.089*lag-.087*reach)
			8:
				height-=3.25*compress+1.05*speed
				flow+=1.68*rebound
				pitch+=.072*reach-.034*compress
				_bend(pose,"neck",-.108*lag-.062*rebound)
				_bend(pose,"face",.066*lag+.078*rebound)
				_bend(pose,"antler",.062*lag-.055*compress)
				_bend(pose,"ear",.24*reach-.074*compress)
				_bend(pose,"tail",-.12*reach+.058*lag)
				_bend(pose,"tip",.17*lag)
			11,111:
				height-=1.5*compress
				pitch+=.071*lag
				_bend(pose,"muzzle",.094*lag-.108*reach)
	var body: Array = pose.get("body",[0.,0.,0.])
	# Feed the vertical track to the hip/leg solver. A rigid chest and
	# the attached masks then keep their size through take-off and landing.
	pose.body = [body[0]+pitch,body[1]+flow,body[2]-height+load*17.-.74*breath]
