extends RefCounted
## Per-species rest skeleton, measured on the unscaled illustration. Each
## independently occluding surface shares one connected triangle grid.
## Vertices follow up to three joints, in *world* pixels. Pose sampling has
## no clock of its own, so replay, hit stop and the final frame agree.
const Shallows = preload("res://game/world/warden_limbs.gd")
const Depths = preload("res://game/world/warden_depths.gd")
const CastPose = preload("res://game/world/warden_performance.gd")
const Stride = preload("res://game/world/warden_stride.gd")
const CarapaceArt = preload("res://game/world/warden_shell_art.gd")
const Actions=preload("res://game/world/warden_actions.gd")
const Reel=preload("res://game/world/warden_reel.gd")
const Sickle=preload("res://game/world/warden_sickle.gd")
const MonsterLive2D=preload("res://game/art/monster_live2d.gd")
const KEEPER := "res://game/art/keepers/"
const STEP := 4.2
static var _cache := {}


class SurfaceMesh:
	var texture: Texture2D
	var cel: String
	var views: Texture2D
	var tint := Color.WHITE
	var root: int
	var stride: int
	var rest := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var joints := PackedInt32Array()
	var weights := PackedVector3Array()


class Skeleton:
	var width: float
	var unit: float
	var center: Vector2
	var size: Vector2
	var bones := ["body"]
	var parent := [-1]
	var pivot := PackedVector2Array([Vector2.ZERO])
	var tip := PackedVector2Array([Vector2.ZERO])
	var radius := PackedFloat32Array([0.])
	var skins: Array[SurfaceMesh] = []
	var feet := {}


static func group(no: int) -> Array:
	return [11, 111] if no == 11 else [no]


static func ground_offset(no: int, clearance: float) -> float:
	# The kiln's soles are 61 world pixels below the hinge of its hip.
	return clampf(clearance-61., -31., 0.) if no == 15 else 0.


static func twin_offsets(gait: Dictionary, face: float) -> PackedVector2Array:
	return Stride.twin_offsets(gait, face)


static func skeleton(no: int, s: Dictionary) -> Skeleton:
	return rig(no, s.has("gait"))


static func rig(no: int, mobile := false) -> Skeleton:
	var index := no + 1000 if mobile and Stride.hinges(no) else no
	if _cache.has(index): return _cache[index]
	var spec := Shallows.layout(no) if no <= 8 else Depths.layout(no)
	var key := "B011b" if no == 111 else ("B011a" if no == 11 else "B%03d"%no)
	var atlas: Texture2D = load(KEEPER + key + ".png")
	var r := Skeleton.new()
	r.width = spec[0]
	r.center = spec[1]
	r.unit = r.width / atlas.get_width()
	r.size = atlas.get_size() * r.unit
	var roots := [0]
	if index != no: spec = Stride.prepare(no, spec, r.feet)
	for joint in spec[2]:
		var parent := r.bones.find(joint[1])
		assert(parent >= 0 and not r.bones.has(joint[0]), "Bad bone in " + key)
		r.bones.append(joint[0])
		r.parent.append(parent)
		r.pivot.append((Vector2(joint[2], joint[3]) - r.center) * r.unit)
		r.tip.append((Vector2(joint[4], joint[5]) - r.center) * r.unit)
		r.radius.append(joint[6] * r.unit)
		roots.append(0)
	var pieces := []
	if spec.size() > 3 and not spec[3].is_empty():
		var source := atlas.get_image()
		if source.is_compressed(): source.decompress()
		if source.get_format() != Image.FORMAT_RGBA8: source.convert(Image.FORMAT_RGBA8)
		for section in spec[3]:
			var id := r.bones.find(section[0])
			assert(id > 0, "Missing layer root in " + key)
			roots[id] = id
			var origin := r.center + r.pivot[id] / r.unit
			var radius: float = section[4] if section.size()>4 else r.radius[id] / r.unit * .55
			var underlay: Array = section[3] if section.size()>3 else []
			var cut := _extract(source, section[1], origin, radius, underlay)
			pieces.append([id, cut[0], cut[1], section[2]])
		if index != no: Stride.overlap(no,r,pieces,source)
		for j in range(1, roots.size()):
			if roots[j] == 0: roots[j] = roots[r.parent[j]]
		source.fix_alpha_edges()
		atlas = ImageTexture.create_from_image(source)
	if no==2 and index!=no:
		CarapaceArt.build(pieces,r)
	else: pieces.push_front([0, atlas, Vector2.ZERO, 1])
	for z in [0, 1]:
		for piece in pieces:
			if piece[3]!=z:continue
			var skin:=_surface(r,roots,piece[0],piece[1],piece[2])
			var stem:=Actions.key(no,r.bones[skin.root])
			if Actions.Sheet.DATA.has(stem):
				skin.cel=stem
				skin.views=Actions.texture(stem)
			r.skins.append(skin)
	_cache[index] = r
	return r


