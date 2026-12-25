extends RefCounted
## A small two-colour sprite sheet drawn in local art pixels. The two
## shelf silhouettes follow the same growth fronts that catch the boots.
const Ink=preload("res://game/world/depth_event_art.gd")
const EDGE:=Color("141b34")
const BARK:=Color("412635")
const LEAF:=Color("55afa0")
const MINT:=Color("75f4c5")
const SKY:=Color("7cdeff")
const WARM:=Color("ffbd57")
const RUST:=Color("a0523d")
const ROSE:=Color("ff6057")
const PEARL:=Color("fff8ce")
const SPOTS:=[
	"............#####............",
	".........###WWWWL###.........",
	".......##WWLLLLLLLLM##.......",
	"......#WWLLLLLwwWMMMMM#......",
	".....#WLLLMMMwwwWMMMMMD#.....",
	"....#WLLMMMLLMWWMMMMDDDD#....",
	"...#WLLwwMMMLMMMMMwwWMMMD#...",
	"..#LLMwwwWMMMMMMMwwwwWMMDD#..",
	".#LLMMMWWMMMMwwMMMWWMMDDDDD#.",
	".#LMMDDDMMDMWWMDDDDDMDDDddD#.",
	"#LMMMddddDDDDDDDDddddddddddD#",
	"#MddWWLLLLLLLLLLLLLLLLLWWWdD#",
	"#LLWwWPPPPPPPwwPPPPPPPPWwWLL#",
	".#PbbgGPbbgGPbbbgGbbgGbbbgP#.",
	"..#bGggGPbggGPbggGGPbgGggb#..",
	"...##bbbGgggGPgggGGggbbb##...",
	".....###bbbgGWWGggbbb###.....",
	"........###bbwwbbb###........",
	"..........#GwwWGb#...........",
	".........#GwwWGGb#...........",
	"........#bGwwWWGGb#..........",
	"........#bgGWWWWGgb#.........",
	".......#bggGGWWGGgb#.........",
	".....##bgGgGWWGGgGbb##.......",
	"....#bbgGGWWGGgGbbggbb#......",
	".....#################......."]
static var _textures:Dictionary={}


static func _cap_texture(warm:bool)->Texture2D:
	if _textures.has(warm):return _textures[warm]
	var ramp:={
		"#":EDGE,"w":PEARL,"W":Color("ffe3a4"),
		"L":Color("ffbf61") if warm else Color("89ffd2"),
		"M":Color("f27942") if warm else Color("3fc4ac"),
		"D":Color("bc4340") if warm else Color("237688"),
		"d":Color("76284a") if warm else Color("254162"),
		"P":Color("ff9b62") if warm else Color("73dff6"),
		"G":Color("efb977"),"g":Color("b06b59"),"b":Color("67334c")}
	var image:=Image.create(29,SPOTS.size(),false,Image.FORMAT_RGBA8)
	for j in SPOTS.size():
		var row:String=SPOTS[j]
		for i in row.length():
			if row[i]!=".":image.set_pixel(i,j,ramp[row[i]])
	_textures[warm]=ImageTexture.create_from_image(image)
	return _textures[warm]


static func _pip(c:CanvasItem,p:Vector2,color:Color)->void:
	Ink._dot(c,p,Vector2(5,3),EDGE)
	Ink._dot(c,p,Vector2(3,5),EDGE)
	Ink._dot(c,p,Vector2(3,3),color)
	Ink._dot(c,p-Vector2(0,1),Vector2.ONE,PEARL)


static func _cap(c:CanvasItem,ground:Vector2,t:float,warm:bool,w:float)->void:
	var col:=WARM if warm else MINT
	var p:=ground.round()
	var h:=roundf(w*.89+sin(t*2.2)*.65)
	if w>12.:
		Ink._halo(c,p-Vector2(0,h*.57),col,w*.88)
		for i in 6:
			var v:=fposmod(t*.32+i*.16667,1.)
			var mote:=p+Vector2(sin(i*4.5+t*.9+v)*w*.59,-h*(v+.3))
			Ink._dot(c,mote,Vector2.ONE*(1.+int(i%4==1)),Color(col,sin(v*PI)*.87))
	c.draw_texture_rect(_cap_texture(warm),Rect2(p-Vector2(roundf(w*.5),h),Vector2(w,h)),false)


