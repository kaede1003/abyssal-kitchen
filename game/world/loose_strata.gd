extends RefCounted
## Natural hazards replace bare stone after the seeded route and vein pass.
## They never occupy playable gaps, planned landmarks or resource tiles.
const Sand:=Color("d99a53")
const Shadow:=Color("87433b")
const Cool:=Color("abebfa")
const Violet:=Color("a791fc")

static func seed_beds(c)->void:
	var plan=c.mainland
	for band in 16:
		var zone:int=plan.zones[band]
		if zone not in [3,8,10]:continue
		for x in range(-c.half_width+3,c.half_width-2):
			if x in c.stops or (zone==3 and absi(x)%20<2):continue
			var noise:=absi(hash(Vector2i(x,c.seed_id)))
			# Keep gaps between dripstone clusters, so there is a dry route
			# between their tips. Seed by column rather than generation order.
			if zone!=3 and noise%6==0:continue
			for y in range(plan.starts[band],plan.starts[band+1]):
				if c.tile(x,y)!="rock" or c.tile(x,y+1)!="air":continue
				if c.tile(x,y+2)!="air" or not c.solid(x,y-1):continue
				if not plan._free_box(Rect2i(x,y-1,1,3)):continue
				if plan._supports.has(Vector2i(x,y)) or c.sites.pieces.has(Vector2i(x,y)):continue
				if zone==3:
					# The ceiling remains a thin intact crust. Cut a hole
					# underneath and the complete column slides through it.
					for dy in range(1,4+noise%3):
						if c.tile(x,y-dy)!="rock" or plan._supports.has(Vector2i(x,y-dy)):break
						if not plan._free_box(Rect2i(x,y-dy,1,1)):break
						c._put(x,y-dy,"sand")
				else:
					c._put(x,y,"icicle" if zone==8 else "spire")
				break


static func shatter(c,cell:Vector2i,kind:String)->void:
	var store:Array=c._world.get("splinters",[])
	c._world.splinters=store
	var pos:=Vector2(cell*20)+Vector2(10,6)
	# Scalar world coordinates survive JSON exactly. The central shard drops
	# first. Narrower splinters are kicked out to both sides of the break.
	for j in [0,-1,1]:
		if store.size()>=96:break
		store.append({"x":pos.x+j*4,"y":pos.y,"vx":j*27.0,"vy":28.0 if j==0 else -19.0,
			"age":0.0,"ice":kind=="icicle","size":8 if j==0 else 5})


static func crystal(c:CanvasItem,p:Vector2,w:int,length:int,tint:Color,phase:int)->void:
	for y in range(0,length,2):
		var r:=maxi(1,roundi(w*(1.0-pow(float(y)/length,1.35))))
		var q:=p+Vector2(roundf((phase%5-2)*y*.074),y)
		var height:=mini(length-y,2)
		c.draw_rect(Rect2(q-Vector2(r+1,0),Vector2(r*2+2,height)),Color("162345"))
		c.draw_rect(Rect2(q-Vector2(r,0),Vector2(2*r,height)),tint.darkened(.34))
		c.draw_rect(Rect2(q-Vector2(r,0),Vector2(maxi(1,r),height)),tint)
		if r>1:
			c.draw_rect(Rect2(q-Vector2(1,0),Vector2(1,height)),tint.lightened(.64))
		if (phase+y)%7<2:c.draw_rect(Rect2(q+Vector2(1,0),Vector2(1,height)),Color("ffffffa0"))