## Scan conversion runs once per pose library. Preserve an overlapping
## socket on the lower layer. Rotating the limb uncovers that socket,
## never the empty space behind the animal.
static func _extract(source: Image, points: Array, pivot: Vector2, radius: float, underlay: Array) -> Array:
	var polygon := PackedVector2Array()
	for i in range(0, points.size(), 2): polygon.append(Vector2(points[i], points[i+1]))
	var bounds := Rect2i(polygon[0], Vector2i.ONE)
	for p in polygon: bounds = bounds.expand(Vector2i(p))
	bounds = bounds.grow(1).intersection(Rect2i(Vector2i.ZERO, source.get_size()))
	var layer := Image.create(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	for y in range(bounds.position.y, bounds.end.y):
		var xs := PackedInt32Array()
		var a := polygon[-1]
		for b in polygon:
			if (a.y > y+.5) != (b.y > y+.5):
				var x := roundi(a.x+(y+.5-a.y)*(b.x-a.x)/(b.y-a.y))
				xs.append(clampi(x, bounds.position.x, bounds.end.x))
			a = b
		xs.sort()
		var span := sqrt(maxf(0., radius*radius - (y-pivot.y)*(y-pivot.y)))
		for j in range(0, xs.size(), 2):
			var x := xs[j]
			var end := xs[j+1]
			if end <= x: continue
			var stripe := Rect2i(x, y, end-x, 1)
			layer.blit_rect(source, stripe, stripe.position-bounds.position)
			# Props crossing the silhouette reveal ribs, cloth, or gears.
			# Map the hidden strip onto the neighbouring repeat of the
			# pattern, preserving its alpha instead of duplicating the prop.
			var covered := false
			for band in underlay:
				if y<band[0] or y>=band[1]: continue
				var under := source.get_region(Rect2i(x+band[2],y,end-x,1))
				source.blit_rect(under, Rect2i(0,0,end-x,1), stripe.position)
				covered = true
				break
			if covered: continue
			var l := clampi(roundi(pivot.x-span), x, end)
			var h := clampi(roundi(pivot.x+span), x, end)
			if l > x: source.fill_rect(Rect2i(x, y, l-x, 1), Color.TRANSPARENT)
			if end > h: source.fill_rect(Rect2i(h, y, end-h, 1), Color.TRANSPARENT)
	layer.fix_alpha_edges()
	return [ImageTexture.create_from_image(layer), Vector2(bounds.position)]


static func _surface(r: Skeleton, roots: Array, root: int, tex: Texture2D, corner: Vector2) -> SurfaceMesh:
	var skin := SurfaceMesh.new()
	skin.texture = tex
	skin.root = root
	if r.feet.has(root) and r.bones[root].ends_with("_far"): skin.tint = Color(.78,.81,.91)
	var step := 2.1 if r.feet.has(root) else STEP
	var cols := maxi(3, ceili(tex.get_width() * r.unit / step))
	var rows := maxi(3, ceili(tex.get_height() * r.unit / step))
	skin.stride = cols + 1
	var ids := PackedInt32Array()
	for j in range(1, roots.size()):
		if roots[j] == root and j != root: ids.append(j)
	for y in rows+1:
		for x in cols+1:
			var uv := Vector2(x/float(cols), y/float(rows))
			var p := (corner + uv*tex.get_size() - r.center)*r.unit
			skin.uv.append(uv)
			skin.rest.append(p)
			if r.feet.has(root): Stride.weights(r, skin, p)
			else: _weights(r, skin, ids, p)
			if not x or not y: continue
			var d := y * (cols+1) + x
			var b := d-cols-1
			skin.indices.append_array(PackedInt32Array([b-1,b,d, b-1,d,d-1]))
	return skin


## Blend adjacent bones along capsules. Distal points follow the tip,
## whereas at a joint the parent still carries some of the weight.
static func _weights(r: Skeleton, skin: SurfaceMesh, ids: PackedInt32Array, p: Vector2) -> void:
	var w := Vector3.ZERO
	var bones := Vector3i.ONE*skin.root
	for i in ids:
		var axis := r.tip[i] - r.pivot[i]
		var u := clampf(axis.dot(p-r.pivot[i])/maxf(axis.length_squared(), .0001), 0., 1.)
		var delta := p - r.pivot[i] - axis*u
		var d := delta.length_squared() / (r.radius[i]*r.radius[i])
		if d >= 2.25: continue
		var influence := (1.-smoothstep(.012, 2.25, d)) * (.38 + .62*smoothstep(0., .57, u))
		var strength := influence * influence
		if strength > w.x:
			w = Vector3(strength, w.x, w.y)
			bones = Vector3i(i, bones.x, bones.y)
		elif strength > w.y:
			w = Vector3(w.x, strength, w.y)
			bones = Vector3i(bones.x, i, bones.y)
		elif strength > w.z:
			w.z = strength
			bones.z = i
	var base := .32 * (1.-smoothstep(.0, .45, w.x+w.y))
	if w.z < base:
		w.z = base
		bones.z = skin.root
	skin.weights.append(w / (w.x+w.y+w.z))
	skin.joints.append(bones.x)
	skin.joints.append(bones.y)
	skin.joints.append(bones.z)


static func sample(no: int, t: float, q: float, hit: float, open: float, walk: float) -> Dictionary:
	if no <= 8: return Shallows.pose(no, t, q, hit, open, walk)
	return Depths.pose(no, t, q, hit, open, walk)


## A scalar rotates a joint. The expanded form is [angle, x, y, sx, sy].
## Child pivots are transformed by their parent's full pose before their
## own bend. Flattening a wing, for instance, also carries its outer fan.
static func transforms(r: Skeleton, pose: Dictionary, root := Transform2D.IDENTITY) -> Array[Transform2D]:
	var out: Array[Transform2D] = []
	for i in r.bones.size():
		var local: Variant = pose.get(r.bones[i], 0.)
		var xf: Transform2D = root if i == 0 else out[r.parent[i]]
		var at := r.pivot[i]
		out.append((xf.translated_local(at) * offset(local)).translated_local(-at))
	return out


static func offset(local: Variant) -> Transform2D:
	if local is Transform2D: return local
	if local is Array:
		var shift := Vector2(local[1] if local.size()>1 else 0., local[2] if local.size()>2 else 0.)
		var scale := Vector2(local[3] if local.size()>3 else 1., local[4] if local.size()>4 else 1.)
		return Transform2D(local[0], scale, 0., shift)
	return Transform2D(local, Vector2.ZERO)


static func deform(skin: SurfaceMesh, bones: Array[Transform2D]) -> PackedVector2Array:
	var rest := skin.rest
	var joints := skin.joints
	var weights := skin.weights
	var points := PackedVector2Array()
	points.resize(rest.size())
	for i in rest.size():
		var p := rest[i]
		var w := weights[i]
		var j := i*3
		var v := bones[joints[j]]*p*w.x
		if w.y > 0.: v += bones[joints[j+1]]*p*w.y
		if w.z > 0.: v += bones[joints[j+2]]*p*w.z
		points[i] = v
	if rest.size() < 25: return points
	# Diffuse sharp changes between neighbouring sets of influences. This
	# preserves affine motion exactly, including the outer boundary, but
	# avoids folding the skin at a moving shoulder or a trailing fin.
	var stride := skin.stride
	var smooth := points.duplicate()
	for i in points.size():
		var d := Vector2.ZERO
		var p := points[i]
		if i >= stride and i < points.size()-stride:
			d += points[i-stride]+points[i+stride]-p*2.
		if i%stride > 0 and (i+1)%stride > 0:
			d += points[i-1]+points[i+1]-p*2.
		smooth[i] = p + d*.18
	return smooth


static func submit(c: CanvasItem, tex: Texture2D, indices: PackedInt32Array, points: PackedVector2Array,
		uv: PackedVector2Array, ink: Color) -> void:
	if indices.is_empty(): return
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), indices, points,
		PackedColorArray([ink]), uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


