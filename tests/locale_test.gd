extends Node
## The game and the disabled replay tree share the same translation domain.
## No settings file is written and user-authored text is left alone.
const UI=preload("res://game/ui/ui.gd")
var checks:=0
var failures:=0


func check(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		push_error(label)


func _ready()->void:
	var original:=L10n.current
	var systems:={"zh_TW":"zh_TW","zh-HK":"zh_TW","zh_MO":"zh_TW","zh-Hant":"zh_TW","zh_Hant_TW":"zh_TW",
		"zh_CN":"zh_CN","zh-Hans":"zh_CN","en_GB":"en","en_US.UTF-8":"en","fr_CA":"fr","de_AT":"de",
		"es-419":"es","ko_KR":"ko","ja_JP":"ja","pt":"pt_BR","pt_PT":"pt_BR","pt-br":"pt_BR",
		"ru_RU":"ru","it_IT":"zh_CN","":"zh_CN"}
	for tag in systems:
		check(L10n.resolve(tag)==systems[tag],"Detect "+tag)
	check(L10n.resolve("fr_FR","ja")=="ja","Explicit preference wins")
	check(L10n.resolve("en_GB","",true)=="zh_CN","Headless default")
	check(L10n.resolve("en_GB","zh_TW",true)=="zh_TW","Explicit override in tests")
	check(L10n.resolve("pt_PT","invalid")=="pt_BR","Ignore invalid preference")
	var sample:=L10n.Book.new()
	sample.setup("en",1,[{"舞台":["舞台","Stage"],"第{0}场 · {1}":["","{1} act {0}"],"余 %.1f 米":["","%s m left"]}])
	check(sample.translate_text("第3场 · 舞台")=="Stage act 3","Reordered placeholders")
	check(sample.translate_text("余 3.7 米")=="3.7 m left","Decimal formatting")
	check(sample.translate_text("舞台\n余 3.7 米")=="Stage\n3.7 m left","No cross-line parameter capture")
	var panel:=Control.new()
	panel.process_mode=Node.PROCESS_MODE_DISABLED
	add_child(panel)
	var source:="最后一单，"
	var caption:=UI.label(panel,source,Rect2(0,0,115,40),24)
	var button:=UI.button(panel,source,Rect2(4,60,100,43),Callable())
	var entry:=LineEdit.new()
	entry.text=source
	entry.placeholder_text="送完收工！"
	panel.add_child(entry)
	var score:=Game.s.duplicate(true)
	check(not L10n.choose("not_a_locale"),"Reject unavailable locale")
	for i in L10n.CODES.size():
		var code:String=L10n.CODES[i]
		L10n._activate(code)
		await get_tree().process_frame
		var localized:=L10n.t(source)
		check(caption.text==source and button.text==source,code+" stable raw properties")
		check(caption.atr(source)==localized and button.atr(source)==localized,code+" automatic translation in frozen screen")
		check(entry.text==source and entry.atr(source)==source,code+" preserve editable text")
		check(entry.placeholder_text==L10n.t("送完收工！"),code+" translate placeholder only")
		check((localized==source)==(i==0),code+" translation exists")
		var px:=caption.get_theme_font_size("font_size")
		check(px>0 and px<=24,code+" bounds")
		print("LOCALE ",code," · ",localized," · font ",px," · ",caption.atr(source))
		caption.text="送完收工！"
		await get_tree().process_frame
		check(caption.atr(caption.text)==L10n.t("送完收工！"),code+" dynamic content")
		caption.text=source
	for ch in "廣東實驗室料理검사요리사キッチンёЁçñßéã":
		check(UI.FONT.has_char(ch.unicode_at(0)) or L10n.FALLBACK.has_char(ch.unicode_at(0)),"Packaged glyph "+ch)
	L10n._activate("zh_CN")
	await get_tree().process_frame
	check(caption.get_theme_font_size("font_size")==24,"Restore authored size")
	L10n._activate(original)
	check(score==Game.s,"No game state mutations")
	panel.free()
	await Sound.shutdown()
	print("LOCALIZATION · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
