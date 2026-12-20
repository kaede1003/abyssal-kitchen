extends Translation
## Resolve on the rendering side of tr(). Engine properties and save data
## always retain the original text, including in paused replay subtrees.
const MAX_CACHE:=4096
const TOKEN:="\\{([0-9]{1,2})\\}|%[-+0-9.]*[disufx]"
var _tokens:=RegEx.create_from_string(TOKEN)
var _han:=RegEx.create_from_string("[一-龥㐀-䶿]")
var _exact:={}
var _memo:={}
var _templates:={}
var _phrases:={}
var _space:=true


func setup(code:String,column:int,tables:Array)->void:
	locale=code
	_space=code not in ["zh_TW","ja"]
	for table in tables:
		for key in table:
			var values:Variant=table[key]
			if not key is String or key.is_empty() or not values is Array or column>=values.size():continue
			var text:Variant=values[column]
			if not text is String or text.is_empty() or _exact.has(key):continue
			# Avoid platform-dependent substitutes for two punctuation glyphs.
			text=text.replace("₂","2").replace("\u202f"," ")
			if code in ["en","fr","de","es","pt_BR","ru"]:
				# The Chinese display face uses a full em apostrophe.
				text=text.replace("’","'")
			_exact[key]=text
			if not _tokens.search(key):
				if key.length()>1 and key.length()<=56 and _han.search(key):
					if not _phrases.has(key[0]):_phrases[key[0]]=[]
					_phrases[key[0]].append(key)
				continue
			_compile(key,text)
	for batch in _templates.values():
		batch.sort_custom(func(a,b):return a.weight>b.weight)
	for batch in _phrases.values():
		batch.sort_custom(func(a,b):return a.length()>b.length())


func _compile(source:String,translated:String)->void:
	source=source.replace("%%","%")
	translated=translated.replace("%%","%")
	var params:=_tokens.search_all(source)
	if params.is_empty() or params.size()>10:return
	var pattern:="\\A"
	var ids:=[]
	var pos:=0
	var anchor:=""
	var weight:=0
	for marker in params:
		var part:=source.substr(pos,marker.get_start()-pos)
		if part.length()>anchor.length():anchor=part
		weight+=part.length()
		pattern+="\\Q"+part+"\\E"
		var key:=marker.get_string()
		ids.append(int(marker.get_string(1)) if key.begins_with("{") else ids.size())
		# Bounded captures prevent broad keys from swallowing whole paragraphs.
		pattern+="([^\\r\\n]{1,154}?)" if key.begins_with("{") or key.ends_with("s") else "([-+0-9., ]{1,24})"
		pos=marker.get_end()
	var tail:=source.substr(pos)
	if tail.length()>anchor.length():anchor=tail
	if anchor.is_empty():return
	pattern+="\\Q"+tail+"\\E\\z"
	var chunks:=[]
	var slots:=[]
	pos=0
	for marker in _tokens.search_all(translated):
		chunks.append(translated.substr(pos,marker.get_start()-pos))
		var id:=int(marker.get_string(1)) if marker.get_string().begins_with("{") else slots.size()
		var group:=ids.find(id)
		if group<0:return
		slots.append(group+1)
		pos=marker.get_end()
	chunks.append(translated.substr(pos))
	var k:=anchor[0]
	if not _templates.has(k):_templates[k]=[]
	_templates[k].append({"anchor":anchor,"expression":RegEx.create_from_string(pattern),
		"weight":weight+tail.length(),"chunks":chunks,"slots":slots})


func _match(text:String,depth:int)->String:
	var best:Dictionary={}
	var capture:RegExMatch=null
	var visited:={}
	for ch in text:
		if visited.has(ch) or not _templates.has(ch):continue
		visited[ch]=true
		for rule in _templates[ch]:
			if not best.is_empty() and rule.weight<=best.weight:break
			if not text.contains(rule.anchor):continue
			var matched:RegExMatch=rule.expression.search(text)
			if matched:
				best=rule
				capture=matched
				break
	if not capture:return ""
	var output:PackedStringArray=[]
	for i in best.slots.size():
		output.append(best.chunks[i])
		output.append(_resolve(capture.get_string(best.slots[i]),depth+1))
	output.append(best.chunks[-1])
	return "".join(output)


func _combine(text:String)->String:
	var fragments:=PackedStringArray()
	var word:=false
	var i:=0
	while i<text.length():
		var ch:=text[i]
		var src:=""
		if _phrases.has(ch):
			for term in _phrases[ch]:
				if text.substr(i,term.length())==term:
					src=term
					break
		if src.is_empty():
			fragments.append(ch)
			word=false
			i+=1
			continue
		if word and _space:fragments.append(" ")
		fragments.append(_exact[src])
		word=true
		i+=src.length()
	return "".join(fragments)


func _resolve(text:String,depth:int)->String:
	if _exact.has(text):return _exact[text]
	if text.is_empty() or text.length()>4096 or not _han.search(text):return text
	var plain:=text.strip_edges()
	if plain!=text and not plain.is_empty() and depth<4:
		var pos:=text.find(plain)
		return text.left(pos)+_resolve(plain,depth+1)+text.substr(pos+plain.length())
	if depth<4:
		var resolved:=_match(text,depth)
		if not resolved.is_empty():return resolved
		if text.contains("\n"):
			var lines:=text.split("\n")
			for i in lines.size():lines[i]=_resolve(lines[i],depth+1)
			return "\n".join(lines)
	return _combine(text)


func translate_text(text:String)->String:
	if _exact.has(text):return _exact[text]
	if _memo.has(text):return _memo[text]
	if text.is_empty() or text.length()>4096:return text
	var value:=_resolve(text,0)
	if _memo.size()>=MAX_CACHE:_memo.clear()
	_memo[text]=value
	return value


func _get_message(src_message:StringName,context:StringName)->StringName:
	if not context.is_empty():return &""
	var original:=String(src_message)
	var value:=translate_text(original)
	return &"" if value==original else StringName(value)
