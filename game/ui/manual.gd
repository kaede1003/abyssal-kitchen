extends Control
## Six illustrated reminders per spread. Only the marked words in the copy
## are keys or controls. All controls remain usable while the tree is paused.
signal closed
signal turned(index: int)
const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Pen = preload("res://game/field/note_ink.gd")
const Leaf = preload("res://game/field/note_folio.gd")
const Sketch = preload("res://game/ui/manual_sketch.gd")
const BOOK = preload("res://game/field/images/field-notes.png")
const NAMES := ["下井与生存","餐厅与委托","维修与航行","沿岸炉火"]
const TABS := ["下井","餐厅","航行","炉火"]
const TITLES := ["补给与回收","客人带来的消息","下一颗星球","守灶、回信与工艺"]
const LESSONS := [
	[
		["移动与喷气", "@A / D@ 左右移动，@空格@ 跳跃。", "@W@ 收绳，按住 @F@ 喷气，落地充能。"],
		["凿开岩层", "@左键@ 朝光标钻，按住 @S@ 向下凿。", "涉毒水会掉血，三级面具能隔绝。"],
		["主手与副手", "@右键@ 攻击，按住 @K@ 自动瞄准攻击。", "@C@ → @X@ 配装，@R@ 镶嵌。@Q@ 换枪，@T@ 装填。"],
		["随身补给", "@1@ 医疗包　@2@ 氧气罐　@3@ 爆破弹", "咬影犬露齿时按 @L@ 降光或 @W@ 收绳。"],
		["勘察与拾取", "@Tab / M@ 查看地图，@G@ 打开图鉴。", "按 @E@ 采收、拾取、开箱、拉杆或交易。"],
		["返回地表", "按 @R@ 再按 @回车@，物资自动入仓。", "阵亡后再下井，按 @E@ 捡回遗失包。"]
	],[
		["选定招牌菜", "@A / D@ 选菜，@空格@ 开店。","地表按 @8@ 找鲜味，@7/8/9/0@ 预订。"],
		["接单上菜", "按 @空格@ 接最急的一单。", "按 @1 – 6@ 或点击客单，指定座位。"],
		["送茶与加速", "@T@ 送茶，延长耐心，每晚一次。", "@X@ 切换一、二、三倍速。"],
		["星酵与情报", "三位食客、一份当日鲜味，换一份星酵。", "首条情报只需招待三位食客。"],
		["迎接星际客人", "在地表按 @2@，给餐厅装上机库。", "第 3 条情报来自星际客人。"],
		["交货与交易", "白天按 @5@，在航行日志里交货领赏。", "带货返航，接待商人后按 @3@ 买燃料。"]
	],[
		["地表整备", "@A / D@ 换井口，@V@ 机库，@1@ 强化装备。", "@C@ 人物　@B@ 背包　@H@ 勋章　@G@ 图鉴"],
		["找到古门", "集齐 3 条情报，下井按 @M@ 找古门。", "按 @1@ 加长绳，@U@ 升钻头、面具和喷气。"],
		["修复飞船", "首领甲核可在 @4@ 修船，或打造钻头。", "次日可再战，古门守卫守着地心焰。"],
		["提炼燃料", "在船坞用 1 份星酵提炼 2 格燃料。", "故事模式下，启航会预扣 3 格燃料。"],
		["转让旧店", "换星着陆时，店面和设施一起转让。", "装备、库存和星币随船带走。"],
		["飞向群星", "通关后进入无尽模式。星门通往新星系。", "点选行星，抵达轨道按 @L@ 降落。"]
	],[
		["沿岸矿区", "白天 @Q / E@ 换矿区，或按 @M@ 选区。", "洞道、遗灶与失物留在各矿区。"],
		["复燃遗灶", "遗迹开箱后点击炉心或按 @Y@ 点火。", "击退两波并应对两次机关，每轮保存。"],
		["反击与连击", "敌人蓄力亮金光时近战点按可反击。", "短时间三连击破，立即补充喷气。"],
		["深井饭盒", "复燃足够遗灶，备菜页亮起信封徽章。", "端上当日鲜味，次日按 @M@ 读回信。"],
		["回响碑与失物", "按 @M@ 查回响碑、旧灶菜谱与失物。", "在失物记录中点击矿区标签即可前往。"],
		["舰载工艺", "点亮航灯后按 @T@ 研究，换星保留。", "同舱免费换装，@Q / E@ 换本区原料。"]
	]
]
# Reuse the same six illustrations and physical page turns for both inputs.
const PAD_LESSONS := [
	[
		["移动与喷气","@左摇杆@ 移动，上推收绳，下推钻地。","@A@ 跳跃，按住 @LB@ 喷气，落地充能。"],
		["凿开岩层","@右摇杆@ 瞄准，按住 @LT@ 钻岩。","液体中下推 @左摇杆@ 潜水。"],
		["主手与副手","@RT@ 射击，松开右摇杆自动瞄准。","@Y@ 换枪，@RB@ 装填，@按右杆@ 切换射法。"],
		["随身补给","十字键 @左@ 医疗包　@右@ 氧气罐","十字键 @下@ 爆破弹　@上@ 降光"],
		["勘察与拾取","@X@ 采收、开箱、拉杆或交易。","@Back@ 地图，@按左杆@ 人物，@X@ 进入武装。"],
		["返回地表","@B@ 申请返航，@A@ 确认，@B@ 取消。","阵亡后再下井，按 @X@ 捡回遗失包。"]
	],[
		["选定招牌菜","十字键 @左 / 右@ 选菜，@A@ 开张。","@LB / RB@ 换经营方式，@X@ 切换备选。"],
		["接单上菜","@A@ 接最急的一单，烹好后自动上菜。","@左摇杆@ 指向客单，@A@ 指定座位。"],
		["送茶与加速","@X@ 敬茶，延长耐心，每晚一次。","@Y@ 切换常速和双倍速。"],
		["星酵与情报","三位食客、一份当日鲜味，换一份星酵。","首条情报只需招待三位食客。"],
		["迎接星际客人","地表按 @RB@，向右翻到餐厅设施。","安装机库，请星际客人带来末条情报。"],
		["常客与货单","开张前按 @Y@ 看常客簿，@A@ 留座。","无尽航行中，日志内按 @Y@ 查星港货单。"]
	],[
		["地表整备","@左摇杆@ 移光标，@A@ 点选，@B@ 返回。","@十字键@ 收起光标，@A@ 下井或营业。"],
		["找到古门","地表 @RB@ 强化绳索，@LB@ 升级钻头。","地表 @X@ 背包，@Y@ 人物，@Start@ 暂停。"],
		["修复飞船","地表按 @RB@，翻到维修船坞。","甲核可修船或造钻头，次日可再战。"],
		["提炼燃料","船坞内用 1 份星酵提炼 2 格燃料。","故事模式启航预扣 3 格燃料。"],
		["转让旧店","换星着陆时，店面和设施一起转让。","装备、库存和星币随船带走。"],
		["飞向群星","十字键 @左 / 右@ 选星，@A@ 飞往目标。","@LB / RB@ 回应来讯，入轨后 @X@ 降落。"]
	],[
		["沿岸矿区","地表 @十字键上下@ 换区，@按左杆@ 开手记。","手记 @LB / RB@ 翻页，@左摇杆@ 点区直达。"],
		["复燃遗灶","开箱后站近炉心，按住 @LB@ 再按 @X@。","击退两波并应对两次机关，每轮保存。"],
		["反击与连击","蓄力亮金光时近战点按 @RT@ 反击。","短时间三连击破，立即补充喷气。"],
		["深井饭盒","复燃足够遗灶，备菜页亮起信封徽章。","端上当日鲜味，次日 @按左杆@ 读回信。"],
		["回响碑与失物","手记查回响碑、失物标签与旧灶菜谱。","航灯和遗灶自由探索，离星看黑匣子。"],
		["舰载工艺","地表 @按右杆@ 开工艺板，@LB / RB@ 换料。","@A@ 研究，@Y@ 换装，随船跨星保留。"]
	]
]
var gamepad:=false
var chapter := 0
var resume_pause := false
var _paper: Control
var _detail: Control
var _fold: Leaf
var _tabs: Array[Button] = []
var _tween: Tween


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	Ink.tint(self,Rect2(0,621,1440,189),Color("060b1891"),true)
	for i in TABS.size():
		var tab := Ink.key(self,Rect2(22,158+i*116,119,75),_turn.bind(i),
			NAMES[i]+"    "+str(i+1),_bookmark.bind(i))
		tab.name = "Chapter%d" % i
		_tabs.append(tab)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.texture = BOOK
	UI.place(self,art,Rect2(77,18,1344,756))
	_paper = UI.layer(self)
	_paper.draw.connect(_draw_ink)
	_paper.draw.connect(_draw_sketches.bind(_paper,false))
	# Only the reduced portrait and hull sheets benefit from filtering.
	# Key legends and enlarged inventory pixels keep their crisp edges.
	_detail = UI.layer(self)
	_detail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var detail_mat := ShaderMaterial.new()
	detail_mat.shader = preload("res://game/art/pixel_crisp.gdshader")
	_detail.material = detail_mat
	_detail.draw.connect(_draw_sketches.bind(_detail,true))
	_fold = Leaf.new()
	UI.place(self,_fold,UI.RECT)
	Ink.key(self,Rect2(1095,62,60,58),_step.bind(-1),"上一章    ←",_arrow.bind(-1)).name="Prev"
	Ink.key(self,Rect2(1254,62,60,58),_step.bind(1),"下一章    →",_arrow.bind(1)).name="Next"
	var controls:=UI.button(self,"",Rect2(219,65,157,54),_toggle_device,"bare")
	controls.name="Controls"
	UI.tip(controls,"切换手柄与键鼠说明    X")
	var hint := "返回暂停菜单" if resume_pause else "收起手册"
	Ink.key(self,Rect2(1343,55,54,54),closed.emit,hint+"    Esc / F1",_close).name="Close"
	_refresh(false)


