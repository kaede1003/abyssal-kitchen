extends SceneTree
## Generate the three periodic depth ramps. Only the simulated fill samples
## these textures. Their source repeats after 512 texels, with an overhang
## for one 40-texel tile so that sampling across the join is branch-free.
## godot --headless --script tests/liquid_bake.gd -- res://game/art/strata/currents.png
const PERIOD := 512
const HEIGHT := 160
const ICE := ["11325b","143d6b","124e80","145e92","1c73a2","2889b3","3fa9c5","78d6e6","c7fffa"]
const FIRE := ["411731","6e1c30","962331","be2d28","da381f","f05c26","ff8029","ffac31","ffda51","fff690","fffcd4"]
const ROT := ["20263e","253a45","294648","305b49","448455","76b342","a2d639","d7ee58","f2ff92"]
var simplex:=FastNoiseLite.new()


func _gradient(palette:Array,shade:float,opacity:float)->Color:
	var index:=clampi(floori(shade+.5),0,palette.size()-1)
	return Color(Color(palette[index]),opacity)


func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Supply the destination PNG after --")
		quit(1)
		return
	simplex.seed=8536
	simplex.frequency=.044
	simplex.fractal_octaves=3
	simplex.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var image:=Image.create(PERIOD+40,HEIGHT*3,false,Image.FORMAT_RGBA8)
	for x in PERIOD:
		var a:=x*TAU/PERIOD
		var ux:=cos(a)*PERIOD/TAU
		var uy:=sin(a)*PERIOD/TAU
		for y in HEIGHT:
			var v:=float(y)
			var broad:=simplex.get_noise_3d(ux,uy,v*1.4)
			var ripple:=simplex.get_noise_3d(ux*.77,uy*.77,v*4.5)
			var grain:=simplex.get_noise_3d(ux*5,uy*5,v*6.5)
			var shimmer:=sin(13*a+v*.083+sin(a*5.0)+broad*2.1)
			var lint:=grain*.48+.26*ripple
			var focus:=absf(ripple+broad*.5)
			var water:=1.0+4.0*exp(-v*.032)+broad*1.12+shimmer*.43+lint
			water+=1.15*maxf(0,1.0-focus*15.0)*exp(-v*.04)
			if v<1.9+shimmer*.85:water=7.15+shimmer*.85+lint
			elif v<5.0 and ripple>.13:water+=1.53
			var dew:=_gradient(ICE,water,.67+.19*exp(-v*.042))
			# The surface is white-hot. Deeper oxide crusts split along
			# incandescent veins, breaking the large flat colour bands.
			var strata:=v+shimmer*1.3+2.0*ripple
			var channel:=absf(broad-.15*ripple+.045*sin(a*7+v*.2))
			var lava:=2.9+4.45*exp(-strata*.034)+lint+1.35*broad
			lava+=2.95*maxf(0,1.0-channel*7)+.61*ripple
			if broad+.14*grain<-.28 and v>4:lava-=1.7
			if strata<2.5:lava=9.6+lint
			elif strata<6.3:lava=maxf(lava,8.7+lint)
			var melt:=_gradient(FIRE,lava,1.0)
			var acid:=1.05+4.45*exp(-strata*.040)+broad*1.6+lint
			acid+=1.75*maxf(0.0,1.0-absf(broad+shimmer*.18)*11.0)
			if strata<2.25 or (v<8 and ripple>.12):acid=7.5+shimmer
			var slime:=_gradient(ROT,acid,.83+.11*exp(-v*.038))
			image.set_pixel(x,y,dew)
			image.set_pixel(x,y+HEIGHT,melt)
			image.set_pixel(x,y+2*HEIGHT,slime)
	image.blit_rect(image.get_region(Rect2i(0,0,40,HEIGHT*3)),Rect2i(0,0,40,HEIGHT*3),Vector2i(PERIOD,0))
	var err:=image.save_png(args[0])
	print("Currents · ",image.get_size()," · ",error_string(err))
	quit(1 if err else 0)
