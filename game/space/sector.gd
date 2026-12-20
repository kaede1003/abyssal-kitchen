extends Control
## The astronomical layer lives in world space. All the HUD is independent
## of zoom. A single system clock keeps the ship, labels and satellites aligned.
const Nav = preload("res://game/core/navigation.gd")
const Planet = preload("res://game/space/pixel_planet.gd")
const Cosmos = preload("res://game/space/cosmos.gd")
const CENTER:=Vector2(716,407)
const MIN_ZOOM:=.8
const MAX_ZOOM:=2.35
var zoom:=1.0
var offset:=Vector2.ZERO
var worlds: Array=[]
var sun
var moons: Array=[]
var star_key:=0
var highlighted: int=-1

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	build()

func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	worlds.clear()
	moons.clear()
	var s:=Game.s
	star_key=s.solar.id
	sun=Planet.new(4,star_key,56)
	add_child(sun)
	for i in Nav.ORBITS:
		var d:Dictionary=s.routes[i]
		var body:=Planet.new(d.biome,d.seed_id,Nav.RADII[i],d.ring)
		body.mat.set_shader_parameter("variant",[1,0,0,2,2][i])
		worlds.append(body)
		add_child(body)
		for j in d.moon:
			var moon:=Planet.new(3,d.seed_id+101+j*843,8.0-j*2)
			moons.append([i,j,moon])
			add_child(moon)
	tick()

func tick() -> void:
	if Game.s.solar.id!=star_key:
		reset_camera()
		build()
		return
	var clock:float=Game.s.solar.time
	var t:float=clock if Game.settings.motion else 1.0
	sun.point(CENTER+offset,t,Vector2.ONE,zoom)
	for i in range(worlds.size()):
		var c:=planet(i)
		worlds[i].point(c,t,c.direction_to(CENTER+offset),zoom)
		worlds[i].z_index=2 if highlighted==i else 0
	for m in moons:
		var a:float=clock*(.68+m[1]*.31)+1.76*m[0]+m[1]*PI
		var r:float=Nav.RADII[m[0]]+19.+m[1]*11.
		var pos:=planet(m[0])+Vector2(cos(a)*r,sin(a)*r*.64).rotated(.26)*zoom
		m[2].point(pos,t*.7,pos.direction_to(CENTER+offset),zoom)
		m[2].z_index=3 if sin(a)>0.0 else -1
	queue_redraw()

func reset_camera() -> void:
	offset=Vector2.ZERO
	zoom=1.0

func project(p: Vector2) -> Vector2:
	return p*zoom+CENTER+offset

func planet(i: int, dt: float=0.0) -> Vector2:
	return project(Nav.position(Game.s,i,dt))

func magnify(k: float, p: Vector2) -> void:
	var prev:=zoom
	zoom=clampf(zoom*k,MIN_ZOOM,MAX_ZOOM)
	offset=p-CENTER-(p-CENTER-offset)*(zoom/prev)
	move(Vector2.ZERO)

func move(by: Vector2) -> void:
	var max_offset:=Vector2(446,243)*maxf(.33,zoom-.45)*1.32
	offset=(offset+by).clamp(-max_offset,max_offset)
	tick()

# Cache all angles in the unprojected orbital plane. A single native
# transform then applies phase, ellipse, inclination and camera each frame.
static var _belt:=PackedVector2Array()
static var _dust_tint:=PackedColorArray()
static var _circle:=PackedVector2Array()


static func _layout()->void:
	if not _belt.is_empty():return
	for i in 840:
		var r:=323.0+sin(i*84.0)*9+cos(i*17.1)*4
		# from_angle narrows its argument before taking sin/cos. Keep
		# the original double precision for large asteroid phases.
		var angle:=i*2.39996
		_belt.append(Vector2(cos(angle),sin(angle))*r)
		_dust_tint.append(Color(.68,.80,.87,.32+sin(i*.669)*.16))
	for k in 181:_circle.append(Vector2.from_angle(-TAU*k/180.0))


static func _orbit(phase:float,radius:float,center:Vector2)->Transform2D:
	var projected:=Transform2D(-.095,Vector2(radius,radius*.448),0.0,center)
	return projected*Transform2D(fposmod(phase,TAU),Vector2.ZERO)


func _draw() -> void:
	var s:=Game.s
	var center:=CENTER+offset
	Cosmos.stars(self,(s.solar.time*.24 if Game.settings.motion else 0.0))
	_layout()
	var rocks:=_orbit(s.solar.time*.081,zoom,center)*_belt
	var large:=Vector2.ONE*maxf(1,floorf(zoom*3))
	var small:=Vector2.ONE*maxf(1,floorf(zoom*1.75))
	for i in rocks.size():
		draw_rect(Rect2(rocks[i],large if i%21==0 else small),_dust_tint[i])
	# Extended coronal glow with smooth radial halo and tapered diffraction flares.
	var halo := Cosmos._glow()
	var outer := 196.0 * zoom
	var inner := 112.0 * zoom
	draw_texture_rect(halo, Rect2(center - Vector2(outer, outer), Vector2(outer * 2.0, outer * 2.0)), false, Color(1.0, 0.45, 0.14, 0.42))
	draw_texture_rect(halo, Rect2(center - Vector2(inner, inner), Vector2(inner * 2.0, inner * 2.0)), false, Color(1.0, 0.78, 0.34, 0.56))
	var ray_x := 228.0 * zoom
	var ray_y := 130.0 * zoom
	draw_colored_polygon(PackedVector2Array([center - Vector2(ray_x, 0), center + Vector2(0, -3.2 * zoom), center + Vector2(ray_x, 0), center + Vector2(0, 3.2 * zoom)]), Color(1.0, 0.74, 0.30, 0.24))
	draw_colored_polygon(PackedVector2Array([center - Vector2(0, ray_y), center + Vector2(2.6 * zoom, 0), center + Vector2(0, ray_y), center + Vector2(-2.6 * zoom, 0)]), Color(1.0, 0.78, 0.36, 0.16))
	for i in range(Nav.ORBITS):
		var a:float=s.routes[i].phase_mrad*.001+s.solar.time*TAU/Nav.PERIODS[i]
		var track:=_orbit(a,Nav.AXES[i]*zoom,center)*_circle
		var active:=highlighted==i
		draw_polyline(track,Color("b4e4f876") if active else Color("93bbda47"),1.5 if active else 1.0,true)
		for k in range(17):
			var c:=Color("78dff5") if not active else Color("ffd995")
			c.a=(1.-k/17.0)*.56
			draw_line(track[k],track[k+1],c,1.9,true)
		for k in range(0,180,15):
			draw_circle(track[k],1.7 if active else 1.2,Color("c1e8f586"))
