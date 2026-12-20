extends Node
## B003 contact and image contract. Sample the real combination and mining
## clocks in both directions. The exposed tip is also the physical tip.
const Rig=preload("res://game/world/warden_rig.gd")
const Strike=preload("res://game/world/warden_combo.gd")
const Arm=preload("res://game/world/warden_sickle.gd")
const Fracture=preload("res://game/world/warden_fracture_pose.gd")
var failures:=0
var checks:=0


func _check(ok:bool,why:String)->void:
	checks+=1
	if ok:return
	if failures<12:push_error(why)
	failures+=1


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	_atlas()
	_combos()
	_walls()
	print("B003 SICKLE · %d checks | %d failed"%[checks,failures])
	await Sound.shutdown()
	get_tree().quit(int(failures!=0))


func _pigment(page:Image,p:Vector2)->bool:
	var at:=Vector2i(p.floor())
	for y in range(at.y-2,at.y+3):
		for x in range(at.x-2,at.x+3):
			if page.get_pixel(x,y).a>.3:return true
	return false


func _atlas()->void:
	var page:=Arm.ART.get_image()
	if page.is_compressed():page.decompress()
	var r:=Rig.rig(3,true)
	var count:=0
	for skin in r.skins:
		if Arm.replaced(r,skin.root):count+=1
	_check(count==6,"Six old layers replaced")
	for hand in 2:
		var design:Array=Strike.Edges[3][hand]
		var hinge:Vector2=r.center+r.pivot[r.bones.find(design[0])]/r.unit
		var u:=hinge.direction_to(Arm.ENDS[hand])
		var v:=u.rotated(PI*.5)*(1. if hand==0 else -1.)
		for part in 3:
			var images:={}
			var maximum:=0
			var minimum:=1000
			for index in Arm.VIEWS:
				var cell:=Arm.cell(hand,part,index)
				var crop:=page.get_region(Rect2i(cell))
				var used:=crop.get_used_rect()
				_check(used.size.x>69 and used.position.x>0 and used.end.x<cell.size.x,
					"Each rotating section remains fully on its page")
				images[hash(crop.get_data())]=true
				maximum=maxi(maximum,used.size.y)
				minimum=mini(minimum,used.size.y)
				if part!=2:continue
				for j in range(1,9,2):
					var delta:=Vector2(design[j],design[j+1])-hinge
					var center:=Vector2(delta.dot(u),delta.dot(v)*cos((index-15)*Arm.TURN))
					_check(_pigment(crop,Arm.CENTERS[part]+center),"The contact chain follows visible metal at view %d"%index)
			_check(images.size()==Arm.VIEWS,"Independent angle images per segment")
			if part==2:_check(maximum-minimum>23,"The broadside and edge views have different silhouettes")


func _stage()->Dictionary:
	return {"gait":{"scale":1.,"angle":0.,"phase":0.,"vy":0.,"speed":0.,"lift":0.,"grounded":true},
		"spin":0.,"q":0.,"walk":0.,"open":0.,"hit":0.,"x":0.,"height":0.}


func _combos()->void:
	var r:=Rig.rig(3,true)
	for style in ["shears","pursue"]:
		var stages:=[{},{}]
		var s:=_stage()
		s.combo={"clock":0.,"style":style,"flash":0.,"low":25.}
		for tick in range(-48,149):
			var t:=tick/60.
			s.combo.clock=t
			var bones:=Rig.solve(3,s,t,Vector2.ZERO,-1.)
			var mirrored:=Rig.solve(3,s,t,Vector2.ZERO,1.)
			var strokes:=Strike._edges(3,r,bones,s.combo)
			for hand in 2:
				var views:=Arm.views(s,t,hand)
				stages[hand][views.z]=true
				for part in 3:
					var id:int=r.bones.find(Arm.PARTS[hand][part])
					var joint:Vector2=r.pivot[id]
					var at:=bones[id]*joint
					var parent:=bones[r.parent[id]]*joint
					_check(at.distance_to(parent)<.001,"No loose wrist or elbow")
					_check((at*Vector2(-1,1)).distance_to(mirrored[id]*joint)<.001,"Left and right grips coincide")
					var u:=Arm._axis(r,id,hand,part)
					var a:=bones[id].basis_xform(u)
					var b:=bones[id].basis_xform(u.orthogonal())
					_check(absf(a.dot(b))<.0001 and absf(b.length()/a.length()-cos((views[part]-15)*Arm.TURN))<.0001,
						"The hit surface shares the view rotation and has no shear")
				var barb:int=r.bones.find("barb_l" if not hand else "barb_r")
				var tip:=bones[barb]*r.tip[barb]
				var physical:=Vector2(strokes[hand][-1][0],strokes[hand][-1][1])
				_check(physical.distance_to(tip)<.001,"Tip, trail and physical endpoint agree")
		for hand in 2:_check(stages[hand].size()>20,"A broad roll through the cutting sequence")
		print(style," sampled blade views ",stages[0].size(),"/",stages[1].size())


func _walls()->void:
	var r:=Rig.rig(3,true)
	var farthest:=0.
	for side:float in [-1.,1.]:
		for second in [false,true]:
			for height:float in [-28.,-13.,12.]:
				var s:=_stage()
				var target:=Vector2(53.*side,height)
				s.crush={"hit":.32,"follow":.215,"clock":.535 if second else .32,
					"lift":-height/59.,"x":target.x,"y":target.y,"tiles":[]}
				var bones:=Rig.solve(3,s,0.,Vector2.ZERO,side)
				var id:=r.bones.find("blade_r" if second else "blade_l")
				var tip:=bones[id]*Fracture.tip(r,3,second,false)
				farthest=maxf(farthest,tip.distance_to(target))
				_check(tip.distance_to(target)<.5,"Blade reaches rock on contact frame %s / %s"%[tip,target])
	print("B003 rock tip maximum error ",farthest)