static func _leaf(c:CanvasItem,p:Vector2,dir:int,shade:Color)->void:
	for i in 5:
		var q:=p+Vector2(dir*i,-floori(i*.7))
		var w:=1. if i==0 or i==4 else 2.8
		Ink._dot(c,q,Vector2(1.5,w+1.),Color("184156"))
		Ink._dot(c,q-Vector2(0,.6),Vector2(1.5,w),shade)
		if i==2:Ink._dot(c,q-Vector2(0,1.6),Vector2(2,1),shade.lightened(.45))


static func _vine(c:CanvasItem,start:Vector2,length:int,t:float)->void:
	var prev:=start
	for i in range(0,length,2):
		var a:=float(i)/length
		var p:=start+Vector2(sin(t*1.6-a*3.4)*a*2+sin(i*.35),i)
		c.draw_line(prev.round(),p.round(),EDGE,2.)
		c.draw_line(prev.round(),p.round(),LEAF.darkened(.33),.85)
		if i in [6,12,18]:_leaf(c,p,1 if i%4==2 else -1,LEAF)
		prev=p
	Ink._dot(c,prev,Vector2.ONE*2.,MINT)


static func _shelf(v,d,c:CanvasItem,cam:Vector2,t:float,upper:bool)->void:
	var length:float=v.crown if upper else v.branch
	if length<1.:return
	var tint:=SKY if upper else MINT
	var anchor:Vector2=v.point(0.,upper)
	var dir:int=v.side()
	var floor_y:=anchor.y+10.-cam.y
	var prev:=Vector2.INF
	var y:int=d.tile_at(anchor).y
	for k in range(0,roundi(length)+1,2):
		var world:Vector2=anchor+Vector2(k*dir,0)
		if not v.visible(d,world):
			prev=Vector2.INF
			continue
		var at:=Vector2(world.x-cam.x,floor_y).round()
		var p:=at+Vector2(0,3.+roundf(sin(k*.22)+cos(k*.13)))
		if prev.is_finite():
			c.draw_line(prev,p,EDGE,4.6)
			c.draw_line(prev,p,BARK,3.)
			c.draw_line(prev,p,RUST,1.)
		prev=p
		Ink._dot(c,at+Vector2.DOWN,Vector2(3.,3.),Color("215868"))
		Ink._dot(c,at,Vector2(3.,1.35),LEAF.lightened(.13*sin(k*.2)))
		var trail:=fposmod(k-t*46.,34.)
		if trail<7.:Ink._dot(c,at,Vector2(2.,1.),tint.lerp(PEARL,1.-trail/7.))
		if k%14==8:_leaf(c,at,dir,LEAF)
		if not d.cave.solid(d.tile_at(world).x,y+1):
			# Layered gills run under the crown. The varying lengths are
			# rendered beneath the unchanging walkable crest of the root.
			var fall:=3.+roundf(1.8*cos(k*.23)+1.2*sin(k*.38)+5.*pow(maxf(0.,1.-k/56.),2))
			Ink._dot(c,p+Vector2(0,2.+fall*.5),Vector2(2.5,fall+1.),EDGE)
			Ink._dot(c,p+Vector2(0,1.+fall*.5),Vector2(1.8,fall),Color("315856") if k%4 else Color("477b5c"))
			if k%12==8:Ink._dot(c,p+Vector2(0,fall),Vector2(1,2),MINT.darkened(.18))
			if k%24==10:_vine(c,p+Vector2(0,fall),13+(k%5)*3,t+k)
		if k%36==28:_cap(c,at,t+k,false,8.)
	var end:Vector2=v.point(length,upper)
	if length<v.span()-.5 and v.visible(d,end):
		Ink._spark(c,end-cam+Vector2(0,8.),PEARL)


