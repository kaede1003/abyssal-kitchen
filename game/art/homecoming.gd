extends Node2D
## The hill is laid out in the same 1440 × 810 coordinates as the epilogue.
## All motion shares a single clock so pausing and replays hold an exact pose.
const HILL=preload("res://game/art/homecoming.png")
const LOOP:=24.0
const PETALS:=[Color("fffbdc"),Color("ffb2ae"),Color("fff2ad"),Color("ff8c7e")]
var chase:=preload("res://game/art/meadow_chase.gd").new()
var glider:Button
var prompt:="无尽航行"
var seconds:=0.
var sky:=preload("res://game/art/skywriting.gd").new()
var playhead:=0.


func pose(elapsed:float)->void:
	playhead=fposmod(elapsed,2.*LOOP)
	seconds=fposmod(playhead,LOOP) if Game.settings.motion else 2.5
	queue_redraw()


func _draw()->void:
	var angle:=seconds*TAU/LOOP
	draw_texture_rect(HILL,Rect2(0,0,1440,810),false)
	_lake(angle)
	_breeze(angle)
	sky.paint(self,playhead,Game.settings.motion)
	chase.paint(self,seconds)
	draw_set_transform(Vector2.ZERO)
	_flowers(angle)
	if Game.settings.motion:_cloud_trail()
	_flight(angle)


func _lake(a:float)->void:
	for i in 33:
		var pulse:=pow(maxf(0.,sin(a*(4+i%3)+i*24.341)),6.)
		if pulse<.08:continue
		var x:=804+(i*169)%182
		var y:=463+(i*37)%29
		var tint:=Color(1.,1.,.91,.83*pulse)
		var w:=roundf(pulse*8.)+1.
		draw_rect(Rect2(x-w,y,2.*w,2),tint)
		if i%4==0:draw_rect(Rect2(x,y-w*.54,2,w*1.08),tint)


func _breeze(a:float)->void:
	for i in 38:
		var p:=fposmod(a/TAU*(1+i%3)+i*.618034,1.)
		var h:=smoothstep(0.,.11,p)*(1.-smoothstep(.8,1.,p))
		var sway:=sin(a*(3+i%4)+i*1.42)
		var x:=roundf(521.+i*10.+558.*p+sway*39.)
		var y:=roundf(86.+(i*73)%383+198.*p+sin(a*4.+i)*22.)
		if i%4==0:
			var color:Color=PETALS[(i/4)%4]
			color.a=h*.91
			draw_rect(Rect2(x,y,6,2),color)
			draw_rect(Rect2(x+3,y+roundf(2.*sway),4,2),color)
		else:
			draw_rect(Rect2(x,y,3,3),Color(1.,1.,.77,h*(.66+.31*sway)))


func _flowers(a:float)->void:
	# Low clusters give the boots a foreground without hiding a seated face.
	for i in 62:
		var x:=694+(i*181)%764
		var y:=662+(i*47)%87
		var tall:=i%3==0
		var height:=16+(i*19)%27 if tall else 9+(i*17)%13
		var lean:=roundf(3.*sin(i*4.2)+height*.12*sin(5.*a+x*.018)+2.*sin(a*2.+i))
		var head:=Vector2(x+lean,y-height)
		var stem:=Color("609837") if i%3 else Color("368345")
		draw_line(Vector2(x,y),head,stem,2.)
		draw_line(Vector2(x,y-5),Vector2(x-6+lean,y-12),stem.lightened(.16),3.)
		if not tall:continue
		var tint:Color=PETALS[i%4]
		var half:=3+i%3
		for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_rect(Rect2(head+dir*half-Vector2(half,half)*.5,Vector2(half+1,half+1)),tint)
		draw_rect(Rect2(head-Vector2(2,2),Vector2(5,5)),Color("ffac2b"))


func _cloud_trail()->void:
	# The particles are sampled analytically. Seeking in a tape or toggling
	# reduced motion cannot leave stale particles on screen.
	for cue in [5.4,10.68]:
		var age:float=seconds-cue
		if age<0. or age>1.52:continue
		for i in 35:
			var u:=clampf((age-.013*i)/1.01,0.,1.)
			if u<=0. or u>=1.:continue
			var p:Vector2=chase.net_mouth.lerp(Vector2(787.+146.*sin(i*.91),208.),u)
			p.x+=sin(u*PI)*(56.*sin(i*.73+u*3.)-61.)
			p.y+=sin(u*PI)*(-78.+32.*cos(i*1.72))
			var radius:=(2.+3.*(1.+sin(i*21.)))*sin(u*PI)
			draw_circle(p+Vector2.DOWN*2.,radius,Color(.49,.8,1.,.55))
			draw_circle(p,radius,Color(1.,1.,.92,.92))
	for cue in [6.68,16.12]:
		var age:float=seconds-cue
		if age<0. or age>.97:continue
		var origin:=Vector2(950 if cue<8. else 898,245)
		for i in 17:
			var dir:=Vector2.from_angle(i*2.4)
			var p:=origin+dir*(23.+52.*sin(i*1.34))*sqrt(age)+Vector2(-30.,46.)*age
			_spark(p,1.-age)
	if seconds>16.14 and seconds<18.43:
		var carry:=smoothstep(16.14,16.37,seconds)*(1.-smoothstep(17.84,18.43,seconds))
		for i in 8:
			var u:=float(i)/7.
			var p:Vector2=chase.butterfly+Vector2(9.+u*25.,5.-u*14.+sin(seconds*9.+i)*3.)
			draw_circle(p,(7.-4.*u)*carry,Color(.99,1.,.97,.86*carry))
	if seconds>17.95 and seconds<20.3:
		for i in 5:
			var a:=seconds-17.95-i*.28
			if a<=0. or a>.8:continue
			_spark(chase.crown+Vector2((-1. if i%2 else 1.)*(22.+a*17.),-11.-27.*a),sin(a*PI/.8))


func _spark(p:Vector2,strength:float)->void:
	var r:=roundi(6.*strength)
	var tint:=Color(1.,.97,.68,.96*strength)
	draw_rect(Rect2(p.x-r,p.y-1,r*2,2),tint)
	draw_rect(Rect2(p.x-1,p.y-r,2,r*2),tint)


func _flight(angle:float)->void:
	if not is_instance_valid(glider):return
	var active:=glider.is_hovered() or glider.has_focus()
	var p:=Vector2(1365.+(6. if active else 0.),737.+sin(angle*6.)*4.)
	var edge:=Color("143e5a")
	for i in 11:
		var u:=i/10.
		var dot:=p+Vector2(-36.-u*135.,12.+u*25.-sin(u*TAU)*4.)
		draw_circle(dot,1.9,Color(1.,1.,.85,1.-u*.8))
	var path:=PackedVector2Array([p+Vector2(-38,-6),p+Vector2(23,-22),p+Vector2(-6,21),p+Vector2(-16,6)])
	draw_colored_polygon(path,edge)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-30,-5),p+Vector2(16,-18),p+Vector2(-15,3)]),Color("fff9de"))
	draw_colored_polygon(PackedVector2Array([p+Vector2(-12,5),p+Vector2(16,-17),p+Vector2(-6,15)]),Color("ffcc76"))
	var text:=L10n.t(prompt)
	var font:=sky.FONT
	var size:=L10n.fit(font,text,145.,20)
	var at:=p+Vector2(-48.-font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x,5.)
	draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,6,edge)
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("ffdf78") if active else Color("fffcec"))
