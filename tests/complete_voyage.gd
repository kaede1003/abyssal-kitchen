extends "res://tests/story_trace.gd"
## Continue a story morning after the optional expeditions. Take both
## combat branches, including the heart of the shrimp and the city crab.
func _reef_plan()->Array:
	return [0,0,0,1]


func _sortie(goal:int,station:Dictionary={})->bool:
	if goal==ConvoyInputs.GOAL:station.picks[2]=1
	return await super._sortie(goal,station)
