extends RefCounted
## Optional story rescues. Board the passenger only after a living return.
const Loom=preload("res://game/world/trench_loom.gd")
const RELAY_HINT:="接回前三位船员。循脉冲凿开两翼，在中继器旁转身面朝救生舱接线，再回舱。"
var loom:Loom
const Cast=preload("res://game/art/cast.gd")
const PORTS:=[0,2,9,23]
const X:=[80,-60,80,-60]
const Y:=[40,80,126,181]
const IDS:=["doctor","engineer","lookout","captain"]
const NAMES:=["船医 · 蓝铃","轮机师 · 闪豆","瞭望员 · 西砂","领航员 · 白尾"]
const FACES:=["jelly","robot","mole","pilot"]
const COLORS:=[Color("82eed2"),Color("f5c879"),Color("f69c80"),Color("a6beff")]
const TITLES:=["一口气","逆向点火","盲区","最后的领航员"]
const HOW:=[
	"舱内快没氧了。接通后再互动一次，分出 35 秒氧气。留够返程余量。",
	"从舱口喷气上升两米，再松开喷气向下穿回舱口，带动涡轮。",
	"清空舱口上方四米井道。站在舱口，朝上开火，击碎两颗红色干扰器。",
	"接回前三位船员。在舱口左上和右上接通两座中继器，最后回舱。"]
const PERKS:=[
	"每次下潜氧气不足 25 秒时，补给 35 秒。",
	"每次下潜首次耗尽喷气时，恢复半箱推进剂。",
	"每次下潜首次耐久低于三成时，修复两成耐久。",
	"开启「全员返航」结局。"]
const NOTES:=["听见你的餐勺敲舱门了。三短一长，对吧？","动力恢复了，给船医的热汤也热好了。","最后一条航迹在落星口。别让船长一个人留在那里。","全员到齐。现在把今晚的菜单递给我吧。"]
var index:=-1
var anchor:=Vector2.ZERO
var aboard:Dictionary={}
var spent:=0
var phase:=0
var next_shot:=0.0
var lifted:=false
var returning:=false


static func manifest(s:Dictionary)->Array:
	if not s.world.get("journey",false) or not s.world.get("atlas",{}).get("required",false):return []
	var rows:=[]
	for i in 4:
		var hint:String=RELAY_HINT if i==3 and s.world.atlas.get("crosscut",false) else HOW[i]
		rows.append({"title":TITLES[i],"name":NAMES[i],"y":Y[i],"x":X[i],"hint":hint,"done":s.get("crew",{}).has(IDS[i]),"perk":PERKS[i],"port":PORTS[i]})
	return rows


static func full(s:Dictionary)->bool:
	return s.get("crew",{}).has_all(IDS)


static func valid(s:Dictionary)->bool:
	var crew:Variant=s.get("crew",{})
	if not crew is Dictionary:return false
	for id in crew:
		if not id in IDS or not crew[id] is int or crew[id]<1:return false
	if crew.has("captain") and not full(s):return false
	var save:Variant=s.dive.get("lifeboat",{})
	if not save is Dictionary:return false
	if save.is_empty():return true
	for key in ["spent","phase"]:
		if not save.get(key) is int or save[key]<0:return false
	if not (save.get("next",0) is int or save.get("next") is float):return false
	if save.spent>=8 or not save.get("rising") is bool or not save.get("return") is bool:return false
	if save.has("loom") and (not Loom.valid(save.loom) or save.phase==0 or s.world.get("district",-1)!=PORTS[3]):return false
	if save.phase==0:return not save["return"] and not save.rising
	var i:=PORTS.find(s.world.get("district",-1))
	if i<0 or not s.world.get("atlas",{}).get("required",false) or s.phase!="dive":return false
	if crew.has(IDS[i]) or (i==3 and crew.size()!=3):return false
	if save.rising and i!=1:return false
	if save["return"]:return save.phase==[1,1,3,3][i] and (i!=1 or save.rising)
	return save.phase<=[1,1,2,3][i]


