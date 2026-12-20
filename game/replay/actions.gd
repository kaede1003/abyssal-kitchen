extends RefCounted
## Files contain data only. No NodePaths, arbitrary method calls or system input.
## Physical keys and pointers enter this window only, at 1440x810 canvas coordinates.
const Dive=preload("res://game/replay/dive_track.gd")
const Story=preload("res://game/replay/story_track.gd")
const BLOCKED:=[KEY_F8,KEY_F11,KEY_F5,KEY_F1,KEY_ESCAPE,KEY_META,KEY_ALT,KEY_CTRL]


static func _coordinate(v:Variant)->bool:
	return (v is int or v is float) and is_finite(v) and absf(v)<32768.


static func _key(k:Variant)->bool:
	return k is int and k>0 and k<KEY_UNKNOWN and k not in BLOCKED


static func valid(phase:String,op:String,a:Array)->bool:
	match op:
		"d","dive","recall":return phase=="dive" and Dive.valid(op,a)
		"hold","back":return a.is_empty()
		"story":return Story.accepts(phase,a)
		"key":return a.size()==1 and _key(a[0])
		"press":
			return a.size()==4 and _key(a[0]) and a[1] is bool and a[2] is bool and a[3] is int and a[3]>=0 and a[3]<=0x10ffff
		"button":
			return a.size()==4 and _coordinate(a[0]) and _coordinate(a[1]) and a[2] in [1,2,3,4,5,6,7] and a[3] is bool
		"move":return a.size()==2 and _coordinate(a[0]) and _coordinate(a[1])
	return false


static func capture(sink,e:InputEvent)->void:
	if e is InputEventKey:
		if not _key(e.keycode) or e.meta_pressed or e.alt_pressed or e.ctrl_pressed or e.echo:return
		sink.event("press",[e.keycode,e.pressed,e.shift_pressed,e.unicode])
	elif e is InputEventMouseButton and e.button_index in [1,2,3,4,5,6,7]:
		sink.event("button",[e.position.x,e.position.y,e.button_index,e.pressed])
	elif e is InputEventMouseMotion:
		sink.event("move",[e.position.x,e.position.y])


static func apply(deck,op:String,a:Array)->bool:
	var screen=deck.main.screen
	match op:
		"dive":return Dive.command(screen,a)
		"story":return Story.command(screen,deck.main.phase,a)
		"back":
			if screen.has_method("handle_back"):screen.handle_back()
		"key":
			var key:=InputEventKey.new()
			key.keycode=int(a[0])
			key.pressed=true
			screen._unhandled_input(key)
		"press":
			var key:=InputEventKey.new()
			key.keycode=int(a[0])
			key.pressed=a[1]
			key.shift_pressed=a[2]
			key.unicode=a[3]
			deck.send_input(key)
		"move","button":
			var p:=Vector2(a[0],a[1])
			var e:InputEventMouse
			if op=="move":
				var motion:=InputEventMouseMotion.new()
				motion.relative=p-deck.pointer if deck.pointer.is_finite() else Vector2.ZERO
				e=motion
			else:
				var button:=InputEventMouseButton.new()
				button.button_index=int(a[2])
				button.pressed=a[3]
				var bit:=1<<(button.button_index-1)
				if button.pressed:deck.buttons|=bit
				else:deck.buttons&=~bit
				e=button
			e.button_mask=deck.buttons
			deck.pointer=p
			e.position=p
			e.global_position=p
			deck.send_input(e)
		_:return false
	return true
