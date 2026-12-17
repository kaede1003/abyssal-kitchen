extends Control
## No save files. Capture with -- out=/tmp/chart from a windowed run, or
## omit the argument to exercise every ship, climate and navigation gate.
const UI=preload("res://game/ui/ui.gd")
const Chart=preload("res://game/screen/chart.gd")
const Comic=preload("res://game/screen/comic.gd")
const Light=preload("res://game/ui/chart_light.gd")
const Records=preload("res://game/field/records.gd")
const Nav=preload("res://game/core/navigation.gd")
var out:=""
var failed:=0
var total:=0


func check(yes:bool,reason:String)->void:
	total+=1
	if not yes:
		push_error(reason)
		failed+=1


func snap(tag:String)->void:
	if out.is_empty():return
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(out.path_join(tag+".png"))==OK,"Cannot capture "+tag)


func mount_view(view:Control)->void:
	UI.place(self,view,UI.RECT)
	view.set_process(false)


func hide_view(view:Control)->void:
	remove_child(view)
	view.queue_free()


# Add "geometry" to the user arguments to sample crossings over three full
# minutes of natural orbital motion. This uses actual projected locations.
func check_layout(chart:Control)->void:
	var when:float=Game.s.solar.time
	for zoom in [.8,1.,1.4,2.35]:
		chart.sector.zoom=zoom
		var clear:=true
		for frame in 700:
			Game.s.solar.time=frame*.273
			chart._update_ship()
			var labels:Array[Rect2]=[]
			for i in Nav.ORBITS:
				var p:Vector2=chart.sector.planet(i)
				if p.x<0 or p.y<53 or p.x>1440 or p.y>700:continue
				var tag:Rect2=chart._callout(i,labels)
				clear=clear and UI.RECT.encloses(tag) and not tag.has_point(chart.selected_ship.position)
				for other in labels:
					clear=clear and not other.intersects(tag)
				for j in Nav.ORBITS:
					clear=clear and not tag.has_point(chart.sector.planet(j))
				labels.append(tag)
		check(clear,"Overlapping labels at zoom "+str(zoom))
	Game.s.solar.time=when
	chart._focus()
	chart._tick(0.)


func _ready()->void:
	Game.test_mode=true
	Game.settings.autopause=false
	Game.settings.master=0.
	Game.settings.motion=true
	Game.settings.hints=true
	theme=UI.make_theme()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out=arg.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(out)
	Game.s=Game._initial("endless",47961)
	Game.playing=true
	Game.s.phase="space"
	Game.prepare_routes()
	var s:=Game.s
	var chart:=Chart.new()
	mount_view(chart)
	chart._focus()
	if "geometry" in OS.get_cmdline_user_args():check_layout(chart)
	for hull in 5:
		Records.hull_info(s,hull)
		var ship:=Records.gear_of(hull)
		s.fuel=s.max_fuel
		chart._refresh()
		check(chart.tank.tooltip_text.ends_with("/ %d"%ship.fuel),"Hull capacity")
		for climate in 8:
			var info:=Light.forecast(s,{"climate":climate})
			var record:Dictionary=Records.db().skies[climate]
			check(info.sky==record.name and info.module==record.module,"Weather equipment")
			check(info.safe==(climate==0 or ship.guard==climate),"Hull protection")
		check(Light.forecast(s,{}).index==0,"Legacy destination defaults to clear weather")
		s.guards["3"]=true
		check(Light.forecast(s,{"climate":3}).safe,"Installed protection")
		s.guards.erase("3")
		if hull==3:
			chart._tick(.01)
			await snap("honey-11")
	Records.hull_info(s,4)
	s.fuel=12
	s.burn_debt=97
	s.prepaid=3
	var charge:=Nav.charge(s,Nav.GATE)
	chart._refresh()
	chart.pointer=chart.sector.planet(3)
	chart._tick(0.0)
	check(not chart.home.visible,"Prepaid trip locks return to surface")
	check(chart.fuel_plate.size.y>=100,"Keep prepaid text in the fuel group")
	check(chart.gate.tooltip_text.ends_with(str(charge)),"Adjusted gate quote")
	check(chart.hover==3,"Climate destination")
	await snap("prepaid-14")
	if not out.is_empty():
		var old:int=s.routes[3].climate
		for sky in 8:
			s.routes[3].climate=sky
			chart.pointer=chart.sector.planet(3)
			chart._tick(0.0)
			await snap("sky-%d"%sky)
		s.routes[3].climate=old
	s.prepaid=0
	s.fuel=0
	chart._refresh()
	chart._gate()
	chart.overlay.queue_redraw()
	check(is_instance_valid(chart.confirm),"Gate confirmation")
	await snap("gate-low")
	chart.handle_back()
	check(chart.confirm==null and not Nav.busy(s),"Dismissal preserves orbit")
	s.fuel=s.max_fuel
	s.burn_debt=97
	chart._refresh()
	chart._gate()
	chart.overlay.queue_redraw()
	await snap("gate-confirm")
	var remaining:int=s.fuel-Nav.charge(s,Nav.GATE)
	chart._jump()
	check(s.fuel==remaining and s.flight.target==Nav.GATE,"Apply actual jump price once")
	chart._tick(1.55)
	await snap("gate-jump")
	chart._tick(2.4)
	check(chart.action.visible and s.solar.home==-1,"New system can land")
	check(chart.fuel_plate.size.y<80,"Prepaid note clears on jump")
	chart._tick(.01)
	await snap("gate-arrival")
	var ship_name:String=s.ship_name
	var climate:int=s.routes[s.flight.at].climate
	chart._land()
	check(s.phase=="landing" and s.ship_name==ship_name and s.climate==climate,"Arrival keeps hull and route climate")
	hide_view(chart)
	var flight:=Comic.new()
	mount_view(flight)
	flight._process(1.7)
	await snap("landing")
	flight._next()
	check(flight.stage=="summary","Arrival report")
	await snap("summary")
	flight._next()
	check(s.phase=="base","Return to playable restaurant")
	hide_view(flight)
	s.phase="ending"
	var depart:=Comic.new()
	mount_view(depart)
	depart._process(2.)
	await snap("depart")
	depart._next()
	check(s.phase=="space","Takeoff returns to orbital chart")
	hide_view(depart)
	print("CHART UI · %d / %d  |  %d failed"%[total-failed,total,failed])
	await Sound.shutdown()
	get_tree().quit(1 if failed else 0)