func setup(d,save:Dictionary)->void:
	aboard=Game.s.get("crew",{})
	spent=int(save.get("spent",0))
	index=-1
	phase=0
	lifted=false
	returning=false
	next_shot=0.0
	loom=null
	if not Game.s.world.get("journey",false) or not Game.s.world.get("atlas",{}).get("required",false):return
	index=PORTS.find(Game.s.world.district)
	if index<0 or aboard.has(IDS[index]):
		index=-1
		return
	anchor=d.center_of(Vector2i(X[index],Y[index]))
	var saved_phase:=clampi(int(save.get("phase",0)),0,3)
	var saved_lifted:=bool(save.get("rising",false))
	var saved_returning:=bool(save.get("return",false))
	var max_phase:int=[1,1,3,3][index] if saved_returning else [1,1,2,3][index]
	if saved_phase>max_phase or (saved_returning and saved_phase!=[1,1,3,3][index]) or (saved_lifted and index!=1) or (saved_phase==0 and (saved_returning or saved_lifted)):
		phase=0
		lifted=false
		returning=false
		next_shot=0.0
	else:
		phase=saved_phase
		lifted=saved_lifted
		returning=saved_returning
		next_shot=clampf(float(save.get("next",0.0)),0.0,0.6)
	if index==3 and Game.s.world.atlas.get("crosscut",false) and (not phase or save.has("loom")):
		loom=Loom.new(d,anchor,save.get("loom",[]))
		if loom.layout.is_empty():loom=null


func packed()->Dictionary:
	var data:={"phase":phase,"spent":spent,"rising":lifted,"return":returning,"next":next_shot}
	if loom and phase:data.loom=loom.layout.duplicate()
	return data


func land(game,dead:bool)->void:
	if not returning or index<0 or dead or phase!=[1,1,3,3][index]:return
	if index==3 and not game.s.get("crew",{}).has_all(["doctor","engineer","lookout"]):return
	if game.s.world.get("district",-1)!=PORTS[index]:return
	game.s.get_or_add("crew",{})[IDS[index]]=game.s.total_days
	game.log_line(NAMES[index]+" · "+NOTES[index])
	game.notice(NAMES[index]+"登船")


func rail(d,drop:float)->float:
	if not loom or not phase:return drop
	return loom.rail(d,drop)


func marker()->Vector2:
	if loom and phase in [1,2]:return loom.stop(loom.layout[0]*(1 if phase==1 else -1))
	if index==3:
		if phase==1:return anchor+Vector2(-40,-40)
		if phase==2:return anchor+Vector2(40,-60)
	if index==2 and phase in [1,2]:return anchor+Vector2.UP*(40*phase)
	return anchor


func _seen(d,at:Vector2)->bool:
	var cell:Vector2i=d.tile_at(at)
	if d.cave.solid(cell.x,cell.y) or not d.surveyed(cell):return false
	var k:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return k>=0 and k<d.sight.visible.size() and d.sight.visible[k]!=0


func _inward()->int:
	return int(signf(anchor.x-marker().x))


func signal_view(d)->Dictionary:
	if not loom or not phase:return {}
	if returning:return loom.repeater(d,anchor,"done",false)
	var at:=marker()
	var close:bool=d.actor.distance_to(at)<=26 and _seen(d,at) and d.fauna._visible(d.actor,at)
	var lamps:=loom.repeater(d,at,"return" if phase==3 else "relay",close)
	if close and phase<3 and d.facing!=_inward():
		lamps.use=false
		lamps.aim=Vector2i(_inward(),0)
	return lamps


func _stage()->String:
	if returning:return "护送中  ·  安全返航即可登船"
	if phase==0:return "接通救生舱"
	if loom:
		if phase==3:return "两翼已接通  ·  返回救生舱"
		var side:="西翼" if marker().x<anchor.x else "东翼"
		return side+"中继  ·  转身朝舱接线，按下穿过磁轨"
	match index:
		0:return "再次接通  ·  转移 35 秒氧气"
		1:return "向下穿过涡轮" if lifted else "喷气升高两米"
		2:return "在舱口朝上射击"
		_:return ["","左二格，上二格","右二格，上三格","回到救生舱"][mini(phase,3)]