static func draw(c:CanvasItem,p:Vector2,kind:String,h:int,x:int,y:int,above:bool,below:bool,moving:=false,t:=0.0,mine=null)->void:
	if kind=="sand":
		var dust:=Color(Sand.lerp(Shadow,.47),1.0 if moving else .72)
		var offset:=floori(fmod(t*70,10)) if moving else 0
		c.draw_rect(Rect2(p,Vector2(20,20)),dust)
		# Cross-bedded ochre laminae, sampled continuously across columns.
		for k in 10:
			var u:=x*20+k*2
			var fold:=floori(3.3*sin(u*.09)+u*.16+1.1*sin(u*.20))
			for j in 2:
				var dy:=posmod(fold-y*20+j*10+offset,20)
				var q:=p+Vector2(k*2,dy)
				c.draw_rect(Rect2(q,Vector2(2,mini(3,20-dy))),Color(Sand.darkened(.16),.7))
				if dy>1:c.draw_rect(Rect2(q-Vector2(0,1),Vector2(2,1)),Color("663748a0"))
			if above:
				c.draw_rect(Rect2(p+Vector2(2*k,0), Vector2(2,1+posmod(fold,2))),Color("ffd38b"))
			if below:
				c.draw_rect(Rect2(p+Vector2(2*k,18), Vector2(2,2)),Shadow)
		for j in 11:
			var a:=absi(hash(Vector2i(h,j)))
			var q:=p+Vector2(a%20,((a/199)+offset)%20)
			c.draw_rect(Rect2(q,Vector2.ONE),Color("ffcf79") if j%3 else Shadow)
		if not moving:
			# Leave the matrix visible through a torn meniscus along the
			# host stone. Quiet grain-to-grain joins keep beds continuous.
			for side:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if mine.tile(x+side.x,y+side.y)=="sand":continue
				var base:=p+Vector2(maxi(0,side.x)*19,maxi(0,side.y)*19)
				var tangent:=Vector2(absi(side.y),absi(side.x))
				for k in 10:
					var key:=absi(hash(Vector3i(h,k/2,side.x*4+side.y)))
					var reach:=1+(key%5)+((h>>k)%2)
					var pin:=base+tangent*(2*k)
					var clip:=pin-Vector2(maxi(0,side.x),maxi(0,side.y))*(reach-1)
					c.draw_rect(Rect2(clip,tangent*2+Vector2(absf(side.x),absf(side.y))*reach),Color("321d3a70"))
					c.draw_rect(Rect2(pin-Vector2(side)*reach,tangent+Vector2.ONE),Color("703638aa"))
					if k%3:
						c.draw_rect(Rect2(pin+Vector2(side)*(1+key%3),Vector2.ONE),Color("e8905bb7"))
		return
	var tint:=Cool if kind=="icicle" else Violet
	# Irregular frost roots overlap the ceiling and vary from short
	# translucent fringe to a full blade, including over adjacent tiles.
	var main:=6+posmod(h,9)
	var length:=15+posmod(h>>3,6)
	for pair in 4:
		var n:=absi(hash(Vector2i(h,pair)))
		var x0:=2+pair*5+n%2
		var w:=1+posmod(n>>5,3)
		crystal(c,p+Vector2(x0,1),w,4+posmod(n>>7,10),tint.darkened(.27+n%13*.01),n)
	crystal(c,p+Vector2(main,0),3+posmod(h>>4,3),length,tint,h)
	for j in 10:
		var u:=x*20+j*2
		var k:=absi(hash(Vector2i(u/3,y)))
		var a:=1+k%4
		var base:=p+Vector2(j*2,1-a)
		c.draw_rect(Rect2(base, Vector2(2,a+2)),tint.darkened(.54))
		c.draw_rect(Rect2(base, Vector2(2,1)),tint.darkened(.22))
		c.draw_rect(Rect2(base+Vector2(0,a),Vector2(2,1+posmod(k,3))),tint.lightened(.05))
		if k%4!=1:c.draw_rect(Rect2(base+Vector2(1,a+1),Vector2(1,1)),Color("fafaff"))
		if not moving and k%3==1:c.draw_rect(Rect2(base-Vector2(0,1+k%4),Vector2(2,1)),Color(tint,.48))
	if moving:
		for k in 3:
			var dy:=posmod(floori(t*90)+k*4,13)
			c.draw_rect(Rect2(p+Vector2(3+k*6,-dy),Vector2(1,3)),Color(tint,.64))
