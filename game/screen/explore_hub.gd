extends Control
## Unified surface Exploration Hub consolidated into 4 cohesive Pillars with
## inline 1-click sub-navigation chips (Chart & Chapters, Codex & Black Box,
## Relics & Combat Prep, and Starport Medals). Zero < / > district arrows.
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

const PANEL_RECT:=Rect2(140,74,1160,662)
const CARD_W:=534.0
const CARD_H:=256.0
const GAP_X:=24.0
const GAP_Y:=22.0
const GRID_X0:=34.0
const GRID_Y0:=110.0

var _pillars:Array[Dictionary]=[]
var _card_frames:Array[Control]=[]
var _primary_btns:Array[Button]=[]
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

	# 1. 深井航图与章节
	var sector:int=clampi(int(s.world.get("district",0)),0,D.NAMES.size()-1) if has_atlas else 0
	var unlocked_n:int=(D.unlocked(s)+1) if has_atlas else 1
	var order:Dictionary=Meals.request(s) if has_atlas else {}
	var supper_ready:bool=not order.is_empty() and int(order.get("left",1))==0
	var ch_done:=0
	var ch_total:=8
	if has_journey:
		var ch_rows:Array=Chapters.manifest(s)
		ch_total=maxi(1,ch_rows.size())
		for r in ch_rows:
			if bool(r.get("done",false)):ch_done+=1
	var chart_subs:Array[Dictionary]=[]
	if has_atlas:
		chart_subs.append({"id":"district","btn":"Hub_district","label":"矿区航图","key":"M","icon":"signal","alert":supper_ready,"badge":""})
	if has_journey:
		chart_subs.append({"id":"chapters","btn":"Hub_chapters","label":"深井章节","key":"F","icon":"compass","alert":false,"badge":""})
	if live_journey:
		chart_subs.append({"id":"wilds","btn":"Hub_wilds","label":"逐潮纪","key":"8","icon":"cap","alert":false,"badge":""})
		chart_subs.append({"id":"reef","btn":"Hub_reef","label":"活礁沉城","key":"7","icon":"carapace","alert":false,"badge":""})
	var chart_primary:="district" if has_atlas else ("chapters" if has_journey else "")
	var chart_sub_txt:=""
	if has_atlas:
		chart_sub_txt="当前：%s  ·  已开启 %d / 24 矿区" % [D.NAMES[sector], unlocked_n]
	elif has_journey:
		chart_sub_txt="深井主线与章节航记已解锁"
	else:
		chart_sub_txt="进入深井大陆后解锁矿区航图与深井章节"
	var chart_ratio:float=(float(ch_done)/float(ch_total)) if has_journey else (float(unlocked_n)/24.0)
	var chart_stat:=("章节完成 %d / %d" % [ch_done, ch_total]) if has_journey else ("矿区 %d / 24" % unlocked_n)

	# 2. 星港图鉴与黑匣
	var seen_n:int=s.book.get("seen",{}).size()
	var total_codex:int=_codex_total()
	var pending:=0
	if has_journey:
		for row:Dictionary in Game.Commissions.offers(s):
			if row.ready:pending+=1
	var codex_subs:Array[Dictionary]=[
		{"id":"book","btn":"Sub_book","label":"星港图鉴","key":"G","icon":"journal","alert":false,"badge":"%d 条"%seen_n},
	]
	if has_journey:
		var jb_lbl:="星球档案" if s.world.has("law_seed") else "黑匣航录"
		var jb_badge:=("待领 %d"%pending) if pending>0 else ""
		codex_subs.append({"id":"journey","btn":"Hub_journey","label":jb_lbl,"key":"P","icon":"chip","alert":pending>0,"badge":jb_badge})
	var codex_ratio:=clampf(float(seen_n)/float(total_codex),0.0,1.0)
	var codex_stat:="%d / %d 已收录 (%d%%)" % [seen_n, total_codex, roundi(codex_ratio*100.0)]

	# 3. 遗物与战备
	var fb_made:=0
	var fb_unlocked:=0
	for fid in FieldBuilds.IDS:
		if FieldBuilds.known(s,fid):fb_made+=1
		if FieldBuilds.unlocked(s,fid):fb_unlocked+=1
	var ls_made:=0
	for li in 3:
		if LifeSupport.rank(s,li)>0:ls_made+=1
	var active_parts:Array[String]=[]
	var fb_m:=FieldBuilds.selected(s,"primary")
	if not fb_m.is_empty():
		var idx:=FieldBuilds.IDS.find(fb_m)
		if idx>=0:active_parts.append(FieldBuilds.NAMES[idx])
	var ls_slot:=LifeSupport.slot(s)
	if ls_slot>=0 and ls_slot<LifeSupport.NAMES.size():
		active_parts.append(LifeSupport.NAMES[ls_slot])
	var rel_subs:Array[Dictionary]=[]
	if has_journey:
		rel_subs.append({"id":"field_build","btn":"Sub_field_build","label":"遗物工坊","key":"Z","icon":"relic","alert":false,"badge":"%d / 6"%fb_made})
	if live_journey:
		rel_subs.append({"id":"life_support","btn":"Hub_life_support","label":"长途战备","key":"6","icon":"blade","alert":false,"badge":"%d / 3"%ls_made})
	var rel_sub_txt:=""
	if has_journey:
		rel_sub_txt=("当前装配：" + " · ".join(active_parts)) if not active_parts.is_empty() else ("已解图纸 %d / 6  ·  点击前往工坊整备" % fb_unlocked)
	else:
		rel_sub_txt="深入探索深井大陆后解锁遗物工坊与长途战备"
	var rel_ratio:=clampf(float(fb_made+ls_made)/9.0,0.0,1.0)
	var rel_stat:="遗物 %d/6  ·  战备 %d/3" % [fb_made, ls_made]

	# 4. 星港勋章
	var medal_n:int=s.book.get("earned",{}).size()
	var medal_ratio:=clampf(float(medal_n)/96.0,0.0,1.0)
	var rank_title:=_medal_rank(medal_n)
	var medal_subs:Array[Dictionary]=[
		{"id":"medals","btn":"Sub_medals","label":"星港勋章墙  ·  称号「%s」"%rank_title,"key":"H","icon":"achievement","alert":false,"badge":"%d / 96"%medal_n},
	]

	return [
		{
			"id":chart_primary,
			"btn":"Pillar_chart",
			"title":"深井航图与章节",
			"subtitle":chart_sub_txt,
			"icon":"compass",
			"key":"M" if has_atlas else ("F" if has_journey else ""),
			"tint":Ink.Aqua,
			"ratio":chart_ratio,
			"stat":chart_stat,
			"badge":D.NAMES[sector] if has_atlas else "",
			"alert":supper_ready,
			"enabled":not chart_primary.is_empty(),
			"subs":chart_subs,
		},
		{
			"id":"book",
			"btn":"Hub_book",
			"title":"星港图鉴与黑匣",
			"subtitle":"生态、矿藏、首领档案与黑匣子航路记录",
			"icon":"journal",
			"key":"G",
			"tint":Ink.Aqua,
			"ratio":codex_ratio,
			"stat":codex_stat,
			"badge":("待领 %d"%pending) if pending>0 else ("%d 条"%seen_n),
			"alert":pending>0,
			"enabled":true,
			"subs":codex_subs,
		},
		{
			"id":"field_build" if has_journey else "",
			"btn":"Hub_field_build",
			"title":"遗物与战备",
			"subtitle":rel_sub_txt,
			"icon":"relic",
			"key":"Z" if has_journey else "",
			"tint":Ink.Gold,
			"ratio":rel_ratio,
			"stat":rel_stat,
			"badge":"%d / 9" % (fb_made+ls_made),
			"alert":false,
			"enabled":has_journey,
			"subs":rel_subs,
		},
		{
			"id":"medals",
			"btn":"Hub_medals",
			"title":"星港勋章",
			"subtitle":"星港荣誉殿堂  ·  当前称号「%s」" % rank_title,
			"icon":"achievement",
			"key":"H",
			"tint":Ink.Gold,
			"ratio":medal_ratio,
			"stat":"%d / 96  (%d%%)" % [medal_n, roundi(medal_ratio*100.0)],
			"badge":rank_title,
			"alert":false,
			"enabled":true,
			"subs":medal_subs,
		},
	]