func _bookmark(b: Button, i: int) -> void:
	Pen.bookmark(b,i,TABS[i],chapter==i)


func _arrow(b: Button, direction: int) -> void:
	var tone := Pen.CORAL if b.is_hovered() else Pen.BODY
	var mid := b.size*.5
	var dx := Vector2(direction*(18 if b.is_hovered() else 14),0)
	Pen.arrow(b,mid-dx,mid+dx,2.7,tone)


func _close(b: Button) -> void:
	var p := Vector2(27,27)
	b.draw_circle(p+Vector2(0,3),23,Color("69341b"))
	b.draw_circle(p,22,Color("ffcd70"))
	b.draw_circle(p,19,Color("ba4525") if b.is_hovered() else Color("844026"))
	for i in [-1,1]:
		var v := Vector2(7,7*i)
		b.draw_line(p-v,p+v,Pen.PAPER,3.5,true)


func _toggle_device()->void:
	gamepad=not gamepad
	_refresh(false)


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.keycode:
		KEY_X: _toggle_device()
		KEY_LEFT,KEY_A: _step(-1)
		KEY_RIGHT,KEY_D: _step(1)
		KEY_TAB: _step(-1 if e.shift_pressed else 1)
		KEY_1,KEY_2,KEY_3,KEY_4: _turn(e.keycode-KEY_1)
		_: return
	Sound.fx("select")
	get_viewport().set_input_as_handled()


