extends "res://game/world/chapter_base.gd"

func complete(d,choice:=0,fanfare:=true)->void:
	if task.get("returning",false) or d.hp<=0 or d.recovering:return
	task.returning=true
	task.choice=choice
	d.reef.transfer(d,site.index)
	var note:String=site.choices[choice]
	if site.index==2:
		var lower:int=Game.Reef.manifest(Game.s)[3].y
		note+="   ↓   %d m"%lower
	d.hint(site.title+"  ·  "+note,2.2)
	if fanfare:Sound.fx("win")