static func _bud(c:CanvasItem,p:Vector2,t:float,col:Color)->void:
	var axis:=Vector2(sin(t*3.)*1.15,-4.)
	var q:Vector2=(p+axis).round()
	c.draw_line(p+Vector2(0,10),q,EDGE,4.)
	c.draw_line(p+Vector2(0,10),q,LEAF,2.)
	_leaf(c,p+Vector2(1,6),1,LEAF)
	_leaf(c,p+Vector2(-1,4),-1,MINT.darkened(.21))
	Ink._halo(c,q,col,17.)
	for i in 5:
		var pos:=q+Vector2.from_angle(TAU*i/5.-t*.55)*3.8
		_pip(c,pos.round(),col.darkened(.17*(i%2)))
	_pip(c,q,PEARL)
	Ink._spark(c,q+Vector2(sin(t*2.)*3.,-10.-cos(t*2.)),col)


static func _mite(c:CanvasItem,p:Vector2,t:float,open:float)->void:
	Ink._halo(c,p,ROSE,12.+open*9.)
	for j in range(5,-1,-1):
		var center:=p+Vector2(5.-j*2.1,2.+sin(t*7.+j*.7))
		var leg:=center+Vector2(sin(t*17.+j),3)
		Ink._dot(c,leg,Vector2(2,3),EDGE)
		_pip(c,center,ROSE if j%2==0 else Color("bd4265"))
	Ink._dot(c,p+Vector2(5,2),Vector2(6,3),EDGE)
	Ink._dot(c,p+Vector2(6,2),Vector2(3,1),PEARL)
	for s:int in [-1,1]:
		var claw:=p+Vector2(8,1)
		c.draw_line(claw,claw+Vector2(3,s*(1.+open*4.)),WARM,1.5)
	if open>0.:
		c.draw_arc(p,16.-open*6.,0.,TAU,18,Color(ROSE,.8),1.)
		Ink._spark(c,p+Vector2(0,-10),ROSE)


