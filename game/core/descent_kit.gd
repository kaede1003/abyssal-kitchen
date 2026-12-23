extends RefCounted
## Presets swap a tool and its harness, never a permanent upgrade. Only the
## identifier is saved. A new hull or a workshop upgrade immediately applies.
const IDS := ["standard","light","heavy"]
const LABEL := {"standard":"标准配装","light":"轻装速采","heavy":"重装寻宝"}
const TOOL := {"standard":"通用工具组","light":"伸缩采集钳","heavy":"钨钢冲击头"}
const BONUS := {"standard":"常规负载","light":"横移+15%  采收+1米","heavy":"钻速+20%  背包+25%"}
const COST := {"standard":"","light":"载重和容量 −20%","heavy":"供氧−15%  横移−10%"}
const NOTE := {
	"standard":"按当前飞船和装备的原有性能下井。",
	"light":"延长野生生物的采收距离，视线不能被阻挡。\n当日鲜食每单多收 %d 星币，最多三单。",
	"heavy":"载重与容量同步提高，仍须安装对应的深层抗压罩。\n带回遗物或模组并服务三人，获得 %d 星币。"
}
const SCALE := {
	"standard":{},
	"light":{"move":1.15,"weight":.8,"volume":.8},
	"heavy":{"move":.9,"weight":1.25,"volume":1.25,"drill":1.2,"oxygen":.85}
}
const EXTRA_REACH := 20.0

static func available(state:Dictionary)->bool:
	return state.get("world",{}).has("continent")

static func current(state:Dictionary)->String:
	var id:Variant=state.get("kit","standard")
	return id if id is String and id in IDS and available(state) else "standard"

static func can_change(state:Dictionary)->bool:
	return available(state) and state.get("phase","")=="base" and not state.get("evening",false)

static func scale_value(state:Dictionary,key:String,base:float)->float:
	var rates:Dictionary=SCALE[current(state)]
	if not rates.has(key):return base
	var scaled:=base*float(rates[key])
	if key in ["oxygen","volume"]:return roundf(scaled)
	return snappedf(scaled,.01)
