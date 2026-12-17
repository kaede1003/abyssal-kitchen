extends Control
## A folded leaf sweeps over the crease. The sheet narrows and changes its
## lighting as it turns. The hit areas belong to the newly exposed pages.
const Pen = preload("res://game/field/note_ink.gd")
const SPINE := Vector2(747,68)
const WIDTH := 567.0
const HEIGHT := 561.0
var toward := 1
var progress := 1.0
var _tween: Tween


func turn(direction: int) -> void:
	if _tween: _tween.kill()
	if not Game.settings.motion:
		hide()
		return
	toward = signi(direction)
	show()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_phase,0.0,1.0,.38)
	_tween.tween_callback(hide)


func _phase(value: float) -> void:
	progress = value
	queue_redraw()


func _draw() -> void:
	if progress<=0 or progress>=1: return
	var angle := progress*PI
	var spread := sin(angle)
	var alpha := smoothstep(0,.14,progress)*(1-smoothstep(.75,1,progress))
	var direction := 1 if cos(angle)*toward>=0 else -1
	var from := SPINE
	var reach := absf(cos(angle))*WIDTH
	var prev := from
	var down := Vector2(0,HEIGHT)
	var last := prev+down
	for i in range(1,27):
		var s := i/26.0
		var bow := spread*sin(s*PI*.77)
		var x := direction*(reach*s+16*bow)
		var top := from+Vector2(x,-26*bow)
		var bottom := from+Vector2(x,HEIGHT+10*bow)
		var quad := PackedVector2Array([prev,top,bottom,last])
		var shade := Color("704526")
		var paper := Color("fff2cd").lerp(Color("d4945b"),clampf((.2+.17*cos(s*TAU))*spread+.23*(1-s),0,1))
		draw_colored_polygon(Transform2D(0,Vector2(7,7))*quad,Color(shade,.21*alpha))
		draw_colored_polygon(quad,Color(paper,alpha))
		prev = top
		last = bottom
	draw_line(prev,last,Color(.49,.25,.14,.66*alpha),2)
	if reach>123:
		for i in 10:
			var p := from+Vector2(direction*reach*.18,87+i*38)
			var q := p+Vector2(direction*reach*(.46+.14*sin(i*3.7)), -6*spread)
			Pen.line(self,p,q,Color(.48,.26,.19,.14*alpha),2)
