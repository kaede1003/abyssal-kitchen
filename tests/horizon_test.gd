extends SceneTree
## Every distant plate must cover the entire viewport even at the extremal
## camera offsets. Check smooth crossing at the seams in world coordinates.
const View=preload("res://game/world/horizon.gd")
const Bays=preload("res://game/world/habitats.gd")
const Flow=preload("res://game/art/strata/currents.png")
var checks:=0
var errors:=0


func check(ok:bool,topic:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<=4:push_error(topic)


func _initialize()->void:
	var scenery:=View.new()
	var max_jump:=0.0
	for z in range(1,17):
		var frame:=View.PLATES[(z-1)/4].get_size()/2
		check(View.RIDGES[(z-1)/4].get_size()==frame*2,"Both parallax layers use the same atlas extents")
		var panel:=Rect2(frame*Vector2((z-1)%2,((z-1)/2)%2),frame)
		for u in [-1500,0,1500]:
			for v in [-1650,0,1650]:
				var src:=View.region(z,Vector2(u,v))
				check(panel.grow(-5).encloses(src),"Atlas pixels escape at %d"%z)
				check(src.size==View.VIEW*View.SCALE,"Every backdrop covers the full viewport")
	for seed_id in [42,113,18891]:
		scenery._seed=seed_id
		for climate in 8:
			scenery._sky=climate
			scenery._labels.clear()
			for z in range(1,17):
				var at:=Vector2(Bays.anchor(z,seed_id,climate))*20+Vector2(10,10)
				check(scenery.weights(at).get(z,0.0)>.51,"Only the native illustration should dominate its landmark")
			for x in [-21,-7,0,4,20]:
				var previous:Dictionary={}
				for j in range(-20,1621,2):
					var w:=scenery.weights(Vector2(x*20+10,j))
					var total:=0.0
					for key in w:
						total+=float(w[key])
						if not previous.is_empty():
							max_jump=maxf(max_jump,absf(float(w[key])-previous.get(key,0.0)))
					if not previous.is_empty():
						for key in previous:
							if not w.has(key):max_jump=maxf(max_jump,previous[key])
					check(is_equal_approx(total,1.0),"Uncovered region at %s"%Vector2i(x,j))
					previous=w
	check(max_jump<.23,"Excessive two-pixel jump in background weights")
	check(Flow.get_size()==Vector2(552,480),"All three fluid depth gradients fit")
	var image:Image=Flow.get_image()
	for j in image.get_height():
		for i in 40:
			check(image.get_pixel(i,j)==image.get_pixel(i+512,j),"Moving currents have a seam")
	print("HORIZON · %d checks | %d failed | maximum step %.3f" % [checks,errors,max_jump])
	quit(int(errors>0))
