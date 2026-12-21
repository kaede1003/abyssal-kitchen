extends Node
## Inspect the actual release file, not a separately authored chapter list.
## Optionally compare previously played partial reels against this edition.
const Tape=preload("res://game/replay/tape.gd")
const Actions=preload("res://game/replay/actions.gd")
const Shelf=preload("res://game/replay/shelf.gd")
var reel:=Tape.new()
var prior:Array[Dictionary]=[]
var args:={}
var chapters:Array=[]
var elapsed:=0
var harvests:=0
var meals:=0
var tabs:=0
var flight:=false
var focus_seen:={}
var installed:={}
var boosted:={}
var had_table:=false
var next_tick:={}
var latest_phase:=""
var end_stats:={}


func _ready()->void:
	Game.test_mode=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--match="):
			var spec:=arg.trim_prefix("--match=")
			var index:=int(spec.get_slice(":",0))
			var previous:=Tape.new()
			if not previous.open(spec.substr(spec.find(":")+1)):
				push_error(previous.error)
				get_tree().quit(1)
				return
			prior.append({"start":index,"source":previous})
		elif arg.begins_with("--"):args[arg.trim_prefix("--").get_slice("=",0)]=arg.substr(arg.find("=")+1)
	var ok:=reel.open(args.get("reel","")) and _inspect()
	if not ok:push_error("Incomplete replay or verification mismatch at "+str(chapters.size()+1)+" "+reel.error)
	for match_reel in prior:match_reel.source.close()
	reel.close()
	await Sound.shutdown()
	get_tree().quit(int(not ok))


func _inspect()->bool:
	for index in reel.info.parts.size():
		var p:=reel.get_part(index)
		if p.is_empty():return false
		for match_reel in prior:
			var offset:int=match_reel.start
			var source:Tape=match_reel.source
			if index<offset or index>=offset+source.info.parts.size():continue
			if source.get_part(index-offset)!=p:return false
		var s:Dictionary=p.state
		if not Game.storage._valid(s):return false
		var mode:String=s.mode
		var geo:int=s.world.continent.relief
		var is_story:bool=mode=="story"
		if is_story and (geo!=42 or s.seed_id!=42 or p.title.contains("移泊")):return false
		if index==0 and (p.phase!="intro" or s.day!=1 or not is_story):return false
		if p.phase in Game.PlanetSky.SURFACES:
			var t:=Game.PlanetSky.ticks(s)
			if next_tick.has(s.seed_id) and latest_phase!="dinner" and t<next_tick[s.seed_id]:return false
			next_tick[s.seed_id]=t+p.ticks
			latest_phase=p.phase
		if p.phase=="dive":
			harvests+=1
			# The three optional den bosses share ordinary ruins, so their
			# chests may award an inlay on the original expedition. A new
			# dedicated inlay sortie would bias the route and is forbidden.
			if Game.Rig.enabled(s) and int(p.extra.get("goal",-1))>=500:return false
		if p.phase=="dinner":meals+=1
		if p.phase=="credits":
			if s.repaired!=3 or not s.story_complete or not s.boss_dead:return false
			end_stats={"day":s.day,"stats":s.stats,"parts":s.repaired,"clues":s.clues,"money":s.credits,
				"assays":s.world.atlas.get("assays",{}),"crew":s.crew,"inlays":s.world.atlas.get("inlays",{}),
				"chapters":s.world.atlas.get("chapters",{}),"traces":s.world.atlas.get("traces",{})}
			if end_stats.chapters.size()!=8 or s.stats.get("den_victories",0)<3:return false
			if Game.Rig.enabled(s):
				end_stats["cores"]=s.world.atlas.get("cores",{})
				end_stats["rig"]=s.get("deep_rig",{})
				if end_stats.cores.size()<4:return false
				for i in 3:
					if Game.Rig.rank(s,i)!=installed.get(str(i),0) or Game.Rig.rank(s,i)==0:return false
			elif end_stats.inlays.size()!=16:return false
		if index==reel.info.parts.size()-1 and (is_story or p.phase!="base" or s.day!=2 or s.visited<2):return false
		var map_at:=-1
		for event in p.events:
			var a:Array=event[2]
			if not Actions.valid(p.phase,event[1],a):return false
			if event[1]=="dive" and a==["key",KEY_TAB] and map_at<0:
				tabs+=1
				map_at=event[0]
			if event[1]=="story" and a[0]=="pattern":had_table=true
			if event[1]=="story" and a[0]=="rig_fit":
				var rows:Dictionary=boosted if a[2] else installed
				rows[str(a[1])]=int(rows.get(str(a[1]),0))+1
			if event[1]=="story" and a[0]=="tune":focus_seen[str(a[1])]=true
			if event[1]=="story" and a[0]=="well" and not is_story and a[1]!=s.site_x and p.ticks-event[0]>=180:flight=true
		chapters.append([index+1,Shelf.duration(elapsed),p.title,mode,s.day,p.phase,p.ticks,s.seed_id,geo,
			int(s.world.get("district",0)),map_at,elapsed])
		elapsed+=int(p.ticks)
	for match_reel in prior:
		if match_reel.start<0 or match_reel.start+match_reel.source.info.parts.size()>chapters.size():return false
	if end_stats.has("rig"):
		if boosted.is_empty():return false
		end_stats.boosts=boosted
	elif not focus_seen.has_all(["5","10"]) or not had_table:return false
	if harvests!=meals or not flight or tabs<3 or elapsed!=reel.info.total or end_stats.is_empty():return false
	var out:=FileAccess.open(args.index,FileAccess.WRITE)
	if not out:return false
	out.store_string(JSON.stringify({"title":reel.info.title,"version":reel.info.game_version,"frames":elapsed,
		"chapters":chapters,"dinner":meals,"dive":harvests,"maps":tabs,"story":end_stats},"\t"))
	out.close()
	print("VERIFIED ",chapters.size()," chapters · ",elapsed," ticks · ",meals," service cycles · ",tabs," maps · ",prior.size()," replay comparisons")
	return true
