extends RefCounted
## A closed data grammar. Imported bytes can never name a type, load a
## resource, instantiate an object or call a method. Keys preserve order.
## Signed integers and IEEE-754 numbers keep the simulation's exact values.
const MAX_RAW:=64*1024*1024
const MAX_ITEMS:=4_500_000
const MAX_CONTAINER:=350_000
const MAX_DEPTH:=40
const MAX_TEXT:=18*1024*1024
enum {NIL, NO, YES, INTEGER, REAL, TEXT, LIST, MAP, VEC, CELL, BYTES, INTS, LONGS, SINGLES, DOUBLES, STRINGS, POINTS}
var stream:=StreamPeerBuffer.new()
var left:=MAX_ITEMS
var failed:=false


func encode(value:Variant)->PackedByteArray:
	_put(value,0)
	if failed or stream.get_size()>MAX_RAW:return PackedByteArray()
	return stream.data_array


func decode(data:PackedByteArray)->Dictionary:
	if data.size()>MAX_RAW:return {}
	stream.data_array=data
	var result:Variant=_get_value(0)
	if failed or stream.get_available_bytes()!=0 or not result is Dictionary:return {}
	return result


func _put(value:Variant,depth:int)->void:
	left-=1
	if depth>MAX_DEPTH or left<0 or stream.get_position()>=MAX_RAW:
		failed=true
		return
	match typeof(value):
		TYPE_NIL:stream.put_u8(NIL)
		TYPE_BOOL:stream.put_u8(YES if value else NO)
		TYPE_INT:
			stream.put_u8(INTEGER)
			stream.put_64(value)
		TYPE_FLOAT:
			if not is_finite(value):failed=true;return
			stream.put_u8(REAL)
			stream.put_double(value)
		TYPE_STRING,TYPE_STRING_NAME:
			# Dot assignment to a new dictionary key can intern its name.
			# Normalize to text, never intern names supplied by a recording.
			var string:=String(value)
			if string.length()>MAX_TEXT:failed=true;return
			var bytes:PackedByteArray=string.to_utf8_buffer()
			if bytes.size()>MAX_TEXT or bytes.has(0):failed=true;return
			stream.put_u8(TEXT)
			stream.put_u32(bytes.size())
			stream.put_data(bytes)
		TYPE_DICTIONARY:
			if value.size()>MAX_CONTAINER:failed=true;return
			stream.put_u8(MAP)
			stream.put_u32(value.size())
			for key in value:
				if not (key is String or key is StringName or key is int):failed=true;return
				_put(key,depth+1)
				if failed:return
				_put(value[key],depth+1)
				if failed:return
		TYPE_VECTOR2:
			if not value.is_finite():failed=true;return
			stream.put_u8(VEC)
			stream.put_double(value.x)
			stream.put_double(value.y)
		TYPE_VECTOR2I:
			stream.put_u8(CELL)
			stream.put_32(value.x)
			stream.put_32(value.y)
		TYPE_PACKED_BYTE_ARRAY:
			if value.size()>MAX_TEXT:failed=true;return
			stream.put_u8(BYTES)
			stream.put_u32(value.size())
			stream.put_data(value)
		TYPE_ARRAY,TYPE_PACKED_INT32_ARRAY,TYPE_PACKED_INT64_ARRAY,TYPE_PACKED_FLOAT32_ARRAY,TYPE_PACKED_FLOAT64_ARRAY,TYPE_PACKED_STRING_ARRAY,TYPE_PACKED_VECTOR2_ARRAY:
			if value.size()>MAX_CONTAINER:failed=true;return
			var tag:=LIST
			match typeof(value):
				TYPE_PACKED_INT32_ARRAY:tag=INTS
				TYPE_PACKED_INT64_ARRAY:tag=LONGS
				TYPE_PACKED_FLOAT32_ARRAY:tag=SINGLES
				TYPE_PACKED_FLOAT64_ARRAY:tag=DOUBLES
				TYPE_PACKED_STRING_ARRAY:tag=STRINGS
				TYPE_PACKED_VECTOR2_ARRAY:tag=POINTS
			stream.put_u8(tag)
			stream.put_u32(value.size())
			for item in value:
				_put(item,depth+1)
				if failed:return
		_:failed=true


func _fault()->Variant:
	failed=true
	return null


func _get_value(depth:int)->Variant:
	left-=1
	if depth>MAX_DEPTH or left<0 or stream.get_available_bytes()<1:return _fault()
	var tag:=stream.get_u8()
	var n:=stream.get_available_bytes()
	match tag:
		NIL:return null
		NO:return false
		YES:return true
		INTEGER:
			if n<8:return _fault()
			return stream.get_64()
		REAL:
			if n<8:return _fault()
			var f:=stream.get_double()
			return f if is_finite(f) else _fault()
		CELL:
			if n<8:return _fault()
			return Vector2i(stream.get_32(),stream.get_32())
		VEC:
			if n<16:return _fault()
			var pt:=Vector2(stream.get_double(),stream.get_double())
			return pt if pt.is_finite() else _fault()
		TEXT,BYTES:
			if n<4:return _fault()
			var length:=stream.get_u32()
			if length>MAX_TEXT or length>n-4:return _fault()
			if length==0:return "" if tag==TEXT else PackedByteArray()
			var bytes:PackedByteArray=stream.get_data(length)[1]
			if tag==BYTES:return bytes
			var text:=bytes.get_string_from_utf8()
			if bytes.has(0) or text.to_utf8_buffer()!=bytes:return _fault()
			return text
		MAP,LIST,INTS,LONGS,SINGLES,DOUBLES,STRINGS,POINTS:
			if n<4:return _fault()
			var count:=stream.get_u32()
			if count>MAX_CONTAINER or count>left or count>n-4:return _fault()
			if tag==MAP:
				var result:={}
				for i in count:
					var key:Variant=_get_value(depth+1)
					if failed or not (key is String or key is int) or result.has(key):return _fault()
					var item:Variant=_get_value(depth+1)
					if failed:return null
					result[key]=item
				return result
			var items:=[]
			for i in count:
				var item:Variant=_get_value(depth+1)
				if failed:return null
				match tag:
					INTS:
						if not item is int or item< -2147483648 or item>2147483647:return _fault()
					LONGS:
						if not item is int:return _fault()
					SINGLES,DOUBLES:
						if not item is float or (tag==SINGLES and absf(item)>3.4028234663852886e38):return _fault()
					STRINGS:
						if not item is String:return _fault()
					POINTS:
						if not item is Vector2:return _fault()
				items.append(item)
			match tag:
				INTS:return PackedInt32Array(items)
				LONGS:return PackedInt64Array(items)
				SINGLES:return PackedFloat32Array(items)
				DOUBLES:return PackedFloat64Array(items)
				STRINGS:return PackedStringArray(items)
				POINTS:return PackedVector2Array(items)
			return items
	return _fault()