func _build()->void:
	UI.clear(self)
	_pillars=_collect()
	_card_frames.clear()
	_primary_btns.clear()
	UI.swatch(self,UI.RECT,Color("060e1ec4"))
	var plate:=Ink.backplate(self,PANEL_RECT,.95)
	UI.icon(plate,"compass",Vector2(52,50),3.8)
	Ink.label(plate,"探索与档案",Rect2(88,20,250,54),30,Ink.White)
	var hdr_info:=UI.layer(plate,Rect2(342,20,710,56))
	hdr_info.draw.connect(func():
		var s:=Game.s
		var note:="%s  ·  第 %d 天  ·  四大探索档案枢纽" % [str(s.planet), int(s.day)]
		if s.world.has("atlas"):
			var sec:=clampi(int(s.world.get("district",0)),0,D.NAMES.size()-1)
			note="%s · %s  ·  第 %d 天" % [str(s.planet), D.NAMES[sec], int(s.day)]
		Ink.text(hdr_info,Vector2(0,36),note,17,Ink.Fog,700,UI.RIGHT,false)
	)
	Dial.key(plate,"close",Rect2(1078,22,58,56),handle_back,"返回    Esc","","plain",1.2)
	UI.swatch(plate,Rect2(34,90,1092,1),Color("a0cddc45"))

	for i in _pillars.size():
		var item:Dictionary=_pillars[i]
		var col:=i%2
		var row:=i/2
		var card_rect:=Rect2(GRID_X0+float(col)*(CARD_W+GAP_X),GRID_Y0+float(row)*(CARD_H+GAP_Y),CARD_W,CARD_H)
		var card:=UI.layer(plate,card_rect)
		card.name="PillarFrame_%d"%i
		card.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		card.draw.connect(_draw_card_frame.bind(card,i))
		_card_frames.append(card)

		# Upper Primary Clickable Area (strictly disjoint from lower sub-pills!)
		var enabled:bool=bool(item.enabled)
		var tip:String=str(item.title)+("    "+str(item.key) if not str(item.key).is_empty() else "")+"\n"+str(item.subtitle)
		var main_btn:=Ink.key(card,Rect2(12,12,CARD_W-24.0,162.0),_open_card.bind(str(item.id)),tip,_draw_primary.bind(i))
		main_btn.name=str(item.btn)
		main_btn.disabled=not enabled
		if not enabled:
			main_btn.mouse_default_cursor_shape=Control.CURSOR_ARROW
		main_btn.mouse_entered.connect(_focus_card.bind(i))
		_primary_btns.append(main_btn)

		# Lower Inline Sub-Navigation Pills (y=192..240, strictly disjoint from main_btn y=12..174!)
		var subs:Array=item.subs
		if not subs.is_empty():
			var inner_w:=CARD_W-32.0
			var gap:=8.0
			var n:=subs.size()
			var pw:=floorf((inner_w-gap*float(n-1))/float(n))
			for si in n:
				var sub:Dictionary=subs[si]
				var sr:=Rect2(16.0+float(si)*(pw+gap),192.0,pw,48.0)
				var stip:String=str(sub.label)+("    "+str(sub.key) if not str(sub.key).is_empty() else "")
				var sb:=Ink.key(card,sr,_open_card.bind(str(sub.id)),stip,_draw_sub_pill.bind(i,si))
				sb.name=str(sub.btn)
				sb.mouse_entered.connect(_focus_card.bind(i))
		else:
			var lock_bar:=UI.layer(card,Rect2(16,192,CARD_W-32.0,48))
			lock_bar.draw.connect(func():
				lock_bar.draw_style_box(UI.box(Color("091525c0"),Color("253a5088"),8,1),Rect2(Vector2.ZERO,lock_bar.size))
				Ink.text(lock_bar,Vector2(10,30),"推进主线探索后解锁对应子系统",15,Ink.Fog,lock_bar.size.x-20.0,UI.CENTER,false)
			)

	_focus_idx=clampi(_focus_idx,0,maxi(0,_pillars.size()-1))