func _step(step: int) -> void:
	_turn(posmod(chapter+step,TABS.size()),step)


func _turn(to: int, direction := 0) -> void:
	if chapter==to: return
	var last := chapter
	chapter = to
	_refresh(true)
	_fold.turn(direction if direction else chapter-last)
	turned.emit(chapter)


func _lessons()->Array:
	var notes:Array=(PAD_LESSONS if gamepad else LESSONS)[chapter]
	var copy:Array=notes.duplicate(true)
	if Game.s.get("world",{}).has("atlas"):
		if chapter==0:
			copy[4][1]="@X@ 互动，@LB + X@ 点燃开箱后的遗灶。" if gamepad else "@E@ 互动，开箱后按 @Y@ 挑战遗灶。"
			if not gamepad:copy[4][2]="@Tab@ 地图，@G@ 图鉴，@L@ 调节灯光。"
		elif chapter==2:
			var stranded:bool=Game.s.mode=="story" and Game.s.world.atlas.required
			if gamepad:
				copy[0][2]="@十字键上下@ 换矿区，@按左杆@ 看航灯。"
				copy[2][2]="@按右杆@ 研究工艺，黑匣子记录主线。" if stranded else "@按右杆@ 研究工艺，点亮航灯解锁新等级。"
			else:
				copy[0][2]="@Q / E@ 换矿区，@M@ 航灯，@T@ 舰载工艺。"
				copy[2][2]="@P@ 黑匣子查返航线索，@Z@ 制作遗物。" if stranded else "@P@ 星闻与寻访，@Z@ 制作遗物。"
		if chapter==3 and Game.s.world.get("journey",false):
			copy[0][2]="地表点沉城，@LB / RB@ 试配，@X@ 装配。" if gamepad else "@8@ 逐潮纪，@7@ 沉城，@6@ 战备。"
			copy[5][2]="@按左杆@ 后按 @X@ 翻航记，@按左杆@ 看专列。" if gamepad else "@F@ 航记，@X@ 装卸挂件，@9@ 夜航专列。"
			copy[4]=["航线与遗藏","@按左杆@ 后按 @Y@，翻到寻访。" if gamepad else "@P@ 寻访本区遗藏，地表 @R@ 领奖。","三段航向可选救援或修复现场。" if Game.s.mode=="story" else "星闻指向两封来信和本星终章。"]
	if chapter!=1:return copy
	if Game.s.get("world",{}).has("continent"):
		copy[2][2]="@Y@ 切换一、二、三倍速。" if gamepad else "@X@ 切换一、二、三倍速。"
		if not gamepad:
			copy[0][2]="@Q / E@ 换经营方式，@J@ 打开常客簿。"
			copy[5][2]="无尽航行中，日志内按 @F@ 查星港货单。"
	else:
		copy[3]=["星酵与情报","每 3 位满意食客带来 1 份星酵。","当晚达标还能打听 1 条情报。"]
		if gamepad:
			copy[0][2]="@X@ 切换备选菜单。"
			copy[5]=["交货与交易","地表航行日志中可交货领赏。","商人来过后，去补给站买燃料。"]
		else:copy[5][2]="商人来过后，按 @3@ 去补给站买燃料。"
	return copy


