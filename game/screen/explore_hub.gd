extends Control
## Unified surface Exploration Hub laid out in two clean parchment zones with
## zero duplicate destinations and zero web-like click prompts:
##   Zone 1 (Top 2x2): 4 primary cards (664x184) — Chart, Codex, Relics, Medals
##   Zone 2 (Bottom Strip): 5 feature tiles (256x160) — Chapters, Wilds, Reef,
##     Black Box / Planet Archive, and Life Support.
signal closed
signal navigate(section:String)
signal district_step(direction:int)

const UI=preload("res://game/ui/ui.gd")
const Ink=preload("res://game/ui/breeze.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const D=preload("res://game/core/districts.gd")
const Meals=preload("res://game/core/shore_suppers.gd")
const Chapters=preload("res://game/world/chapters.gd")
const FieldBuilds=preload("res://game/core/field_builds.gd")
const LifeSupport=preload("res://game/core/life_support.gd")

const PANEL_RECT:=Rect2(20,44,1400,718)
const PRIMARY_W:=664.0
const PRIMARY_H:=184.0
const PRIMARY_GAP_X:=20.0
const PRIMARY_GAP_Y:=20.0
const PRIMARY_X0:=26.0   # screen x = 46
const PRIMARY_Y0:=104.0  # screen y = 148..536

const STRIP_W:=256.0
const STRIP_H:=160.0
const STRIP_GAP:=17.0    # 5*256 + 4*17 = 1348 (screen x = 46..1394)
const STRIP_X0:=26.0
const STRIP_Y0:=520.0    # screen y = 564..724

var _cards:Array[Dictionary]=[]
var _btns:Array[Button]=[]
var _focus_idx:=0
var _leaving:=false


func _ready()->void:
	size=UI.RECT.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_build()


func _medal_rank(earned:int)->String:
	if earned>=72:return "星海传奇"
	if earned>=48:return "深渊开拓者"
	if earned>=24:return "星港名厨"
	if earned>=8:return "远航新锐"
	return "启程见习"


func _codex_total()->int:
	var db:Dictionary=Game.Records.db()
	var total:=0
	for grp in ["monsters","items","places","ruins","bosses","jobs"]:
		total+=(db.get(grp,[]) as Array).size()
	return maxi(1,total)


func _collect()->Array[Dictionary]:
	var s:=Game.s
	var has_atlas:bool=s.world.has("atlas")
	var has_journey:bool=s.world.has("journey")
	var live_journey:bool=bool(s.world.get("journey",false))

	# --- Zone 1: 4 Primary Cards ---
	var sector:int=clampi(int(s.world.get("district",0)),0,D.NAMES.size()-1) if has_atlas else 0
	var unlocked_n:int=(D.unlocked(s)+1) if has_atlas else 0
	var order:Dictionary=Meals.request(s) if has_atlas else {}
	var supper_ready:bool=not order.is_empty() and int(order.get("left",1))==0
	var chart_sub:=""
	var chart_stat:=""
	if has_atlas:
		chart_sub="当前：%s" % D.NAMES[sector]
		chart_stat="已开启 %d / 24 矿区" % unlocked_n
	else:
		chart_sub="进入深井大陆后解锁矿区航图"
		chart_stat="矿区 0 / 24"

	var seen_n:int=s.book.get("seen",{}).size()
	var total_codex:int=_codex_total()
	var codex_ratio:=clampf(float(seen_n)/float(total_codex),0.0,1.0)
	var codex_stat:="%d / %d 已收录 (%d%%)" % [seen_n, total_codex, roundi(codex_ratio*100.0)]

	var fb_made:=0
	var fb_unlocked:=0
	for fid in FieldBuilds.IDS:
		if FieldBuilds.known(s,fid):fb_made+=1
		if FieldBuilds.unlocked(s,fid):fb_unlocked+=1
	var active_parts:Array[String]=[]
	var fb_m:=FieldBuilds.selected(s,"primary")
	if not fb_m.is_empty():
		var idx:=FieldBuilds.IDS.find(fb_m)
		if idx>=0:active_parts.append(FieldBuilds.NAMES[idx])
	var fb_s:=FieldBuilds.selected(s,"aux")
	if not fb_s.is_empty():
		var idx2:=FieldBuilds.IDS.find(fb_s)
		if idx2>=0 and FieldBuilds.NAMES[idx2] not in active_parts:
			active_parts.append(FieldBuilds.NAMES[idx2])
	var rel_sub:=""
	if has_journey:
		rel_sub=("当前装配：" + " · ".join(active_parts)) if not active_parts.is_empty() else ("已解图纸 %d / 6" % fb_unlocked)
	else:
		rel_sub="深入探索深井大陆后解锁遗物工坊"
	var rel_ratio:=clampf(float(fb_unlocked)/6.0,0.0,1.0)
	var rel_stat:="已解图纸 %d / 6  ·  已造 %d / 6" % [fb_unlocked, fb_made]

	var medal_n:int=s.book.get("earned",{}).size()
	var medal_ratio:=clampf(float(medal_n)/96.0,0.0,1.0)
	var rank_title:=_medal_rank(medal_n)

	# --- Zone 2: 5 Feature Strip Tiles ---
	var ch_done:=0
	var ch_total:=8
	if has_journey:
		var ch_rows:Array=Chapters.manifest(s)
		ch_total=maxi(1,ch_rows.size())
		for r in ch_rows:
			if bool(r.get("done",false)):ch_done+=1

	var pending:=0
	if has_journey:
		for row:Dictionary in Game.Commissions.offers(s):
			if row.ready:pending+=1

	var ls_made:=0
	for li in 3:
		if LifeSupport.rank(s,li)>0:ls_made+=1

	var jb_lbl:="星球档案" if s.world.has("law_seed") else "黑匣航录"

	return [
		# Zone 1 (indices 0..3)
		{
			"zone":1,"id":"district","btn":"Pillar_chart","title":"矿区航图","subtitle":chart_sub,
			"icon":"signal","key":"M","tint":Ink.Aqua,"ratio":clampf(float(unlocked_n)/24.0,0.0,1.0),
			"stat":chart_stat,"badge":D.NAMES[sector] if has_atlas else "","alert":supper_ready,"enabled":has_atlas,
		},
		{
			"zone":1,"id":"book","btn":"Hub_book","title":"星港图鉴","subtitle":"生态、矿藏、首领与职业档案",
			"icon":"journal","key":"G","tint":Ink.Aqua,"ratio":codex_ratio,
			"stat":codex_stat,"badge":"%d 条" % seen_n,"alert":false,"enabled":true,
		},
		{
			"zone":1,"id":"field_build","btn":"Hub_field_build","title":"遗物工坊","subtitle":rel_sub,
			"icon":"relic","key":"Z","tint":Ink.Gold,"ratio":rel_ratio,
			"stat":rel_stat,"badge":"%d / 6" % fb_unlocked,"alert":false,"enabled":has_journey,
		},
		{
			"zone":1,"id":"medals","btn":"Hub_medals","title":"星港勋章","subtitle":"星港荣誉殿堂  ·  称号「%s」" % rank_title,
			"icon":"achievement","key":"H","tint":Ink.Gold,"ratio":medal_ratio,
			"stat":"%d / 96  (%d%%)" % [medal_n, roundi(medal_ratio*100.0)],"badge":rank_title,"alert":false,"enabled":true,
		},
		# Zone 2 (indices 4..8)
		{
			"zone":2,"id":"chapters","btn":"Hub_chapters","title":"深井章节","subtitle":("%d / %d 完成" % [ch_done, ch_total]) if has_journey else "探索主线解锁",
			"icon":"compass","key":"F","tint":Ink.Aqua,"badge":"","alert":false,"enabled":has_journey,
		},
		{
			"zone":2,"id":"wilds","btn":"Hub_wilds","title":"逐潮纪","subtitle":"潮汐生态志" if live_journey else "远航后解锁",
			"icon":"cap","key":"8","tint":Ink.Aqua,"badge":"","alert":false,"enabled":live_journey,
		},
		{
			"zone":2,"id":"reef","btn":"Hub_reef","title":"活礁沉城","subtitle":"礁城遗迹录" if live_journey else "远航后解锁",
			"icon":"carapace","key":"7","tint":Ink.Aqua,"badge":"","alert":false,"enabled":live_journey,
		},
		{
			"zone":2,"id":"journey","btn":"Hub_journey","title":jb_lbl,"subtitle":("待领委托 %d" % pending if pending>0 else "航路与委托") if has_journey else "探索主线解锁",
			"icon":"chip","key":"P","tint":Ink.Gold,"badge":("待领 %d" % pending) if pending>0 else "","alert":pending>0,"enabled":has_journey,
		},
		{
			"zone":2,"id":"life_support","btn":"Hub_life_support","title":"长途战备","subtitle":("%d / 3 已整备" % ls_made) if live_journey else "远航后解锁",
			"icon":"blade","key":"6","tint":Ink.Gold,"badge":("%d / 3" % ls_made) if live_journey else "","alert":false,"enabled":live_journey,
		},
	]


func _build()->void:
	UI.clear(self)
	_cards=_collect()
	_btns.clear()
	UI.swatch(self,UI.RECT,Color("160e07cc"))
	var plate:=Ink.backplate(self,PANEL_RECT,.96)
	UI.icon(plate,"compass",Vector2(56,48),3.7)
	Ink.label(plate,"探索与档案",Rect2(92,20,280,52),30,Ink.White)
	var hdr_info:=UI.layer(plate,Rect2(380,20,916,52))
	hdr_info.draw.connect(func():
		var s:=Game.s
		var note:="%s  ·  第 %d 天" % [str(s.planet), int(s.day)]
		if s.world.has("atlas"):
			var sec:=clampi(int(s.world.get("district",0)),0,D.NAMES.size()-1)
			note="%s · %s  ·  第 %d 天" % [str(s.planet), D.NAMES[sec], int(s.day)]
		Ink.text(hdr_info,Vector2(0,34),note,17,Ink.Fog,900,UI.RIGHT,false)
	)
	Dial.key(plate,"close",Rect2(1318,20,56,56),handle_back,"返回    Esc","","plain",1.2)
	UI.swatch(plate,Rect2(26,88,1348,1),Color("7d583055"))
	UI.swatch(plate,Rect2(26,504,1348,1),Color("7d583044"))

	for i in _cards.size():
		var item:Dictionary=_cards[i]
		var enabled:bool=bool(item.enabled)
		var rect:Rect2
		if int(item.zone)==1:
			var col:=i%2
			var row:=i/2
			rect=Rect2(PRIMARY_X0+float(col)*(PRIMARY_W+PRIMARY_GAP_X),PRIMARY_Y0+float(row)*(PRIMARY_H+PRIMARY_GAP_Y),PRIMARY_W,PRIMARY_H)
		else:
			var si:=i-4
			rect=Rect2(STRIP_X0+float(si)*(STRIP_W+STRIP_GAP),STRIP_Y0,STRIP_W,STRIP_H)
		var tip:String=str(item.title)+("    "+str(item.key) if not str(item.key).is_empty() else "")+"\n"+str(item.subtitle)
		var draw_fn:=_draw_primary.bind(i) if int(item.zone)==1 else _draw_strip_tile.bind(i)
		var btn:=Ink.key(plate,rect,_open_card.bind(str(item.id)),tip,draw_fn)
		btn.name=str(item.btn)
		btn.disabled=not enabled
		if not enabled:
			btn.mouse_default_cursor_shape=Control.CURSOR_ARROW
		btn.mouse_entered.connect(_focus_card.bind(i))
		_btns.append(btn)

	_focus_idx=clampi(_focus_idx,0,maxi(0,_cards.size()-1))


func _focus_card(idx:int)->void:
	if idx<0 or idx>=_cards.size() or idx==_focus_idx:return
	_focus_idx=idx
	for b in _btns:b.queue_redraw()


func _draw_card_shell(b:Button,accent:Color,enabled:bool,active:bool,hot:bool,radius:int)->void:
	var dy:=1.5 if (b.button_pressed and enabled) else (-1.0 if (hot and enabled) else 0.0)
	var bg:=Color("fff6e3") if (hot and enabled) else (Color("faf1dcfa") if (active and enabled) else Color("f1e3c4f2"))
	var rim:=Color(accent,0.92 if (hot or active) else 0.50) if enabled else Color("8b694077")
	var st:=UI.box(bg,rim,radius,2 if (active or hot) and enabled else 1)
	st.anti_aliasing=true
	st.corner_detail=6
	b.draw_style_box(st,Rect2(0.0,dy,b.size.x,b.size.y-2.0))
	b.draw_rect(Rect2(16.0,dy+2.0,b.size.x-32.0,2.0),Color(accent,0.78 if (active or hot) and enabled else 0.28))
	if active and enabled:
		var arm:=11.0
		var col:=Color("9a520dcc")
		b.draw_line(Vector2(6.0,dy+6.0+arm),Vector2(6.0,dy+6.0),col,2.0,true)
		b.draw_line(Vector2(6.0,dy+6.0),Vector2(6.0+arm,dy+6.0),col,2.0,true)
		b.draw_line(Vector2(b.size.x-6.0-arm,dy+b.size.y-8.0),Vector2(b.size.x-6.0,dy+b.size.y-8.0),col,2.0,true)
		b.draw_line(Vector2(b.size.x-6.0,dy+b.size.y-8.0),Vector2(b.size.x-6.0,dy+b.size.y-8.0-arm),col,2.0,true)


func _draw_primary(b:Button,idx:int)->void:
	if idx<0 or idx>=_cards.size():return
	var item:Dictionary=_cards[idx]
	var accent:Color=item.tint
	var enabled:bool=bool(item.enabled)
	var active:bool=(idx==_focus_idx)
	var hot:bool=(b.is_hovered() and enabled)
	var dy:=1.5 if (b.button_pressed and enabled) else (-1.0 if hot else 0.0)
	_draw_card_shell(b,accent,enabled,active,hot,13)

	# Icon medallion on left
	var ec:=Vector2(70.0,91.0+dy)
	b.draw_circle(ec,40.0,Color("f7ecd4"),true,-1,true)
	b.draw_arc(ec,40.0,0.0,TAU,44,Color(accent,0.90 if (hot or active) else 0.50) if enabled else Color("9e8560"),2.2,true)
	Cast.item(b,ec,str(item.icon),4.6 if (hot and enabled) else 4.2,Color.WHITE if enabled else Color("8d7a6288"))
	if bool(item.alert):
		Ink._draw_jewel(b,Vector2(24.0,24.0+dy),Ink.Gold)

	# Title + badge + hotkey cap
	Ink.text(b,Vector2(130.0,54.0+dy),str(item.title),26,Ink.Gold if ((hot or active) and enabled) else (Ink.White if enabled else Ink.Fog),300)
	var k:=str(item.key)
	if not k.is_empty():
		b.draw_style_box(UI.box(Color("e8d6b2"),Color("8b694099"),5,1),Rect2(b.size.x-44.0,22.0+dy,26.0,24.0))
		Ink.text(b,Vector2(b.size.x-44.0,39.0+dy),k,13,Ink.Fog,26.0,UI.CENTER,false)
	var badge:String=str(item.badge)
	if not badge.is_empty():
		var bt:=L10n.t(badge)
		var bw:=clampf(UI.FONT.get_string_size(bt,0,-1,13).x+22.0,56.0,136.0)
		var bx:=b.size.x-(52.0 if not k.is_empty() else 18.0)-bw
		Ink.pill(b,Rect2(bx,22.0+dy,bw,24.0),badge,accent if enabled else Ink.Fog,13)

	# Concise subtitle metric
	Ink.text(b,Vector2(130.0,88.0+dy),str(item.subtitle),16,Ink.Fog,b.size.x-154.0,HORIZONTAL_ALIGNMENT_LEFT,false)

	# Horizontal progress bar & numeric ratio
	var bar:=Rect2(130.0,110.0+dy,b.size.x-154.0,14.0)
	b.draw_style_box(UI.box(Color("e2cfa9"),Color("8b6940aa"),6,1),bar)
	var ratio:float=clampf(float(item.ratio),0.0,1.0)
	if ratio>0.0:
		b.draw_style_box(UI.box(accent if enabled else Color("9e8560"),Color.TRANSPARENT,4,0),Rect2(bar.position.x+2.0,bar.position.y+2.0,maxf(5.0,(bar.size.x-4.0)*ratio),bar.size.y-4.0))
	Ink.text(b,Vector2(130.0,152.0+dy),str(item.stat),16,accent if enabled else Ink.Fog,b.size.x-154.0,HORIZONTAL_ALIGNMENT_LEFT,false)


func _draw_strip_tile(b:Button,idx:int)->void:
	if idx<0 or idx>=_cards.size():return
	var item:Dictionary=_cards[idx]
	var accent:Color=item.tint
	var enabled:bool=bool(item.enabled)
	var active:bool=(idx==_focus_idx)
	var hot:bool=(b.is_hovered() and enabled)
	var dy:=1.5 if (b.button_pressed and enabled) else (-1.0 if hot else 0.0)
	_draw_card_shell(b,accent,enabled,active,hot,12)

	# Hotkey cap top-right
	var k:=str(item.key)
	if not k.is_empty():
		b.draw_style_box(UI.box(Color("e8d6b2"),Color("8b694099"),5,1),Rect2(b.size.x-36.0,12.0+dy,24.0,22.0))
		Ink.text(b,Vector2(b.size.x-36.0,28.0+dy),k,12,Ink.Fog,24.0,UI.CENTER,false)

	# Optional alert / status pill top-left
	var badge:String=str(item.badge)
	if not badge.is_empty():
		var bt:=L10n.t(badge)
		var bw:=clampf(UI.FONT.get_string_size(bt,0,-1,12).x+18.0,48.0,100.0)
		Ink.pill(b,Rect2(14.0,12.0+dy,bw,22.0),badge,Ink.Gold if bool(item.alert) else accent,12)
	if bool(item.alert):
		b.draw_circle(Vector2(b.size.x-10.0,10.0+dy),4.5,Ink.Gold)

	# Centered icon medallion
	var ec:=Vector2(b.size.x*0.5,64.0+dy)
	b.draw_circle(ec,30.0,Color("f7ecd4"),true,-1,true)
	b.draw_arc(ec,30.0,0.0,TAU,38,Color(accent,0.88 if (hot or active) else 0.48) if enabled else Color("9e8560"),2.0,true)
	Cast.item(b,ec,str(item.icon),3.5 if (hot and enabled) else 3.2,Color.WHITE if enabled else Color("8d7a6288"))

	# Centered title + concise subtitle
	Ink.text(b,Vector2(14.0,118.0+dy),str(item.title),20,Ink.Gold if ((hot or active) and enabled) else (Ink.White if enabled else Ink.Fog),b.size.x-28.0,UI.CENTER)
	Ink.text(b,Vector2(14.0,141.0+dy),str(item.subtitle),14,accent if (enabled and bool(item.alert)) else Ink.Fog,b.size.x-28.0,UI.CENTER,false)


func _open_card(id:String)->void:
	if _leaving or id.is_empty():return
	_leaving=true
	navigate.emit(id)


func handle_back()->bool:
	if not _leaving:
		_leaving=true
		closed.emit()
	return true


func _open_shortcut(id:String)->bool:
	var s:=Game.s
	match id:
		"book","medals":
			_open_card(id)
			return true
		"district":
			if s.world.has("atlas"):
				_open_card(id)
				return true
		"chapters","journey","field_build":
			if s.world.has("journey"):
				_open_card(id)
				return true
		"wilds","reef","life_support":
			if bool(s.world.get("journey",false)):
				_open_card(id)
				return true
	return false


func _move_focus(dir:String)->void:
	var i:=_focus_idx
	match dir:
		"left":
			if i<2:i=1-i
			elif i<4:i=2+(1-(i-2))
			else:i=4+posmod(i-4-1,5)
		"right":
			if i<2:i=1-i
			elif i<4:i=2+(1-(i-2))
			else:i=4+posmod(i-4+1,5)
		"up":
			if i<2:i=4 if i==0 else 7
			elif i<4:i-=2
			else:i=2 if i<=6 else 3
		"down":
			if i<2:i+=2
			elif i<4:i=4 if i==2 else 7
			else:i=0 if i<=6 else 1
	_focus_card(i)


func _input(e:InputEvent)->void:
	if _leaving or not is_visible_in_tree() or not e is InputEventKey or not e.pressed or e.echo:return
	var code:Key=e.keycode
	var shortcut_map:={
		KEY_G:"book",KEY_H:"medals",KEY_M:"district",KEY_F:"chapters",
		KEY_P:"journey",KEY_Z:"field_build",KEY_8:"wilds",KEY_7:"reef",KEY_6:"life_support"
	}
	if shortcut_map.has(code):
		if _open_shortcut(str(shortcut_map[code])):
			var vp_s:=get_viewport()
			if vp_s:vp_s.set_input_as_handled()
		return
	if code not in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D,KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_ENTER,KEY_SPACE,KEY_ESCAPE,KEY_BACKSPACE]:
		return
	var vp:=get_viewport()
	if vp:vp.set_input_as_handled()
	match code:
		KEY_LEFT,KEY_A:_move_focus("left")
		KEY_RIGHT,KEY_D:_move_focus("right")
		KEY_UP,KEY_W:_move_focus("up")
		KEY_DOWN,KEY_S:_move_focus("down")
		KEY_ENTER,KEY_SPACE:
			if bool(_cards[_focus_idx].enabled):
				_open_card(str(_cards[_focus_idx].id))
		KEY_ESCAPE,KEY_BACKSPACE:handle_back()
