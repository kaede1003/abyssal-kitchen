extends "res://tests/reef_endurance.gd"
## A full, unscaled siege. The two epilogues share the same real split
## checkpoint. Both are decided through the player's drill or weapon.
var tape:=preload("res://game/replay/capture.gd").new()
var title:="负城巨螯 · 入城与破螯"


func _next(phase:String,label:String)->void:
	if not tape.part.is_empty():
		print("SEGMENT ",tape.part.title," ",tape.part.ticks," ",tape.part.events.size())
		if not check(tape.seal(),"Seal "+tape.failed):return
	if not check(tape.begin(phase),"Start "+label):return
	tape.part.title=label
	Game.replay_sink=tape if phase=="dive" else null


func spawn()->void:
	_next("dive",title)
	title="沉城之战 · 破甲与放生"
	mount()


func _receipt(label:String)->void:
	_next("base",label)
	tape.part.ticks=180


func run()->void:
	if not check(args.has("output") and args.has("snapshots"),"Use --output and --snapshots"):return
	Game.settings.motion=true
	args.end="0"
	super.run()
	if failures:return
	_receipt("携潮灵返航")
	d.free()
	var source:=FileAccess.open(out_path.path_join("end.bin"),FileAccess.READ)
	if not check(source!=null,"Preserved fork"):return
	var state:Dictionary=source.get_var(false)
	source.close()
	if not check(Game.storage.write(1,state,true) and Game.read_slot(1) and not Game.storage.recovered,"Same last decision"):return
	title="另一种选择 · 取材"
	spawn()
	var h=d.reef.parts[3]
	var order:Dictionary=h.site.duplicate()
	order.pick=1
	for i in 2000:
		if h.task.get("returning",false) or d.hp<=0.:break
		Driver.step(d,order)
	if not check(h.task.get("choice",-1)==1 and d.hp>0.,"Alternative finish"):return
	for i in 356:d.advance(DT)
	key(KEY_R)
	key(KEY_ENTER)
	for j in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	if not check(Game.s.phase=="base" and Game.s.world.atlas.reef["3"].choice==1,"Landed with the alternate outcome"):return
	_receipt("取材返航")
	check(tape.export_to(args.output,"负城巨螯 · 完整攻防与两种结局"),"Export "+tape.failed)
	print("REEF REPLAY ",args.output," · ",tape.writer.info.total)