func _focus_card(idx:int)->void:
	if idx<0 or idx>=_pillars.size() or idx==_focus_idx:return
	_focus_idx=idx
	for f in _card_frames:f.queue_redraw()
	for b in _primary_btns:b.queue_redraw()


func _draw_card_frame(card:Control,idx:int)->void:
	if idx<0 or idx>=_pillars.size():return
	var item:Dictionary=_pillars[idx]
	var accent:Color=item.tint
	var enabled:bool=bool(item.enabled)
	var active:bool=(idx==_focus_idx)
	var bg:=Color("12253cf0") if active else Color("0d1c30e0")
	var rim:=Color(accent,0.85 if active else 0.42) if enabled else Color("2b405688")
	var st:=UI.box(bg,rim,13,2 if active else 1)
	st.anti_aliasing=true
	st.corner_detail=6
	card.draw_style_box(st,Rect2(Vector2.ZERO,card.size))
	card.draw_rect(Rect2(16,2,card.size.x-32.0,2),Color(accent,0.65 if active else 0.22))
	if active and enabled:
		var arm:=12.0
		var col:=Color("e8b96dcc")
		card.draw_line(Vector2(6,6+arm),Vector2(6,6),col,2.0,true)
		card.draw_line(Vector2(6,6),Vector2(6+arm,6),col,2.0,true)
		card.draw_line(Vector2(card.size.x-6-arm,card.size.y-6),Vector2(card.size.x-6,card.size.y-6),col,2.0,true)
		card.draw_line(Vector2(card.size.x-6,card.size.y-6),Vector2(card.size.x-6,card.size.y-6-arm),col,2.0,true)
	card.draw_rect(Rect2(16,182,card.size.x-32.0,1),Color("2f4c68"))