static func spread(m: Dictionary) -> float:
	if m.get("ward", 0) == 1 or m.hp*2 > m.total: return 0.
	if m.state == "rebound": return 1. - smoothstep(.18, .84, m.timer)
	return 1.


## Hold the last anticipation pose across the lock boundary, then drive
## the stroke through impact and allow time to recover before returning.
static func cues(b, m: Dictionary) -> Dictionary:
	var q := 0.
	var hit := 0.
	var spin := 0.
	if m.state == "charge":
		q = smoothstep(0., .95, b.fraction)
	if m.state == "strike":
		var elapsed := maxf(0., m.window-m.timer)
		var u := clampf(elapsed/minf(.49, maxf(.01, m.window)), 0., 1.)
		q = 1.-smoothstep(0., .35, u)
		hit = smoothstep(.015, .31, u) * (1.-smoothstep(.31, 1., u))
	var walk := smoothstep(8., 148., absf(m.get("hunt_vx", 0.))) if m.has("hunt_form") else .38
	if m.state == "charge": walk *= 1.-q
	if m.state == "strike": walk = hit
	if m.state in ["rebound", "resonance"]: walk = 0.
	var s := {"q":q, "hit":hit, "spin":spin, "open":spread(m), "walk":walk}
	if m.has("gait"):
		s.gait = m.gait
		s.height = m.p.y
		s.x = m.p.x
	if b.no==2 and m.has("carapace") and m.state in ["charge","strike"]:
		s.carapace=m.carapace
		s.q=m.carapace.fold
		s.hit=0.
	if m.has("combo") and m.state in ["charge","strike"]:
		s.combo=m.combo
		# The route has its own contact clock. Don't fire a phantom stroke
		# when the outer state changes from approach to the first swing.
		var combo_pose=preload("res://game/world/warden_combo_pose.gd")
		var stroke:=combo_pose.transfer(m.combo.clock,combo_pose.SCORES[m.combo.style])
		s.q=stroke.x
		s.hit=stroke.y
	if m.has("crush"):s.crush=m.crush
	CastPose.cues(m,s,b.fraction)
	Reel.take(b.no,s,m)
	return s


