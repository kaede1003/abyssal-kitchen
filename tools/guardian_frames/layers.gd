extends SceneTree
## Extract registration points and texture layers from the real, mobile rig.
## Run with --script res://tools/guardian_frames/layers.gd -- <output folder>.
const PARTS:={1:["crown"],4:["arm"],5:["tail"],6:["mast"],7:["canopy"],8:["antler"],
	9:["fin"],10:["wing_l","wing_r","fan_l","fan_r"],11:["flow"],111:["flow"],
	12:["oar"],13:["wing","far"],14:["drill"],15:["far","arm"],16:["swing"]}

func _initialize()->void:
	call_deferred("_bake")

func _bake()->void:
	var dest:=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dest)
	var rig=load("res://game/world/warden_rig.gd")
	var file:=FileAccess.open(dest.path_join("rig.tsv"),FileAccess.WRITE)
	for id in PARTS:
		var r=rig.rig(id,true)
		for key in PARTS[id]:
			var bone:int=r.bones.find(key)
			var index:int=r.skins.find_custom(func(skin):return skin.root==bone)
			assert(index!=-1,key)
			var skin=r.skins[index]
			var img:Image=skin.texture.get_image()
			if img.is_compressed():img.decompress()
			var origin:Vector2=r.center+skin.rest[0]/r.unit
			var pivot:Vector2=r.center+r.pivot[bone]/r.unit
			var stem:String="B%03d_"%id+key
			var status:=img.save_png(dest.path_join(stem+".png"))
			assert(status==OK,stem)
			file.store_line("%s\t%d\t%d\t%d\t%d\t%.9f"%[stem,origin.x,origin.y,pivot.x,pivot.y,r.unit])
	file.close()
	quit()
