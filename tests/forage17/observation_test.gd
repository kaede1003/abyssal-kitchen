extends RefCounted
## The fake has no tiles, objects, map seed or ore names. It records every
## physical query so revealing a hidden cell, even accidentally, fails.
const Runner:=preload("res://tests/forage17/runner.gd")
var width:=21
var depth:=8
var half_width:=10
var seen:=PackedByteArray()
var sight:={"visible":PackedByteArray()}
var cave:RefCounted:
	get:return self
var reads:=[]
var wall:=true


func solid(x:int,y:int)->bool:
	reads.append(Vector2i(x,y))
	return wall


func center_of(cell:Vector2i)->Vector2i:
	return cell


func fluid_at(p:Vector2i)->String:
	reads.append(p)
	return "swamp"


func check()->bool:
	seen.resize(width*(depth+1))
	sight.visible.resize(seen.size())
	var body:=Vector2i(0,4)
	var cell:=body+Vector2i.RIGHT
	# Even accidental stray light must not expose an undiscovered tile.
	sight.visible.fill(1)
	if Runner._score(self,body,1)!=70 or not reads.is_empty():return false
	sight.visible.fill(0)
	seen.fill(1)
	if Runner._score(self,body,1)!=0 or not reads.is_empty():return false
	sight.visible[cell.y*width+cell.x+half_width]=1
	if Runner._score(self,body,-1)!=0 or not reads.is_empty():return false
	if Runner._score(self,body,1)!=1 or reads!=[cell]:return false
	reads.clear()
	wall=false
	return Runner._score(self,body,1)==-6 and reads==[cell,cell]
