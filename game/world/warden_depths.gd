extends RefCounted
## Registration points in source pixels. Dorsal buildings stay rigid while the
## flukes trail the spine. The wings, oar, heavy fist and pendulum have their
## own depth layers so they can pass across the ribcage, chest and clock.
const DEEP := {
	9: [210.,Vector2(278,360),[
		["town","body",282,326,295,195,160],
		["brow","body",194,312,29,316,79],
		["chin","body",161,389,45,380,56],
		["tail","body",379,354,510,338,90],
		["fluke","tail",518,352,559,277,73],
		["fin","body",248,375,350,467,88],
		["fin_tip","fin",357,466,435,507,62],
		["far","body",132,420,184,489,44]
	],[
		["fin",[226,369,268,368,329,397,386,444,459,497,455,534,315,523,258,421],1,
			[[387,406,99],[406,449,-136]]]
	]],
	10: [126.,Vector2(313,278),[
		["ribs","body",318,289,319,173,65],
		["royal","ribs",319,200,319,110,54],
		["gown","body",316,288,316,437,76],
		["silk","gown",313,437,302,560,55],
		["wing_l","body",288,247,130,179,126],
		["cusp_l","wing_l",127,157,36,76,86],
		["wing_r","body",352,247,511,174,128],
		["cusp_r","wing_r",504,157,600,76,86],
		["fan_l","body",288,288,77,367,86],
		["fan_r","body",349,288,546,370,86],
		["veil_l","body",271,355,131,489,64],
		["veil_r","body",371,355,504,486,64]
	],[
		["wing_l",[0,0,242,0,242,209,281,246,268,262,203,264,154,301,0,305],0,[],39],
		["wing_r",[395,0,629,0,629,342,533,342,478,301,405,266,356,255,389,226],0,[],39],
		["fan_l",[0,304,127,297,205,283,277,262,238,339,169,398,43,447,0,435],0,[],29],
		["fan_r",[366,268,466,287,529,319,629,351,629,447,472,419,400,366],0,[],29]
	]],
	11: [94.,Vector2(265,185),[
		["mane","body",191,196,82,176,82],["muzzle","mane",91,161,22,222,43],
		["flow","body",352,184,474,200,90],["fire","flow",474,200,601,183,78],
		["arm","body",181,224,84,313,54],["elbow","arm",90,284,56,327,29],
		["hip","body",297,216,382,274,56],["foot","hip",383,265,445,307,41]
	], [
		["flow",[311,0,621,0,621,299,467,299,432,273,405,256,368,217,334,194,326,162,343,145],0,[],45]
	]],
	111: [79.,Vector2(258,122),[
		["mane","body",182,103,99,72,74],["muzzle","mane",83,68,35,129,45],
		["flow","body",368,100,475,76,100],["fire","flow",475,76,587,160,95],
		["arm","body",177,131,77,213,53],["elbow","arm",88,184,49,234,34],
		["hip","body",306,122,391,170,58],["foot","hip",400,163,449,195,43]
	], [
		["flow",[316,0,621,0,621,215,452,215,421,169,395,158,354,125,322,118,333,95],0,[],51]
	]],
	12: [105.,Vector2(309,316),[
		["keel","body",315,514,70,462,110],
		["stern","body",341,523,592,473,98],
		["back","body",324,306,276,181,115],
		["skull","back",270,204,204,123,69],
		["cloak","back",319,192,472,230,74],
		["sash","body",355,281,553,327,62],
		["upper","back",282,222,293,250,26],
		["fore","body",293,250,204,271,36],
		["oar","fore",204,260,79,60,65],
		["lantern","oar",67,64,64,182,59]
	],[
		["oar",[0,0,85,0,155,154,168,161,206,238,222,254,227,278,300,405,411,599,390,603,271,389,204,280,188,266,183,246,149,189,132,154,116,141,107,252,0,262],1,
			[[248,300,42],[335,486,35],[486,566,44]]]
	]],
	13: [142.,Vector2(288,308),[
		["crest","body",255,264,176,283,65],
		["bill","crest",170,299,95,332,52],
		["wing","body",269,296,431,182,144],
		["quills","wing",441,198,568,71,100],
		["far","body",202,247,120,93,101],
		["talon","body",239,375,159,481,90],
		["talon_far","body",182,367,87,429,71],
		["claws","talon",151,463,182,540,57],
		["stream","body",314,403,462,485,76],
		["ribbon","stream",461,484,586,525,79]
	],[
		["wing",[237,286,342,210,367,133,407,90,456,0,627,0,627,366,434,354,351,371,300,346,251,335],1],
		["far",[0,0,221,0,235,96,195,189,184,217,96,264,0,235],0]
	]],
	14: [98.,Vector2(425,249),[
		["drill","body",210,214,8,228,59],
		["brow","body",397,130,260,135,66],
		["hinge","body",400,248,301,271,64],
		["jaw","hinge",308,283,231,313,51],
		["cowl","body",454,157,491,103,78],
		["vent","body",439,193,480,245,57]
	], [
		["drill",[0,142,186,142,199,161,219,166,223,205,200,249,187,275,0,275],1]
	]],
	15: [171.,Vector2(307,396),[
		["kettle","body",302,374,307,196,175],
		["smoke","kettle",319,100,423,34,98],
		["far","body",124,271,72,363,84],
		["hammer","far",89,357,50,475,85],
		["arm","body",481,284,561,342,117],
		["piston","arm",519,352,526,439,100],
		["anvil","piston",503,461,461,517,85],
		["shin_l","body",226,434,217,554,72],
		["boot_l","shin_l",222,551,177,587,79],
		["shin_r","body",356,430,403,552,70],
		["boot_r","shin_r",403,553,404,611,72]
	],[
		["arm",[436,289,460,261,485,252,526,282,583,274,639,324,639,587,504,568,439,530,417,490,421,465,432,445,439,380,450,341,430,313],1,[],52]
	]],
	16: [83.,Vector2(303,240),[
		["housing","body",300,229,317,144,152],
		["moon","body",172,235,74,192,67],
		["sun","body",437,232,518,257,69],
		["banner_l","body",153,286,176,460,55],
		["banner_r","body",443,286,437,460,55],
		["swing","body",302,330,302,551,41],
		["ruby","swing",303,530,309,611,82]
	],[
		["swing",[292,346,314,346,310,486,321,523,357,568,341,664,265,664,244,562,282,521,294,476],1,
			[[347,480,-22]]]
	]]
}


