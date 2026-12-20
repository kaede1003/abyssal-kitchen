extends RefCounted
## Material effects follow the joints, with no separate animation clock or
## random calls. None of these trails extend the damaging telegraphs.
const Actions=preload("res://game/world/warden_actions.gd")
const PEARL := Color("fffbd7")
const FIRE := Color("ff913b")
const TIDE := Color("91eaff")


static func _at(r, bones: Array[Transform2D], name: String, x: float, y: float) -> Vector2:
	return bones[r.bones.find(name)] * ((Vector2(x,y)-r.center)*r.unit)


static func _embers(c: CanvasItem, p: Vector2, t: float, heat: float, tint: Color, n: int) -> void:
	for i in n:
		var k := fposmod(t*(.7+.16*(i%3))+i*.618,1.)
		var drift := sin(7.*k + i*13.) * (2.+k*5.)
		var at := p + Vector2(drift+6.*k*k,-k*(13.+18.*heat))
		var shade := PEARL.lerp(tint,k*1.5)
		c.draw_rect(Rect2(at.round(),Vector2(1,1 if i%2 else 2)), Color(shade,(1.-k)*.91))


static func draw(stage,c: CanvasItem,no: int,r,bones: Array[Transform2D],t: float,s: Dictionary) -> void:
	if not Game.settings.get("motion",true): return
	var q: float = s.q
	var hit: float = s.hit
	match no:
		3:
			for arm in ["barb_l","barb_r"]:
				var j: int = r.bones.find(arm)
				if j<0: continue
				var point := bones[j] * Vector2(r.tip[j])
				var a := .5+.5*sin(t*5.7+j)
				stage.halo(c,point,10.,FIRE,(.15+.5*q)*a)
				if a>.9:stage.glint(c,point,1.4+q*2.,FIRE)
		4:
			var fruit := _at(r,bones,"body",425,139)
			_embers(c,fruit,t,q,Color("ff497a"),5)
		6:
			var root := _at(r,bones,"body",396,295)
			for i in 8:
				var k := fposmod(i*.61+t*(.39+float(i%3)*.1),1.)
				var a := t*.9+i*1.69
				var p := root + Vector2(cos(a)*23.+10.*k,12.-k*42.)
				c.draw_arc(p,1.+.73*(i%3),.43,TAU,10,Color(TIDE,.46*sin(k*PI)),.55)
				stage.dot(c,p+Vector2(-.6,-1.),.49,Color(PEARL,.66*sin(k*PI)))
		9:
			var lamp := _at(r,bones,"town",237,185)
			var sweep := t*1.68
			var aim := Vector2(cos(sweep),-.13+.12*sin(sweep))
			var far := lamp+aim*(70.+38.*q)
			var fan := PackedVector2Array([lamp,far+Vector2.UP*10,far+Vector2.DOWN*10])
			c.draw_polygon(fan,PackedColorArray([Color("ffdb8792"),Color("ffdb8700"),Color("ffdb8700")]))
			stage.halo(c,lamp,13.+6.*q,Color("ffce66"),.76)
			stage.glint(c,lamp,2.4+1.8*absf(aim.x),PEARL)
			if q>0.:
				var jaw := _at(r,bones,"chin",85,362)
				for i in 9:
					var u := 1.-fposmod(t*1.5+i*.618,1.)
					var a := Vector2(signf(jaw.x-lamp.x),sin(i*1.51)*.85)
					var p := jaw+a*55.*u
					c.draw_line(p,p+a*6.*q,Color(TIDE,q*(1.-u)),1.)
		10:
			for side in ["l","r"]:
				var tip:=Actions.socket(10,"wing_"+side,r,bones,s,t)
				var root := _at(r,bones,"ribs",315,241)
				var u := fposmod(t*1.9,1.)
				var k := root.lerp(tip,u)
				stage.halo(c,k,7.+9.*q,Color("fa93fb"),(.42+q*.35)*sin(u*PI))
				stage.glint(c,k,1.+2.*q,Color("ffe4fa"))
		11:
			# The pale sister is the near layer. The two trails cross at the
			# same time as the eclipse, without connecting the two hitboxes.
			var flame := Actions.socket(11,"flow",r,bones,s,t)
			_embers(c,flame,t,q,Color("ff718a"),6)
		12:
			var lamp := Actions.socket(12,"oar",r,bones,s,t)
			stage.halo(c,lamp,17.+q*7.,FIRE,.53+.09*sin(t*11.))
			_embers(c,lamp,t,q,Color("a8f9c2"),4)
			var pole := _at(r,bones,"oar",383,584)
			for i in 2:
				var u := fposmod(t*.91+i*.5,1.)
				c.draw_set_transform(pole,0.,Vector2(1.,.19))
				c.draw_arc(Vector2.ZERO,3.+u*14.,0.,TAU,24,Color(TIDE,.68*(1.-u)),1.4)
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
		13:
			var joint := _at(r,bones,"wing",262,293)
			var plus := _at(r,bones,"body",238,150)
			var minus := _at(r,bones,"body",327,180)
			if q>.24 or fposmod(t,1.45)<.12:
				stage.spark(c,plus,minus,t,TIDE)
				stage.halo(c,joint,12.,TIDE,.52)
				if q>.61:
					stage.spark(c,joint,Actions.socket(13,"wing",r,bones,s,t),t*.7,Color("b7eaff"))
		15:
			for chimney in [Vector2(208,112),Vector2(311,75),Vector2(418,95),Vector2(487,124)]:
				var at := _at(r,bones,"kettle",chimney.x,chimney.y)
				_embers(c,at,t+chimney.y,q,FIRE,4)
			var mouth := _at(r,bones,"kettle",284,314)
			stage.halo(c,mouth,15.+10.*q,Color("ff8833"),.36+.31*q+.06*sin(t*8.))
			if hit>.1:
				_embers(c,Actions.socket(15,"arm",r,bones,s,t),t*2.,hit,FIRE,7)
		16:
			var axle := _at(r,bones,"housing",303,230)
			var rate := -1. if s.open>.5 else 1.
			var phase := t*2.2
			var hand := rate*(floorf(phase)+smoothstep(.79,1.,fposmod(phase,1.)))*TAU/12.
			for i in 2:
				var dir := Vector2.from_angle(hand*(1. if i==0 else .0833)-PI*.5)
				var end := axle+dir*(15. if i==0 else 10.)
				c.draw_line(axle+dir*4.,end,Color("431e37"),2.)
				c.draw_line(axle+dir*4.,end,PEARL,1.)
			var jewel := Actions.socket(16,"swing",r,bones,s,t)
			stage.halo(c,jewel,9.+9.*q,Color("ff67ca"),.51)
			if q>.5:stage.glint(c,axle,4.*q,PEARL)