func tip(d,p:Vector2)->String:
	if index<0 or returning:return ""
	for at:Vector2 in [anchor,marker()]:
		if at.distance_to(p)<16 and _seen(d,at):
			return NAMES[index]+"  ·  E  "+_stage()+"\n"+(RELAY_HINT if loom else HOW[index])
	return ""


func use(d,pointer:=Vector2.INF)->bool:
	if index<0 or returning or d.hp<=0 or d.recovering:return false
	var aim:=marker() if index==3 else anchor
	if pointer.is_finite() and pointer.distance_to(aim)>15:return false
	if d.actor.distance_to(aim)>26 or not _seen(d,aim) or not d.fauna._visible(d.actor,aim):return false
	if phase==0:
		if index==3 and aboard.size()<3:
			d.hint("需要船医、轮机师和瞭望员的支援",2.3)
			return true
		phase=1
		d.view.ring(anchor,COLORS[index],32,.36)
		Sound.fx("seal")
	elif index==0:
		if d.oxygen<=45:
			d.hint("还需保留十秒余氧  ·  先补氧",2.3)
			return true
		d.oxygen-=35
		_rescue(d)
	elif index==3:
		if loom and phase<3 and d.facing!=_inward():
			d.hint("转身面朝救生舱  ·  接通回路",1.8)
			return true
		if phase==3:_rescue(d)
		else:
			phase+=1
			if "current" in d and d.current.prepared:
				d.oxygen=minf(d.air_max,d.oxygen+15.)
				d.view.ring(aim,Color("76faff"),30.,.5)
			Sound.fx("bell")
			d.view.burst(aim,COLORS[index],12,32)
	if not returning:
		if index==2 and phase in [1,2] and not d.fauna._visible(d.actor,marker()):
			d.hint("先凿通舱口上方井道，再在舱口朝上射击",2.6)
		else:
			d.hint(_stage(),2.6)
	return true


func _rescue(d)->void:
	returning=true
	d.hint(NAMES[index]+"  ·  请平安返航",3)
	d.view.burst(anchor,COLORS[index],23,45)
	d.view.ring(anchor,COLORS[index],58,.6)
	Sound.fx("win")


func tick(d,dt:float)->void:
	if d.hp<=0 or d.recovering:return
	if aboard.has("doctor") and not (spent&1) and d.oxygen>0 and d.oxygen<25:
		spent|=1
		d.oxygen=minf(d.air_max,d.oxygen+35)
		d.hud.float_text(d.actor,"蓝铃 · 补氧",COLORS[0])
	if aboard.has("engineer") and not (spent&2) and d.jet_fuel<=.001:
		spent|=2
		d.jet_fuel=d.JET_CAPACITY*.5
		d.hud.float_text(d.actor,"闪豆 · 回充",COLORS[1])
	if aboard.has("lookout") and not (spent&4) and d.hp<d.hp_max*.30:
		spent|=4
		d.hp+=.20*d.hp_max
		d.hud.float_text(d.actor,"西砂 · 抢修",COLORS[2])
	if not phase or returning:return
	var delta:Vector2=d.actor-anchor
	if index==1:
		if d.suspended and absf(delta.x)<=25 and delta.y< -36:lifted=true
		if lifted and absf(delta.x)<=19 and absf(delta.y)<14 and d.vel.y>22:_rescue(d)
	elif index==2:
		next_shot=maxf(0,next_shot-dt)


# Freeze the direction on an actual paid discharge. Aim changes during
# cooldown and lingering muzzle flashes cannot trigger a second hit.
func on_shot(d,direction:Vector2)->void:
	if index!=2 or returning or phase not in [1,2] or next_shot>0:return
	if d.actor.distance_to(anchor)>26:return
	var p:=marker()
	if not _seen(d,p) or not d.fauna._visible(d.actor,p):return
	if direction.dot(d.actor.direction_to(p))<.975:return
	next_shot=.33
	d.view.burst(p,COLORS[index],15,30)
	Sound.fx("break")
	phase+=1
	if phase==3:_rescue(d)


