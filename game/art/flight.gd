extends Node2D
## Shared animation timeline for orbit-to-surface and surface-to-orbit.
## 'at' is local timeline time and can be scrubbed for the ship gallery.
const Vista = preload("res://game/art/vista.gd")
const DURATION := 5.6
var site: Dictionary
var depart := false
var damaged := false
var at := 0.0
var sound := true
var embedded := false

func setup(ground: Dictionary, outgoing: bool, broken: bool=false) -> void:
	site=ground.duplicate()
	depart=outgoing
	damaged=broken
	at=0
	scale=Vector2(3,3)
	queue_redraw()

func advance(dt: float) -> void:
	var last:=at
	at+=dt
	if sound:
		var keys := [[0.4,"servo"],[1.8,"seal"],[2.33,"thruster"],[3.2,"launch"]] if depart else [[0.22,"thruster"],[1.72 if damaged else 2.22,"landing"],[2.53,"servo"],[3.9,"open"]]
		for cue in keys:
			if last<cue[0] and at>=cue[0]:
				Sound.fx(cue[1])
	queue_redraw()

func caption() -> String:
	if depart:
		if at<1.0: return "客船离港，收回接驳平台"
		if at<2.6: return "客舱已封闭，切换飞行姿态"
		if at<3.7: return "起落架收起，主引擎点火"
		return "目标锁定，驶向星海"
	if at<1.55: return "打开减速喷口"
	if at<2.65: return "接地，锁定起落架"
	if at<3.6: return "展开餐厅，接通照明"
	return "餐厅准备开张"

func cover()->float:
	if depart:return smoothstep(4.75,5.4,at)
	return 1.-smoothstep(0.,.49,at) if damaged else 1.-smoothstep(.23,.96,at)


func altitude()->float:
	if depart:
		var boost:=clampf((at-3.27)/1.35,0.,1.)
		return 43.*smoothstep(2.28,3.32,at)+219.*boost*boost
	if damaged:return 132.*(1.-smoothstep(0.,2.17,at))
	return (65.+2.6*sin(at*8.))*(1.-smoothstep(1.30,2.22,at))


func _draw() -> void:
	if site.is_empty(): return
	var u:=clampf(at,0.0,DURATION)
	var pos:=Vector2(240,206)
	var deploy:=1.0
	var thrust:=0.0
	var pan:float=site.pan
	var dust:=0.0
	if depart:
		deploy=1.0-.77*smoothstep(.39,2.18,u)-.23*smoothstep(2.65,3.45,u)
		pos.y-=altitude()
		pos.x+=smoothstep(2.34,4.62,u)*19.
		thrust=smoothstep(2.02,2.62,u)
		dust=thrust*(1.0-smoothstep(2.88,3.95,u))
	else:
		# The broken ship belongs to the original crash comic. A repaired
		# craft instead waits above its pad before beginning the descent.
		if damaged:
			var drop:=1.0-smoothstep(0.0,2.17,u)
			pos.x-=drop*250.
			pan-=drop*110.
		else:
			pos.x-=4.*(1.-smoothstep(1.18,2.21,u))
		pos.y-=altitude()
		pos.y+=sin(u*13)*clampf(1.0-absf(u-2.2)*3.0,0,1)*2.6
		deploy=.23*smoothstep(1.05,2.05,u)+.77*smoothstep(2.43,4.30,u)
		thrust=(1.0-smoothstep(2.06,2.45,u))*(.51+.42*smoothstep(.5,1.96,u))
		dust=smoothstep(1.37,2.01,u)*(1.0-smoothstep(2.30,3.26,u))
	pos=pos.snapped(Vector2.ONE/3.)
	Vista.land(self,u,site.biome,pan,site.dusk,site.seed_id)
	var w:=maxf(0,79-(206-pos.y)*.5)
	draw_rect(Rect2(pos.x-w,205,w*2,3),Color("14172b70"))
	Vista.lander(self,pos,u,1,site.hangar,site.stove,deploy,thrust,damaged and u<2.5,site.biome,site.seats)
	if dust>0:
		for i in 48:
			var f:=fposmod(u*1.5+i*.323,1.0)
			var x:=pos.x+(1.0 if i%2 else -1.0)*(36+f*(79+i%26))
			var y:=205-f*f*(i%13)
			var c:=Color("ffd29e") if i%3 else Color("a9826e")
			c.a=(1.0-f)*dust*.94
			draw_rect(Rect2(roundf(x),roundf(y),3+i%6,1+i%3),c)
	# The hull clears the horizon before the cut to orbit.
	var fade:=cover()
	if fade>0 and not embedded:
		draw_rect(Rect2(0,0,480,270),Color(0.03,.06,.12,fade))
