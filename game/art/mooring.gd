extends RefCounted
## Two distinct timelines share the same 180 replay ticks. During the
## story only a field worker travels, the ship and coastline stay fixed.
const DURATION:=3.0
const CUT:=1.50
const FOOTSTEPS:=[[.38,"step"],[.61,"step"],[.84,"step"],[1.07,"step"],[1.30,"step"],[1.53,"step"],[1.76,"step"],[1.99,"step"],[2.22,"step"],[2.45,"step"],[2.68,"servo"]]
const ROVER:=[[.29,"servo"],[.57,"hiss"],[2.41,"hiss"],[2.7,"servo"]]
const LIFT_CUES:=[[.32,"seal"],[.42,"thruster"],[.82,"whoosh"],[1.73,"thruster"],[2.47,"landing"],[2.56,"servo"]]

var grounded:bool
var source:int
var target:int
var origin:int
var destination:int
var direction:int
var time:=0.
var pan:=0.
var opacity:=0.
var hud:=1.
var lift:=0.
var drift:=0.
var deploy:=1.
var thrust:=0.
var distance_ratio:=0.
var moving:=0.
var dust:=0.


func _init(ground:bool,from_seed:int,from_site:int,to_seed:int,to_site:int,dir:int)->void:
	grounded=ground
	source=from_seed
	origin=from_site
	target=to_seed
	destination=to_site
	direction=dir
	pan=0. if grounded else origin*20.


func advance(dt:float)->void:
	var before:=time
	time=minf(DURATION,time+dt)
	var cues:=LIFT_CUES if not grounded else (ROVER if long_route() else FOOTSTEPS)
	for cue in cues:
		if before<cue[0] and time>=cue[0]:Sound.fx(cue[1],direction*.18)
	if grounded:_walk()
	else:_launch()


func long_route()->bool:
	return source!=target or absi(destination-origin)>20 or maxi(absi(destination),absi(origin))>20


func _walk()->void:
	# Ramp speed up and down without sliding the runner's feet at the ends.
	var u:=clampf((time-.23)/2.41,0.,1.)
	var edge:=minf(u,1.-u)
	moving=smoothstep(0.,.14,edge)
	var start:=edge*edge/(2.*.14) if edge<.14 else edge-.07
	distance_ratio=start/.86 if u<.5 else 1.-start/.86


func _launch()->void:
	# Clear even the longest exhaust before dimming. Hover already in
	# position when light returns, then brake just above the new ground.
	opacity=smoothstep(1.17,1.39,time)-smoothstep(1.66,1.94,time)
	hud=1.-smoothstep(.04,.35,time)+smoothstep(2.6,2.96,time)
	if time<CUT:
		pan=origin*20.
		var power:=clampf((time-.43)/.72,0.,1.)
		lift=257.*power*power
		drift=direction*7.*power*power
		deploy=1.-.78*smoothstep(.05,.44,time)-.22*smoothstep(.51,.81,time)
		thrust=smoothstep(.34,.57,time)*(.73+.25*power)
		dust=smoothstep(.38,.54,time)*(1.-smoothstep(.57,.96,time))
	else:
		pan=destination*20.
		var drop:=smoothstep(2.01,2.47,time)
		lift=(54.+2.2*sin((time-1.53)*10.))*(1.-drop)
		drift=-direction*(1.-drop)*2.5
		deploy=.22*smoothstep(1.89,2.32,time)+.78*smoothstep(2.52,2.94,time)
		thrust=(.48+.32*smoothstep(2.09,2.35,time))*(1.-smoothstep(2.35,2.52,time))
		dust=smoothstep(2.16,2.44,time)*(1.-smoothstep(2.49,2.81,time))


func draw_wake(canvas:CanvasItem,p:Vector2)->void:
	if lift>0. and lift<123.:
		var shadow:=1.-lift/123.
		var span:=41.+42.*shadow
		canvas.draw_rect(Rect2(p.x-span,205,span*2.,3),Color(.05,.06,.15,.43*shadow))
	if dust<=0.:return
	for i in 30:
		var u:=fposmod(time*(1.4+.2*(i%5))+i*.618,1.)
		var side:=1 if i%2 else -1
		var start:float=side*30.
		var off:float=side*u*(72.+i%27)
		var y:=205.-4.*u*(1.-u)*(3.+i%11)
		var tint:=Color("ffdea3") if i%3 else Color("b87963")
		tint.a=dust*(1.-u)*.93
		canvas.draw_rect(Rect2(roundf(p.x+start+off),roundf(y),1+i%4,1+i%2),tint)