func _refresh(animate: bool) -> void:
	_paper.accessibility_name = ("手柄手册  " if gamepad else "随船手册  ")+NAMES[chapter]
	var content := PackedStringArray()
	for note in _lessons():
		content.append("　".join([L10n.t(note[0]),L10n.t(note[1]),L10n.t(note[2])]).replace("@",""))
	_paper.accessibility_description = "\n".join(content)
	_paper.queue_redraw()
	_detail.queue_redraw()
	if _tween: _tween.kill()
	if animate and Game.settings.motion:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _tabs.size():
		var x := 5.0 if chapter==i else 22.0
		if animate and Game.settings.motion:
			_tween.tween_property(_tabs[i],"position:x",x,.26)
		else:
			_tabs[i].position.x=x
		_tabs[i].queue_redraw()


func _origin(i: int) -> Vector2:
	return Vector2(300 if i<3 else 920,183+(i%3)*160)


func _draw_sketches(c: Control, fine: bool) -> void:
	for i in 6:
		var reduced := (chapter==0 and i<2) or (chapter==1 and i==0) or (chapter==2 and i in [0,1,5]) or (chapter==3 and i==0)
		if reduced==fine:
			Sketch.draw(c,_origin(i)+Vector2(-82,32),chapter,i)


func _draw_ink() -> void:
	var c := _paper
	var color := Color(Pen.TABS[chapter])
	Pen.text(c,Vector2(230,103),"手柄手册" if gamepad else "随船手册",200,33,Pen.TEAL)
	Pen.line(c,Vector2(229,111),Vector2(371,107),Color(color,.64),2.2)
	Pen.text(c,Vector2(783,103),TITLES[chapter],302,30,Pen.TEAL)
	Pen.text(c,Vector2(1154,100),"%d / %d" % [chapter+1,TABS.size()],100,23,Pen.BODY,UI.CENTER)
	c.draw_set_transform(Vector2(605,94),-.047)
	Pen.brush(c,Rect2(-89,-23,178,47),color)
	Pen.text(c,Vector2(-84,8),NAMES[chapter],168,23,Pen.PAPER,UI.CENTER)
	c.draw_set_transform(Vector2.ZERO)
	for x in [163,784]:
		Pen.line(c,Vector2(x,132),Vector2(x+524,130),Color(Pen.FADED,.43),1.6)
	var lessons:=_lessons()
	for i in 6:
		var note: Array = lessons[i]
		var p := _origin(i)
		var length := minf(380.,UI.FONT.get_string_size(L10n.t(note[0]),0,-1,26).x)
		Pen.brush(c,Rect2(p.x-5,p.y-12,length+15,19),Color(Pen.AMBER,.37))
		Pen.text(c,p,note[0],384,26,Pen.INK)
		_line(p+Vector2(0,40),note[1])
		_line(p+Vector2(0,74),note[2])


func _line(p: Vector2, copy: String) -> void:
	# Split at the accent marks to keep the red ink and its pencil underline
	# on the same physical key as the sentence resizes.
	var parts := L10n.t(copy).split("@")
	var fs := 22
	var widths := PackedFloat32Array()
	while true:
		widths.clear()
		var width := 0.0
		for part in parts:
			var w := UI.FONT.get_string_size(part,0,-1,fs).x
			widths.append(w)
			width+=w
		if width<=399 or fs==14:break
		fs-=1
	for i in parts.size():
		if parts[i].is_empty():continue
		var key := i%2==1
		Pen.text(_paper,p,parts[i],widths[i]+3,fs,Pen.CORAL if key else Pen.BODY)
		if key:
			Pen.line(_paper,p+Vector2(0,5),p+Vector2(widths[i],4),Color(Pen.CORAL,.62),1.5)
		p.x+=widths[i]
