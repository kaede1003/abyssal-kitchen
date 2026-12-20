extends Resource
## An attack reel. Every painted frame also records all of its world-unit
## joint bases, including the blade planes and the three links of each leg.
## Front/back contact corrections never need to guess from an alpha mask.
@export var unit:=1.
@export var count:=0
@export var joints:=0
@export var matrices:=PackedFloat32Array()
@export var locations:=PackedInt32Array() # page, x, y, w, h, pivot x/y
@export var order:=PackedStringArray()
@export var ticks:=PackedInt32Array()


func add_pose(bones:Array[Transform2D])->void:
	joints=bones.size()
	for xf in bones:
		matrices.append_array(PackedFloat32Array([xf.x.x,xf.x.y,xf.y.x,xf.y.y,xf.origin.x,xf.origin.y]))
	count+=1


func read(index:int,root:Transform2D)->Array[Transform2D]:
	var result:Array[Transform2D]=[]
	var p:=index*joints*6
	var f:=matrices
	for j in joints:
		result.append(root*Transform2D(Vector2(f[p],f[p+1]),Vector2(f[p+2],f[p+3]),Vector2(f[p+4],f[p+5])))
		p+=6
	return result