## Solve in a centre-relative frame. This also lets defeat animations use
## the exact gait, contact points and tilt of the final live simulation tick.
static func solve(no: int, s: Dictionary, t: float, center: Vector2, face: float) -> Array[Transform2D]:
	var r:=skeleton(no,s)
	var bones:=_sample_pose(no,r,s,t,center,face)
	var amount:=Reel.Transition.weight(s)
	if amount<1.:
		var prev:=_outgoing(s)
		var start:=_sample_pose(no,r,prev,t,center,face)
		Reel.Transition.mix_pose(r,start,bones,amount)
		if Stride.supports(no) and not s.has("carapace"):
			var stage:=Reel.frame(no,s) if s.has("take") else s
			Stride.plant(no,r,bones,Reel.root(no,s,center,face,false),stage,center)
	return bones


static func _outgoing(s:Dictionary)->Dictionary:
	var source:Dictionary=s.gait.join.source
	var prev:={"gait":s.gait,"x":s.x,"height":s.height,"spin":s.spin,"walk":0.,"open":s.open,"q":0.,"hit":0.}
	if source.style!="rest":prev.take=source
	return prev


static func _sample_pose(no:int,r:Skeleton,s:Dictionary,t:float,center:Vector2,face:float)->Array[Transform2D]:
	if s.has("take"):
		var recorded:=Reel.solve(no,r,s,center,face)
		if not recorded.is_empty():return recorded
	var root := Transform2D(s.spin, Vector2(-face, 1), 0., center)
	if not s.has("gait"):
		var base:=sample(no,t,s.q,s.hit,s.open,s.walk)
		CastPose.apply(no,base,s,t)
		var still:=transforms(r,base,root)
		if no==3:Sickle.align(r,still,s,t)
		return still
	var g: Dictionary = s.gait
	var pose := sample(no,t,s.q,s.hit,s.open,0.)
	var size := Vector2(-face,1)*float(g.scale)
	var plane := Transform2D(0.,size,0.,center)
	if no==2 and s.has("carapace"):return CarapaceArt.fold_pose(r,s.carapace,plane)
	if no in [11,111]:
		plane.origin += twin_offsets(g,face)[0 if no==11 else 1]
	root = Transform2D(s.spin+float(g.angle), size, 0., plane.origin)
	Stride.animate(no,pose,s,t)
	CastPose.apply(no,pose,s,t)
	if s.has("crush"):preload("res://game/world/warden_fracture_pose.gd").apply(no,pose,s)
	if s.has("combo"):preload("res://game/world/warden_combo_pose.gd").apply(no,pose,s,t)
	var bones := transforms(r,pose,root)
	if no==16:
		# Keep the dial circular while its independent pendulum swings.
		var pivot:int=r.bones.find("housing")
		var housing:=bones[pivot]
		var axle:=housing*r.pivot[pivot]
		var body:=Transform2D(housing.x.angle(),Vector2(1.,signf(housing.determinant())),0.,axle)
		body=body.translated_local(-r.pivot[pivot])
		for id in ["body","housing","sun","moon","banner_l","banner_r"]:
			bones[r.bones.find(id)]=body
		var pin:int=r.bones.find("swing")
		var delta:=body*r.pivot[pin]-bones[pin]*r.pivot[pin]
		bones[pin]=bones[pin].translated(delta)
		var gem:int=r.bones.find("ruby")
		bones[gem]=bones[gem].translated(delta)
	if no==3 and s.has("crush"):
		preload("res://game/world/warden_fracture_pose.gd").align_blades(r,bones,s,center)
	if no==3:Sickle.align(r,bones,s,t,center)
	if no==2:
		# The shell is also the socket for the hip chains. Both the
		# original frame and a terrain replant must start at this axle.
		var cap:=r.bones.find("shell")
		bones[cap]=bones[cap].translated_local(CarapaceArt.SADDLE)
		bones[0]=bones[cap]
	if Stride.supports(no):
		Stride.plant(no,r,bones,plane,s,center)
	return bones


