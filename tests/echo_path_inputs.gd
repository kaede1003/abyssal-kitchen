extends RefCounted
## One 60 Hz frame. Only pilot controls; shelving, sight, lamp range,
## overheating, oxygen and the old shaft all belong to the live dive.
const Pilot=preload("res://tests/vault_chapter_inputs.gd")
const DT:=1./60.


static func step(d,_site:Dictionary,_choice:=0)->void:
	d.jet_held=false
	var e=d.convoy.part
	if d.convoy.stage!=2 or not d.convoy.detour or not e.active():
		d.advance(DT)
		return
	var end:Vector2=e.goal()
	var load_pos:Vector2=e.load_at()
	var delta:Vector2=end-d.actor
	var side:int=e.call_side()
	if e.can_brace(d) and "--unbraced" not in OS.get_cmdline_user_args():
		d.advance(DT,0,false,false,Vector2.UP)
		return
	if e.moored() and e.near(d,end):
		if e.task.step==1:
			if e.whale():
				if d.facing==side:Pilot.press(d,KEY_L)
				d.advance(DT,side)
			else:d.advance(DT,0,false,false,Vector2.RIGHT*side)
		else:
			Pilot.press(d)
			d.advance(DT)
		return
	if not e.moored():
		if not e.near(d,load_pos,48.):
			if e.task.step==3 and absf(d.actor.x-e.anchor.x)<7 and d.actor.y>load_pos.y+1.3:
				d.advance(DT,0,false,true)
			else:Pilot.walk(d,load_pos)
			return
		var next:float=e.gate()
		if is_finite(next) and next-e.task.pos<24. and int(e.task.dim)!=e.mask_at(next):
			Pilot.press(d,KEY_L)
	if e.task.step==2:
		if absf(delta.x)>4.6:Pilot.walk(d,Vector2(end.x,d.actor.y))
		elif delta.y< -2.:
			d.jet_held=d.vel.y> -100.
			if d.grounded and d.jet_fuel<.05:Pilot.press(d,KEY_SPACE)
			d.advance(DT,0,false,false,Vector2.UP)
		else:d.advance(DT)
	elif e.near(d,end,17.):d.advance(DT)
	else:
		if d.wet() and delta.y< -6.:d.jet_held=d.vel.y> -90.
		Pilot.walk(d,end)