func _draw_primary(b:Button,idx:int)->void:
	if idx<0 or idx>=_pillars.size():return
	var item:Dictionary=_pillars[idx]
	var accent:Color=item.tint
	var enabled:bool=bool(item.enabled)
	var hot:bool=(b.is_hovered() and enabled) or (idx==_focus_idx and enabled)
	if b.is_hovered() and enabled:
		b.draw_style_box(UI.box(Color("19334dc8"),Color(accent,0.55),10,1),Rect2(Vector2.ZERO,b.size))

	# Emblem medallion on left
	var ec:=Vector2(54.0,78.0)
	b.draw_circle(ec,34.0,Color("081526e0"),true,-1,true)
	b.draw_arc(ec,34.0,0.0,TAU,40,Color(accent,0.82 if hot else 0.40) if enabled else Color("354c64"),2.0,true)
	Cast.item(b,ec,str(item.icon),4.2 if hot else 3.9,Color.WHITE if enabled else Color("8fa6bc88"))
	if bool(item.alert):
		Ink._draw_jewel(b,Vector2(20,20),Ink.Gold)

	# Title + badge + hotkey
	Ink.text(b,Vector2(104,44),str(item.title),24,Ink.Gold if hot else (Ink.White if enabled else Ink.Fog),240)
	var k:=str(item.key)
	if not k.is_empty():
		b.draw_style_box(UI.box(Color("0b1828dd"),Color("6f93a488"),5,1),Rect2(b.size.x-36.0,14.0,26.0,22.0))
		Ink.text(b,Vector2(b.size.x-36.0,30.0),k,13,Ink.Fog,26.0,UI.CENTER,false)
	var badge:String=str(item.badge)
	if not badge.is_empty():
		var bt:=L10n.t(badge)
		var bw:=clampf(UI.FONT.get_string_size(bt,0,-1,13).x+20.0,54.0,118.0)
		var bx:=b.size.x-(44.0 if not k.is_empty() else 12.0)-bw
		Ink.pill(b,Rect2(bx,14.0,bw,22.0),badge,accent if enabled else Ink.Fog,13)

	# Crisp subtitle
	Ink.text(b,Vector2(104,76),str(item.subtitle),15,Ink.Fog,b.size.x-118.0,HORIZONTAL_ALIGNMENT_LEFT,false)

	# Progress / Telemetry bar
	var bar:=Rect2(104.0,98.0,b.size.x-118.0,13.0)
	b.draw_style_box(UI.box(Color("081322"),Color("2f4c68"),5,1),bar)
	var ratio:float=clampf(float(item.ratio),0.0,1.0)
	if ratio>0.0:
		b.draw_rect(Rect2(bar.position.x+2.0,bar.position.y+2.0,maxf(4.0,(bar.size.x-4.0)*ratio),bar.size.y-4.0),accent if enabled else Color("4a637c"))
	Ink.text(b,Vector2(104,138),str(item.stat),15,accent if enabled else Ink.Fog,250,HORIZONTAL_ALIGNMENT_LEFT,false)
	if enabled:
		Ink.text(b,Vector2(b.size.x-132.0,138), "点击进入  ›",15,Ink.Gold if b.is_hovered() else Ink.Fog,118.0,UI.RIGHT,false)


