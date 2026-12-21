extends RefCounted
## A local sidereal clock, separate from the service-day counter. Whole
## physics ticks only: no system clock, district coordinate or shared RNG.
const HZ:=60
const PERIOD:=[184,163,208,236,198,169,217,150]
const FRONT:=[29,22,24,33,25,19,31,23]
const WEATHER:=[
	["晴岚","积云","过境阵雨"],["晴沙","流沙风","赤砂风暴"],["叶间晴","暖雨","雨幕"],
	["霜晴","飘雪","白障"],["静潮","涨潮","巨浪"],["电离晴空","积雷云","紫电风暴"],
	["微霭","孢子雾","腐雾倒灌"],["赤晴","落灰","炽焰雨"]]
const KEY:="sky_ticks"
const SURFACES:=["base","dive","dinner","ending","landing"]


static func _store(s:Dictionary)->Dictionary:
	var world:Dictionary=s.get("world",{})
	return world.get("atlas",world)


static func period(s:Dictionary)->int:
	return HZ*(PERIOD[clampi(int(s.get("climate",0)),0,7)]+posmod(int(s.get("seed_id",42)),17)-8)


static func ticks(s:Dictionary)->int:
	var a:=_store(s)
	if a.has(KEY):return int(a[KEY])
	var twilight:bool=s.get("evening",false) or s.get("phase","")=="dinner"
	return period(s)*maxi(0,int(s.get("day",1))-1)+roundi(period(s)*(.726 if twilight else .275))


static func advance(s:Dictionary,n:=1)->void:
	if n>0 and s.has("world") and s.get("phase","") in SURFACES:
		_store(s)[KEY]=ticks(s)+n


# A service transition can skip an uneventful afternoon or the night's
# rest. Staying at the camp, winch or restaurant never skips local time.
static func align(s:Dictionary,now:int,morning:bool)->int:
	var span:=period(s)
	var phase:=float(now%span)/span
	var target:=.275 if morning else .726
	if not morning and (phase>=target or phase<.24):return now
	var skip:=posmod(roundi(target*span)-now,span)
	return now+skip


static func settle(s:Dictionary,morning:bool)->void:
	if s.has("world"):_store(s)[KEY]=align(s,ticks(s),morning)


static func valid(w:Dictionary)->bool:
	var a:Variant=w.get("atlas",w)
	return a is Dictionary and a.get(KEY,0) is int and a.get(KEY,0)>=0 and a.get(KEY,0)<1000000000000


# Winds form in separate seeded fronts. Between fronts the easing keeps
# acceleration continuous. Each block of four includes a lull and a crest.
static func _front(seed_id:int,id:int,k:int)->float:
	var block:=floori(float(k)/4.)
	var roll:=posmod(hash(Vector3i(seed_id,id,block)),2)
	var offset:=posmod(k,4)
	var salt:=posmod(hash(Vector3i(seed_id,id+7,k)),101)*.001
	if offset==2*roll:return .06+salt
	if offset==2-2*roll:return .89+salt
	return [.40,.54,.53,.44,.48,.56,.58,.51][id]+salt


static func sample(s:Dictionary)->Dictionary:
	var id:=clampi(int(s.get("climate",0)),0,7)
	var seed_id:=int(s.get("seed_id",42))
	var now:=ticks(s)
	var clock:=float(now)/HZ
	var phase:=float(now%period(s))/period(s)
	var night:=1.-smoothstep(.202,.326,phase)+smoothstep(.678,.798,phase)
	var dawn:=smoothstep(.19,.257,phase)*(1.-smoothstep(.257,.36,phase))
	var sunset:=smoothstep(.612,.725,phase)*(1.-smoothstep(.725,.806,phase))
	var pos:float=clock/float(FRONT[id])+posmod(hash(Vector2i(seed_id,9551)),701)*.1
	var k:=floori(pos)
	var blend:=smoothstep(.18,.93,pos-k)
	var force:=lerpf(_front(seed_id,id,k),_front(seed_id,id,k+1),blend)
	var wind:=sin((pos+seed_id%17)*.77)*(.26+force*.74)
	return {"id":id,"phase":phase,"clock":clock,"night":night,"dawn":dawn,"sunset":sunset,
		"force":force,"wind":wind,"weather":WEATHER[id][0 if force<.30 else (1 if force<.67 else 2)]}