static func paint(c: CanvasItem, beast, center: Vector2, t: float, s: Dictionary, ink: Color) -> Array[Transform2D]:
	var bones: Array[Transform2D] = []
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var gait_scale: float = float(s.get("gait", {}).get("scale", 1.0))
	var q: float = clampf(float(s.get("q", 0.0)), 0.0, 1.0)
	var strike_a: float = float(s.get("hit", 0.0))
	var walk_a: float = float(s.get("walk", 0.0))
	var hit_u: float = clampf((ink.r - 1.0) * 1.4, 0.0, 1.0) if ink.r > 1.15 else 0.0
	var act := "idle"
	if strike_a > 0.12:
		act = "attack"
	elif q > 0.02:
		act = "windup"
	elif walk_a > 0.15:
		act = "move"
	var facing: int = -1 if beast.face < 0.0 else 1
	for no in group(beast.no):
		var r := skeleton(no, s)
		bones = solve(no, s, t, center, beast.face)
		if no == 2 and CarapaceArt.sealed(s):
			CarapaceArt.turn(c, s.carapace, center, ink)
			continue
		var draw_center := center
		if no in [11, 111] and s.has("gait"):
			draw_center += twin_offsets(s.gait, beast.face)[0 if no == 11 else 1]
		var sole_off := clampf((r.size.y - r.center.y * r.unit) * gait_scale, 38.0, 62.0)
		var foot_pos := draw_center + Vector2(0.0, sole_off)
		var base_h := 108.0 if no == 111 else (114.0 if no == 11 else 124.0)
		var boss_h := clampf(base_h * gait_scale, 105.0, 135.0)
		var boss_tint := Color.WHITE if hit_u > 0.01 else ink
		if no == 111:
			boss_tint = boss_tint * Color(0.84, 0.78, 1.0, 0.92)
		MonsterLive2D.draw_monster(c, "boss", foot_pos, boss_h, facing, act, t, float(no) * 0.73, q, hit_u, boss_tint, false)
	return bones


static func paint_layers(c:CanvasItem,no:int,r:Skeleton,bones:Array[Transform2D],s:Dictionary,t:float,ink:Color)->void:
	var amount:=Reel.Transition.weight(s)
	var now:=t
	if s.has("take"):
		var id:=Reel.index_of(no,s)
		if id.x>=0:
			t=Reel.clock(s.take.style,id.y)
			s=Reel.frame(no,s)
	if amount<1.:
		# Carry the viewing angle of the painted depth planes through
		# the same pose transition as the physical pivots.
		var prev:=_outgoing(s)
		if prev.has("take"):
			var past:=Reel.index_of(no,prev)
			if past.x>=0:
				now=Reel.clock(prev.take.style,past.y)
				prev=Reel.frame(no,prev)
		s=s.duplicate()
		s.outgoing={"pose":prev,"time":now,"weight":amount}
	if no==15 and not r.feet.is_empty():Actions.kiln_link(c,r,bones,ink)
	if no==3:Sickle.draw(c,r,bones,s,t,ink,false)
	for skin in r.skins:
		if no==3 and Sickle.replaced(r,skin.root):continue
		if skin.views:
			Actions.paint(c,no,r,skin,bones,s,t,ink*skin.tint)
		else:
			submit(c,skin.texture,skin.indices,deform(skin,bones),skin.uv,ink*skin.tint)
	if no==3:Sickle.draw(c,r,bones,s,t,ink,true)