static func _flower(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	for i in 2:
		var at:Vector2=v.node(d,i)
		var p:Vector2=(at-cam).round()
		if not v.rooted(d,i):continue
		var set_bud:bool=(v.task.flags&(1<<i))!=0
		if v.site.variant==1:set_bud=v.task.bee>=v.offset(at)
		if set_bud or v.task.phase==v.RIPE:
			_cap(c,p+Vector2(0,10),t+i,true,15.)
		elif v.site.variant==2:
			_mite(c,p,t+i,v.threat(d,i))
		elif v.site.variant==1:
			_bud(c,p,t+i,Color("d28bea"))
		elif i==0:
			_bud(c,p,t,SKY)
		else:
			Ink._halo(c,p,ROSE,19.)
			for j in 6:
				_pip(c,p+Vector2(j*2-5,4.+3.*sin(j*1.7)),ROSE)
			for j in 3:
				var peak:=p+Vector2((j-1)*4,-3)
				Ink._dot(c,peak,Vector2(2,5),ROSE)
				Ink._dot(c,peak-Vector2(0,3),Vector2(1,2),WARM)


static func _root_plinth(c:CanvasItem,ground:Vector2,t:float,span_w:float,hanging:bool)->void:
	var g:=ground.round()
	var h:=clampf(span_w*.96,20.,30.)
	var tex:=Ink._tex(Ink.TEX_PEDESTAL)
	if tex!=null:
		var w:=maxf(span_w,h*float(tex.get_width())/maxf(1.,float(tex.get_height())))
		var top_y:=g.y-2.-h*.45
		c.draw_texture_rect(tex,Rect2(roundf(g.x-w*.5),roundf(top_y),roundf(w),roundf(h)),false,Color(.84,.98,.85))
	var half:=maxi(6,roundi(span_w*.46))
	if hanging:
		# Thick mossy stone-and-root hanging island cradle so mushrooms never float if mined beneath.
		for k in range(-half,half+1,2):
			var u:=absf(float(k))/maxf(1.,float(half))
			var drop:=roundf(4.+9.*pow(maxf(0.,1.-u*u),1.2)+1.4*cos(float(k)*.38))
			var col_x:=g.x+float(k)
			Ink._dot(c,Vector2(col_x,g.y+3.+drop*.5),Vector2(3.,drop+2.),EDGE)
			Ink._dot(c,Vector2(col_x,g.y+2.+drop*.5),Vector2(2.,drop),BARK if absi(k)%4==0 else Color("315856"))
			if absi(k)%6==2:Ink._dot(c,Vector2(col_x,g.y+2.+drop),Vector2(1.4,2.),MINT.darkened(.2))
		_vine(c,g+Vector2(-half*.55,9.),12,t)
		_vine(c,g+Vector2(half*.45,10.),14,t+1.7)
	# Mossy bark collar and clinging leaves seamlessly anchoring stems to the stone bed.
	c.draw_line(g+Vector2(-half,1),g+Vector2(half,1),EDGE,4.2)
	c.draw_line(g+Vector2(-half,1),g+Vector2(half,1),BARK,2.6)
	c.draw_line(g+Vector2(-half+2,0),g+Vector2(half-2,0),LEAF,1.6)
	_leaf(c,g+Vector2(-half+2,0),-1,LEAF)
	_leaf(c,g+Vector2(half-2,0),1,MINT.darkened(.18))


static func _shoots(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var dir:float=v.side()
	var upper:Vector2=v.top()
	for k in range(0,v.task.rise*20+1,2):
		var stem:Vector2=v.anchor+Vector2(8.*dir,-k)
		if not v.visible(d,stem):continue
		var p:Vector2=(stem-cam+Vector2(sin(k*.17)*1.4,0)).round()
		var height:float=v.task.rise*20.
		var growth:=maxf(0.,1.-minf(k,height-k)/22.)
		var w:=5.+floorf(5.*growth)
		Ink._dot(c,p,Vector2(w+2.,3.),Color("122b33"))
		Ink._dot(c,p+Vector2(-1,0),Vector2(w-1.,2.),Color("285c56"))
		Ink._dot(c,p+Vector2(1,0),Vector2(w-2.,2.),Color("382e37"))
		var spiral:=p+Vector2(roundf(sin(k*.21)*2.),0)
		Ink._dot(c,spiral,Vector2(2.,2.),LEAF)
		if fposmod(float(k)-t*60.,24.)<5.:Ink._dot(c,spiral,Vector2(2.,2.),MINT)
		if k%18==6:_leaf(c,p+Vector2(2.*dir,0),int(dir),MINT)
		if k%26==12:
			_leaf(c,p-Vector2(dir*2.,0),-int(dir),LEAF)
			_cap(c,p-Vector2(dir*5.,0),t+k,false,9.)
	if v.visible(d,upper):
		var u_cell:Vector2i=d.tile_at(upper)
		var u_hang:bool=not d.cave.solid(u_cell.x,u_cell.y+1)
		if u_hang and v.crown<1.:
			_root_plinth(c,upper-cam+Vector2(0,10),t+1.1,20.,true)
		if v.task.phase==v.CARRY:_bud(c,upper-cam,t,MINT)
		else:_cap(c,upper-cam+Vector2(0,10),t,false,16.)


static func paint(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=v.anchor-cam
	if v.visible(d,v.anchor):
		var ready:bool=v.task.get("phase",-1)==v.RIPE
		var base_cell:Vector2i=d.tile_at(v.anchor)
		var base_hang:bool=not d.cave.solid(base_cell.x,base_cell.y+1)
		_root_plinth(c,p+Vector2(0,10),t,30. if ready else 26.,base_hang)
		_cap(c,p+Vector2(6,10),t+.5,true,13.)
		_cap(c,p+Vector2(-3,10),t,false,29. if ready else 22.)
		if ready or v.task.is_empty():Ink._spark(c,p+Vector2(-4,-20.+sin(t*4)),MINT)
	elif v.visible(d,v.anchor,true):
		for dx in [-4,0,4]:Ink._dot(c,p+Vector2(dx,3*sin(dx+t)),Vector2(2.,2.),LEAF)
	if v.task.is_empty():return
	_shelf(v,d,c,cam,t,false)
	var cut:Vector2=v.point(v.span(),false)
	if v.branch+9.>=v.span() and v.visible(d,cut):
		var cut_cell:Vector2i=d.tile_at(cut)
		if not d.cave.solid(cut_cell.x,cut_cell.y+1) and v.branch<v.span()-1.:
			_root_plinth(c,cut-cam+Vector2(0,10),t+.7,16.,true)
		if v.task.phase==v.SCION:_bud(c,cut-cam,t,WARM)
		else:_cap(c,cut-cam+Vector2(0,10),t,true,10.)
	if v.task.phase>=v.CARRY:_shoots(v,d,c,cam,t)
	if v.task.phase>=v.NURSE:
		_shelf(v,d,c,cam,t,true)
		_flower(v,d,c,cam,t)
		var tip:Vector2=v.point(v.span())
		if v.crown+9.>=v.span() and v.visible(d,tip):
			var tip_cell:Vector2i=d.tile_at(tip)
			var tip_hang:bool=not d.cave.solid(tip_cell.x,tip_cell.y+1)
			if tip_hang or v.task.phase==v.RIPE:
				_root_plinth(c,tip-cam+Vector2(0,10),t+1.7,30. if v.task.phase==v.RIPE else 18.,tip_hang)
			_cap(c,tip-cam+Vector2(0,10),t,true,35. if v.task.phase==v.RIPE else 12.)
			if v.task.phase==v.RIPE:
				Ink._spark(c,tip-cam+Vector2(1,-29.+sin(t*4)),WARM)


static func _arrow(c:CanvasItem,p:Vector2,aim:Vector2,col:Color,t:float)->void:
	if p.distance_squared_to(aim)<25.*25.:return
	var dir:=p.direction_to(aim)
	var stem:=p+dir*(24.+1.5*sin(t*4))
	for s:int in [-1,1]:
		var a:Vector2=stem-dir*5.+dir.orthogonal()*s*3.
		c.draw_line(stem,a,EDGE,3.5)
		c.draw_line(stem,a,col,1.6)
	Ink._dot(c,stem-dir*8.,Vector2(2,2),col)


static func foreground(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var hero:Vector2=d.actor-cam
	if not Ink.WINDOW.has_point(hero) or hero.distance_to(v.anchor-cam)>250.:return
	var fruit:Vector2=v.point(v.span())-cam
	match v.task.phase:
		v.SCION:_arrow(c,hero,v.point(v.span(),false)-cam,WARM,t)
		v.CARRY:
			var pos:=hero+Vector2(12,-10.+sin(t*5.)*2)
			Ink._halo(c,pos,WARM,10.)
			Ink._icon(c,"D031",pos,12.,sin(t*5.)*.09)
			_arrow(c,hero,(v.anchor if absf(v.offset(d.actor))>13. else v.top())-cam,MINT,t)
		v.NURSE:
			if v.site.variant==1:
				var bee:Vector2=v.point(v.task.bee)
				if v.visible(d,bee):
					var q:=bee-cam+Vector2(0,-12.+2.*sin(t*8.))
					Ink._halo(c,q,WARM,12.)
					Ink._icon(c,"C069",q,18.,.09*sin(t*8.),float(v.side()))
					if not v.task.flags:Ink._spark(c,q-Vector2(0,9),WARM)
				_arrow(c,hero,bee-cam if not v.task.flags or d.actor.distance_to(bee)>55. else fruit,WARM,t)
			elif v.task.flags==3:_arrow(c,hero,fruit,WARM,t)
			else:
				var i:=0 if not v.task.flags&1 else 1
				_arrow(c,hero,v.node(d,i)-cam,SKY if not i and v.site.variant==0 else ROSE,t)
		v.RIPE:
			_arrow(c,hero,v.anchor-cam,MINT,t)
			_arrow(c,hero,fruit,WARM,t)