static func layout(no: int) -> Array:
	return DEEP[no]


static func pose(no: int, t: float, q: float, hit: float, open: float, walk: float) -> Dictionary:
	var swell := sin(t * 2.4)
	var thrust := q - hit
	match no:
		9:
			# The hull is level at rest. During a breach the flippers lead
			# and the last vertebra turns a fraction of a beat later.
			var stroke := sin(t*3.3)
			return {"body":[.042*swell+.16*q-.13*hit,5.*q-7.*hit,2.*swell],
				"town":-.02*swell,"brow":.045*q,"chin":-.055-.16*q+.052*hit,
				"tail":.17*stroke-.19*q+.24*hit,"fluke":.27*sin(t*3.3-.95)-.22*hit,
				"fin":.21*sin(t*3.3+1.)+.24*q-.36*hit,"fin_tip":.13*stroke-.15*hit,
				"far":-.12*stroke+.15*thrust}
		10:
			var beat := cos(t*7.8+open*PI*.6)
			var flex := .11*beat-.21*q+.32*hit
			return {"body":[.042*swell,0.,-1.6*beat-3.*q+4.*hit],
				"ribs":.036*thrust,"royal":.08*sin(t*2.)+.13*hit,
				"gown":.068*sin(t*2.7)-.095*hit,"silk":.15*sin(t*2.7-.74)+.18*q,
				"wing_l":flex,"wing_r":-flex,
				"cusp_l":.12*sin(t*7.8)-.14*q,"cusp_r":-.12*sin(t*7.8)+.14*q,
				"fan_l":-flex*.6,"fan_r":flex*.6,
				"veil_l":-.12*sin(t*4.7)-.27*q,"veil_r":.12*sin(t*4.7)+.27*q}
		11,111:
			# Two physical bodies share a focus point but run out of phase.
			var side := 1. if no==11 else -1.
			var angle := t*2.6
			var step := sin(t*8.6)*side
			var reach := .24*step+.35*q-.27*hit
			var gulf := 18.+4.*open+5.*q-6.*hit
			return {"body":[-.12*side*cos(angle)-.12*hit,
					side*(16.*sin(angle)+13.*q-17.*hit),-side*gulf+side*4.*cos(angle)],
				"arm":-reach,"elbow":.14*step+.14*thrust,"hip":reach,"foot":-.26*step+.17*q,
				"mane":-.12*thrust-.04*step,"muzzle":.19*hit,
				"flow":.16*side*sin(t*4.)-.14*q,"fire":.25*side*sin(t*4.-.93)+.27*hit}
		12:
			var row := .097*sin(t*2.65)-.21*q+.21*hit
			return {"body":[.025*swell-.04*thrust,0.,1.3*swell],
				"keel":.014*swell,"stern":-.012*swell,"skull":.091*swell+.19*hit,
				"back":.075*swell+.105*thrust,"cloak":-.10*sin(t*4.8)-.08*q,
				"sash":-.13*sin(t*4.8-.8)-.14*hit,"upper":-.5*row,"fore":.09*row,
				"oar":row,"lantern":-row-.12*sin(t*2.65-.63)-.30*hit}
		13:
			var flap := sin(t*7.4)
			var pulse := .25*flap-.16*q+.31*hit
			return {"body":[.04*flap+.10*q-.17*hit,3.*q-7.*hit,2.4*flap-4.*q],
				"wing":pulse,"quills":.17*sin(t*7.4-.76)+.21*hit,
				"far":-.77*pulse,"crest":-.12*q+.12*hit,"bill":-.064*flap+.08*hit,
				"talon":-.16*flap+.19*q-.39*hit,"claws":.28*hit-.11*q,
				"talon_far":-.12*flap+.19*q-.31*hit,
				"stream":.11*sin(t*4.)-.19*hit,"ribbon":.18*sin(t*4.-1.)+.25*q}
		15:
			# Each boot rises only on the recovery half of its own stride.
			var heel := sin(t*5.1)*walk
			var step := cos(t*5.1)*walk
			return {"body":[.028*heel+.035*q-.071*hit,3.*q-6.*hit,-2.*absf(step)],
				"shin_l":.14*heel,"shin_r":-.14*heel,
				"boot_l":[-.14*heel,0.,-5.*maxf(0.,step)],"boot_r":[.14*heel,0.,5.*minf(0.,step)],
				"kettle":[-.025*heel,0.,.9*swell-3.*q+4.*hit],"smoke":.043*sin(t*4.3),
				"far":-.12*heel-.16*q+.19*hit,"hammer":.12*heel+.13*q-.12*hit,
				"arm":[.14*heel-.27*q+.51*hit,0.,-5.*q],"piston":.13*q-.23*hit,
				"anvil":[-.06*heel+.09*hit,0.,-4.*q+4.*hit]}
		16:
			var swing := .35*sin(t*3.14)*(.83+open*.31)*(1.-q)+.42*q-.50*hit
			var orbit := sin(t*1.57)
			return {"body":[.024*swell,0.,1.65*swell-.9*q],
				"housing":[.036*thrust,0.,-2.*hit],"swing":swing,"ruby":-.11*swing,
				"banner_l":.082*sin(t*2.1)+.13*hit,"banner_r":.082*sin(t*2.1+.4)-.13*hit,
				"moon":[.13*orbit,-2.*q,3.2*orbit],"sun":[.13*orbit,2.*q,-3.2*orbit]}
	return {}