const TEX_POD_BACK := "res://game/art/v37/props/lifeboat_pod_back.png"
const TEX_POD_GLASS := "res://game/art/v37/props/lifeboat_pod_glass.png"
const TEX_BEACON := "res://game/art/v37/props/lifeboat_beacon.png"
const TEX_CHEVRON := "res://game/art/v37/props/lifeboat_chevron.png"
const TEX_SOFT_GLOW := "res://game/art/v23/vfx/soft_glow.png"
const TEX_LOOT_GLOW := "res://game/art/v23/vfx/vfx_loot_orb_glow.png"
const TEX_SHOCK_RING := "res://game/art/v23/vfx/vfx_shockwave_ring.png"
const TEX_STARBURST := "res://game/art/v23/vfx/vfx_impact_starburst.png"
const TEX_JAMMER_NODE := "res://game/art/v23/vfx/boss_reactor_node_lit.png"
const TEX_BEAM_SEG := "res://game/art/v23/mechanisms/s3_beam_seg.png"
static var _tex_cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var loaded: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path + ".import")):
		var res = load(path)
		if res is Texture2D:
			loaded = res
	if loaded == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_tex_cache[path] = loaded
	return loaded


static func _draw_tex(c: CanvasItem, path: String, center: Vector2, height: float, tint := Color.WHITE, rot := 0.0, base_anchor := false) -> void:
	var tex := _tex(path)
	if tex == null or height <= 0.1 or tint.a <= 0.005:
		return
	var w := height * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var top_y := -height if base_anchor else -height * 0.5
	if absf(rot) <= 0.001:
		c.draw_texture_rect(tex, Rect2(center.x - w * 0.5, center.y + top_y, w, height), false, tint)
	else:
		c.draw_set_transform(center, rot, Vector2.ONE)
		c.draw_texture_rect(tex, Rect2(-w * 0.5, top_y, w, height), false, tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_beam(c: CanvasItem, a: Vector2, b: Vector2, thickness: float, tint: Color) -> void:
	var tex := _tex(TEX_BEAM_SEG)
	if tex == null or tint.a <= 0.005:
		return
	var delta := b - a
	var dist := delta.length()
	var sz := tex.get_size()
	if dist < 1.0 or sz.x <= 0.0 or sz.y <= 0.0:
		return
	var mid := (a + b) * 0.5
	c.draw_set_transform_matrix(Transform2D(delta.angle(), Vector2(dist / sz.x, thickness / sz.y), 0.0, mid))
	c.draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if index<0:return
	var p:Vector2=(anchor-cam).round()
	var tint:Color=COLORS[index]
	var pulse := 0.5 + 0.5 * sin(t * 3.4)
	if loom and phase:
		loom.deck(d,c,cam,t,tint)
		loom.pointer(c,d.actor-cam,t,signal_view(d),tint)
		for j in 2:
			var head:=loom.stop(loom.layout[0]*(1 if j==0 else -1))
			if not _seen(d,head):continue
			var pos:=(head-cam).round()
			var live:=phase>j+1
			var lamp:=Color("62ffe1") if live else Color("ffb46a")
			var base_pt := pos + Vector2(0.0, 10.5)
			var orb_pt := pos + Vector2(0.0, -10.5)
			_draw_tex(c, TEX_SOFT_GLOW, orb_pt, 30.0 + 4.0 * pulse, Color(lamp.r, lamp.g, lamp.b, 0.24 + 0.10 * pulse))
			_draw_tex(c, TEX_BEACON, base_pt, 26.0, Color.WHITE if live else Color("fff0dc"), 0.0, true)
			_draw_tex(c, TEX_LOOT_GLOW, orb_pt, 12.0 + 3.5 * pulse, Color(lamp.r, lamp.g, lamp.b, 0.85))
			for wave in 2:
				var u := fposmod(t * 0.85 + float(wave) * 0.5, 1.0)
				var wave_a := sin(u * PI) * (0.62 if live else 0.44)
				_draw_tex(c, TEX_SHOCK_RING, orb_pt, 8.0 + u * 18.0, Color(lamp.r, lamp.g, lamp.b, wave_a), t * (1.2 if wave == 0 else -1.0))
	elif not Rect2(-72,-72,624,414).has_point(p):return
	if _seen(d,anchor):
		var pod_bottom := p + Vector2(0.0, 12.0)
		var pod_h := 46.0
		var chamber_mid := p + Vector2(0.0, -8.5)
		# Soft ambient cryo-field halo behind the commercial stasis pod
		_draw_tex(c, TEX_SOFT_GLOW, chamber_mid, 64.0 + 6.0 * pulse, Color(tint.r, tint.g, tint.b, 0.18 + 0.06 * pulse))
		_draw_tex(c, TEX_LOOT_GLOW, chamber_mid, 28.0, Color(tint.r, tint.g, tint.b, 0.20 + 0.06 * pulse))
		# Layer 1: riveted brass-and-slate cryo-stasis pod backing chamber
		_draw_tex(c, TEX_POD_BACK, pod_bottom, pod_h, Color.WHITE, 0.0, true)
		# Layer 2: rescued traveler standing cleanly inside the illuminated chamber
		if not returning:
			var hover_y := sin(t * 3.0) * 1.1 if FACES[index] == "jelly" else 0.0
			Cast.guest(c, p + Vector2(0.0, 4.5 + hover_y), t, FACES[index], 1, "idle", 0.76)
		# Layer 3: translucent curved frosted armored glass dome + brass clamp latches + status LEDs
		_draw_tex(c, TEX_POD_GLASS, pod_bottom, pod_h, Color.WHITE, 0.0, true)
		# Subtle status LED glow shimmer on the bottom control console
		_draw_tex(c, TEX_LOOT_GLOW, p + Vector2(-2.0, 4.5), 7.0 + 1.5 * pulse, Color(tint.r, tint.g, tint.b, 0.55 + 0.25 * pulse))
		# Floating commercial holographic rescue chevron above the pod
		if not returning:
			var chev_pos := p + Vector2(0.0, -40.0 + sin(t * 3.8) * 2.2)
			_draw_tex(c, TEX_LOOT_GLOW, chev_pos, 18.0 + 3.0 * pulse, Color(tint.r, tint.g, tint.b, 0.34 + 0.14 * pulse))
			_draw_tex(c, TEX_CHEVRON, chev_pos, 13.5, tint.lerp(Color.WHITE, 0.55))
	if not phase or returning:return
	var q:=marker()
	if index==1 and not lifted:q+=Vector2.UP*40
	if not _seen(d,q):return
	var r:=q-cam
	var at_pod := q.distance_to(anchor) < 4.0
	var ring_sz := (44.0 if at_pod else 23.0) + 2.5 * sin(3.0 * t)
	var ring_center := (p + Vector2(0.0, -8.5)) if at_pod else r
	var ring_alpha := 0.48 if at_pod else 0.85
	_draw_tex(c, TEX_SOFT_GLOW, ring_center, 46.0 if at_pod else 32.0, Color(tint.r, tint.g, tint.b, (0.14 if at_pod else 0.22) + 0.06 * pulse))
	_draw_tex(c, TEX_SHOCK_RING, ring_center, ring_sz, Color(tint.r, tint.g, tint.b, ring_alpha), t * 1.45)
	if not at_pod:
		_draw_tex(c, TEX_SHOCK_RING, r, ring_sz * 0.68, Color(1.0, 0.97, 0.88, 0.60), -t * 2.05)
	if index==2:
		_draw_tex(c, TEX_LOOT_GLOW, r, 22.0, Color("ff5c54", 0.48 + 0.18 * pulse))
		_draw_tex(c, TEX_JAMMER_NODE, r, 15.0, Color("ff7868"), t * 1.2)
		_draw_tex(c, TEX_STARBURST, r, 11.0 + 3.0 * pulse, Color("ffe29c", 0.72), -t * 2.4)
	elif index==3 and d.fauna._visible(d.actor,q):
		_draw_beam(c, d.actor - cam, r, 5.5, Color(tint.r, tint.g, tint.b, 0.45 + 0.15 * pulse))
		_draw_beam(c, d.actor - cam, r, 2.2, Color(1.0, 0.98, 0.90, 0.58))