func _draw_sub_pill(b:Button,pillar_idx:int,sub_idx:int)->void:
	if pillar_idx<0 or pillar_idx>=_pillars.size():return
	var subs:Array=_pillars[pillar_idx].subs
	if sub_idx<0 or sub_idx>=subs.size():return
	var sub:Dictionary=subs[sub_idx]
	var accent:Color=_pillars[pillar_idx].tint
	var hot:=b.is_hovered()
	var dy:=1.0 if b.button_pressed else 0.0
	var bg:=Color("1b3650f0") if hot else Color("0b1829dc")
	var rim:=accent if hot else Color("3b5d7a")
	b.draw_style_box(UI.box(bg,rim,8,2 if hot else 1),Rect2(0.0,dy,b.size.x,b.size.y-2.0))
	var compact:=b.size.x<150.0
	var mid_y:=b.size.y*0.5+dy
	Cast.item(b,Vector2(17.0 if compact else 24.0,mid_y),str(sub.icon),1.85 if compact else 2.5)
	var k:=str(sub.key)
	var right_reserve:=(20.0 if compact else 26.0) if not k.is_empty() else 8.0
	var badge:String=str(sub.badge)
	var badge_w:=0.0
	if not badge.is_empty() and not compact:
		var bt:=L10n.t(badge)
		badge_w=clampf(UI.FONT.get_string_size(bt,0,-1,12).x+16.0,44.0,88.0)
		var bx:=b.size.x-right_reserve-badge_w-6.0
		Ink.pill(b,Rect2(bx,mid_y-10.0,badge_w,20.0),badge,Ink.Gold if bool(sub.alert) else accent,12)
	var tx:=31.0 if compact else 46.0
	var tw:=maxf(32.0,b.size.x-tx-right_reserve-(badge_w+10.0 if badge_w>0.0 else 2.0))
	Ink.text(b,Vector2(tx,mid_y+5.5),str(sub.label),15 if compact else 16,Ink.Gold if hot else Ink.White,tw,HORIZONTAL_ALIGNMENT_LEFT,false)
	if not k.is_empty():
		Ink.text(b,Vector2(b.size.x-(19.0 if compact else 24.0),mid_y+5.0),k,11 if compact else 12,Ink.Fog,16.0 if compact else 18.0,UI.CENTER,false)
	if bool(sub.alert):
		b.draw_circle(Vector2(b.size.x-7.0,7.0),4.0,Ink.Gold)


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
		KEY_LEFT,KEY_A:_focus_card(posmod(_focus_idx-1,_pillars.size()))
		KEY_RIGHT,KEY_D:_focus_card(posmod(_focus_idx+1,_pillars.size()))
		KEY_UP,KEY_W:_focus_card(posmod(_focus_idx-2,_pillars.size()))
		KEY_DOWN,KEY_S:_focus_card(posmod(_focus_idx+2,_pillars.size()))
		KEY_ENTER,KEY_SPACE:
			if bool(_pillars[_focus_idx].enabled):
				_open_card(str(_pillars[_focus_idx].id))
		KEY_ESCAPE,KEY_BACKSPACE:handle_back()
