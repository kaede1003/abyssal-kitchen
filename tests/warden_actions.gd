extends "res://tests/warden_pursuit.gd"
## Inspect the same compressed textures and joint selection used in live
## combat. B002 and B003 have their own model-specific coverage.
const Rig=preload("res://game/world/warden_rig.gd")
const Art=preload("res://game/world/warden_actions.gd")
const Travel=preload("res://game/world/warden_traversal.gd")
var cels:=0


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var covered:={}
	for stem in Art.Sheet.DATA:
		var n:=int(stem.substr(1,3))
		covered[n]=true
		var part:String=stem.substr(5)
		var r:=Rig.rig(n,true)
		var idx:=r.bones.find(part)
		var layer:=r.skins.find_custom(func(skin):return skin.root==idx and skin.cel==stem)
		if not check_part(layer>=0,"Missing animated layer "+stem):continue
		var skin=r.skins[layer]
		var strip:Texture2D=skin.views
		if not check_part(strip!=null,"Not imported "+stem):continue
		_check_strip(stem,strip)
		_sample_move(n,r,part,idx)
	check(covered.size()==15 and covered.has(111),"14 species and the second wolf")
	await Sound.shutdown()
	print("WARDEN ACTIONS · ",cels," cels · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func check_part(ok:bool,caption:String)->bool:
	check(ok,caption)
	return ok


func _check_strip(stem:String,strip:Texture2D)->void:
	var im:=strip.get_image()
	if im.is_compressed():im.decompress()
	var frames:int=Art.Sheet.DATA[stem][0]
	var found:={}
	var sheet:=Rect2i(Vector2i.ZERO,im.get_size())
	for i in frames:
		var bounds:=Rect2i(Art.frame(stem,i))
		check(sheet.encloses(bounds),"Cell inside sheet "+stem)
		var view:=im.get_region(bounds)
		var ink:=view.get_used_rect()
		check(ink.get_area()>150 and Rect2i(Vector2i.ZERO,bounds.size).grow(-1).encloses(ink),"No clipped edge "+stem)
		var fingerprint:=hash(view.get_data())
		check(not found.has(fingerprint),"Distinct angles "+stem)
		found[fingerprint]=true
		cels+=1
	if Art.Sheet.SOCKETS.has(stem):
		check(Art.Sheet.SOCKETS[stem].size()==2*frames,"Per-frame light socket "+stem)


func _sample_move(n:int,r,part:String,id:int)->void:
	var no:=11 if n==111 else n
	var reached:={}
	for face in [-1.,1.]:
		var m:={"p":Vector2(88.,72.),"hp":100,"total":100,"state":"idle"}
		var g:=Travel._state(m,no)
		g.grounded=true
		for frame in 61:
			var t:=frame/60.
			var u:=sin(t*PI)
			var s:={"q":u if frame<=30 else 0.,"hit":u if frame>30 else 0.,
				"walk":0.,"spin":0.,"open":0.,"gait":g,"height":m.p.y,"x":m.p.x,"turn":frame}
			var number:=Art.sample(n,part,s,t)
			reached[number]=true
			check(number>=0 and number<Art.Sheet.DATA[Art.key(n,part)][0],"Frame in range")
			if n==14:continue
			var bones:=Rig.solve(n,s,t,m.p,face)
			var xf:=Art.mount(n,r,bones,id)
			check(xf.is_finite() and signf(xf.determinant())==-face,"Facing "+part)
			check(absf(xf.x.dot(xf.y))<.0001 and absf(xf.x.length()-xf.y.length())<.0001,"No shear "+part)
			if n==4:
				var toe:int=r.feet[id][1]
				var finger:Vector2=r.tip[toe]
				check((xf*(finger-r.pivot[id])).distance_to(bones[toe]*finger)<.001,"Knuckles rest on real contacts")
			else:check(xf.origin.distance_to(bones[id]*r.pivot[id])<.001,"Hinge remains attached")
	check(reached.size()>=12,"Uses a range of actual cels in the action "+part)
