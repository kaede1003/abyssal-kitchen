extends RefCounted
## The first eight skeletons are measured directly on the keeper paintings.
## [world width, registration point, bones, independent occluding layers].
## Each bone = [name, parent, pivot x/y, tip x/y, influence radius].
## A layer names the root of a whole joint hierarchy, never a rigid decal.
const SHALLOWS := {
	1: [116., Vector2(290,332), [
		["spine","body",405,391,270,292,99],
		["jaw","spine",310,340,182,368,44],
		["tongue","jaw",189,347,142,323,33],
		["tip","tongue",133,327,71,361,43],
		["crown","spine",256,263,278,151,45],
		["stem","crown",279,152,175,71,67],
		["bulb","stem",137,103,109,199,97],
		["bud_far","spine",338,273,359,165,62],
		["bud_near","body",408,293,456,212,68],
		["leaf","body",349,323,501,393,67],
		["heel","body",444,412,470,473,83],
		["arm","body",362,386,323,462,77],
		["foot","arm",340,452,322,505,94],
		["paw","body",174,384,126,476,76]
	], [
		["crown", [0,0,313,0,313,158,296,222,274,256,241,279,215,278,244,254,271,221,272,174,211,158,188,263,0,289],1],
		["tongue",[0,283,159,303,179,339,203,344,201,356,178,353,153,351,128,362,86,396,0,396],1]
	]],
	2: [153., Vector2(355,315), [
		["shell","body",417,314,375,124,246],
		["neck","body",220,338,68,306,116],
		["jaw","neck",130,345,51,405,54],
		["foot_far","body",151,404,66,479,84],
		["foot_back","body",423,425,389,486,82],
		["shoulder","body",290,344,273,412,84],
		["foot","shoulder",271,404,239,491,119],
		["haunch","body",578,354,609,423,77],
		["heel","haunch",608,413,651,482,82]
	]],
	3: [99., Vector2(271,344), [
		["thorax","body",247,363,257,223,81],
		["neck","thorax",261,224,253,132,95],
		["crown","neck",260,138,306,23,124],
		["sickle_l","thorax",227,247,165,289,48],
		["hook_l","sickle_l",165,289,167,136,40],
		["blade_l","hook_l",167,136,32,310,79],
		["barb_l","blade_l",32,310,25,409,55],
		["sickle_r","thorax",300,250,359,277,45],
		["hook_r","sickle_r",359,277,433,119,41],
		["blade_r","hook_r",433,119,520,300,75],
		["barb_r","blade_r",520,300,518,408,54],
		["wing_l","body",213,311,89,424,77],
		["hem_l","wing_l",97,403,41,572,79],
		["wing_r","thorax",302,266,486,403,88],
		["hem_r","wing_r",458,384,538,510,54],
		["tail","body",293,397,390,558,119],
		["foot_l","body",212,458,100,446,77],
		["spur_l","foot_l",133,425,46,657,79],
		["heel_l","body",204,509,160,621,58],
		["foot_r","body",275,472,376,493,80],
		["spur_r","foot_r",356,482,467,675,58],
		["heel_r","tail",471,514,534,655,58]
	], [
		["heel_r",[465,510,479,507,488,531,513,543,553,623,558,679,505,681,454,555],0,[],0],
		# The baked views own the complete wrist and elbow. Keep only
		# the two shoulder sockets on the thorax behind the new arms.
		["blade_l",[0,99,171,102,185,122,172,149,148,163,121,220,96,275,69,315,45,363,37,425,0,435],1,[],0],
		["hook_l",[134,106,207,111,204,223,180,263,180,302,158,309,119,288,126,165],1,[],0],
		["sickle_l",[145,270,185,261,226,233,239,247,226,261,178,308,145,308],1,[],15],
		["blade_r",[416,90,558,90,558,426,515,428,502,364,474,301,451,245,440,172,414,133],1,[],0],
		["hook_r",[336,270,379,176,392,91,442,90,450,146,428,224,404,275,387,285,371,294,346,293],1,[],0],
		["sickle_r",[287,250,305,238,349,257,376,258,376,294,346,293,325,278,297,264],1,[],16],
		["wing_l",[0,426,56,352,149,328,203,284,232,291,230,312,191,372,177,404,157,409,127,407,104,435,86,481,85,520,75,549,58,576,36,603,9,600],0,[],0],
		["wing_r",[298,258,344,260,446,271,503,317,555,442,557,535,527,540,516,492,490,470,453,401,439,380,418,388,385,390,345,365,310,320,300,319],0,[],0]
	]],
	4: [133., Vector2(339,391), [
		["chest","body",405,450,304,310,148],
		["neck","chest",218,289,137,362,112],
		["jaw","neck",165,346,138,420,59],
		["crown","chest",403,226,458,102,161],
		["bough_l","crown",338,159,189,151,90],
		["fruit_l","bough_l",166,153,111,235,45],
		["bough_r","crown",494,209,629,190,98],
		["fruit_r","bough_r",583,210,626,281,88],
		["arm","chest",369,355,356,475,105],
		["paw","arm",351,455,275,642,143],
		["far","chest",149,421,92,527,110],
		["paw_far","far",92,503,82,641,104],
		["rear","body",433,551,423,656,68],
		["foot","body",569,441,606,632,121]
	], [
		["paw_far",[0,462,140,427,180,506,199,566,182,725,0,725],0]
	]],
	5: [172., Vector2(301,322), [
		["neck","body",192,392,108,322,95],
		["throat","neck",116,340,182,225,83],
		["face","throat",182,226,40,220,94],
		["jaw","face",86,229,35,267,36],
		["antler","face",99,164,256,47,94],
		["horn","antler",232,61,364,39,88],
		["tine","face",195,161,380,73,80],
		["drop","tine",360,83,469,132,104],
		["foot","neck",165,362,135,462,74],
		["spine","body",207,366,303,324,76],
		["coil","spine",290,326,409,399,83],
		["leg","coil",416,374,491,424,63],
		["tail","coil",423,373,423,251,59],
		["loop","tail",426,258,557,279,96],
		["crest","loop",546,273,545,441,91],
		["plume","crest",532,440,284,483,87]
	], [
		["tail",[404,228,444,184,616,180,616,528,237,528,261,455,366,429,454,436,509,448,531,408,543,338,497,302,451,304,443,350,429,362,392,354,375,278],0]
	]],
	6: [144., Vector2(309,325), [
		["neck","body",214,401,69,404,99],
		["jaw","neck",104,448,48,482,40],
		["eye_near","neck",80,365,97,276,37],
		["eye_far","neck",58,370,13,292,37],
		["shell","body",376,396,412,285,152],
		["mast","shell",332,234,384,37,88],
		["sail","mast",378,139,517,92,96],
		["pennant","sail",433,34,548,72,52],
		["bow","shell",257,272,268,114,91],
		["jib","bow",260,170,170,213,85],
		["stern","shell",464,268,519,172,86],
		["flag","stern",501,164,599,134,64],
		["wake","body",239,436,403,486,76],
		["tail","wake",415,467,583,473,67]
	], [
		["mast",[117,0,636,0,636,332,551,360,493,360,463,328,461,290,438,250,401,232,361,232,317,248,260,288,213,312,182,327,150,297,117,280],0,[],69],
		["eye_near",[57,264,121,242,126,328,95,360,97,379,73,378,67,327],1]
	]],
	7: [95., Vector2(303,266), [
		["canopy","body",309,224,312,62,173],
		["rim_l","canopy",250,94,106,172,97],
		["rim_r","canopy",384,96,509,166,97],
		["tail_l","body",202,179,116,293,73],
		["whip_l","tail_l",127,290,77,472,89],
		["curl_l","whip_l",74,478,122,673,102],
		["tail_r","body",407,184,501,268,81],
		["whip_r","tail_r",496,275,540,474,97],
		["curl_r","whip_r",521,445,466,672,100],
		["skirt","body",305,211,282,372,145],
		["train","skirt",303,370,311,518,128],
		["ruffle","train",292,519,305,687,115]
	], [
		["canopy",[0,0,584,0,584,168,516,216,473,230,437,204,415,165,376,186,312,226,245,188,202,169,171,221,95,204,0,163],1,[],98]
	]],
	8: [125., Vector2(284,398), [
		["neck","body",211,397,169,279,90],
		["face","neck",172,248,91,263,59],
		["ear","neck",158,246,239,211,42],
		["antler","neck",153,219,281,138,159],
		["horn","antler",264,130,455,101,127],
		["mane","neck",191,297,369,333,94],
		["tail","body",401,397,532,381,103],
		["tassel","tail",519,381,635,505,105],
		["tip","tassel",631,486,607,568,55],
		["foot_far","body",144,461,43,440,61],
		["knee_far","foot_far",48,455,109,563,44],
		["foot_near","body",188,448,68,495,64],
		["knee_near","foot_near",68,496,14,608,57],
		["haunch","body",363,456,465,528,74],
		["shin","haunch",458,527,594,659,58],
		["haunch_far","body",355,462,427,554,66],
		["shin_far","haunch_far",425,556,509,664,67]
	], [
		["shin",[407,472,460,463,501,472,588,569,667,710,569,731,461,547,451,520,414,506],1],
		["tail",[391,390,456,319,526,288,668,287,668,588,560,585,516,492,436,460,414,417],0],
		["antler",[64,0,535,0,535,275,322,289,299,299,270,278,254,228,224,204,184,227,144,239,105,216,76,199],1,[],29]
	]]
}


static func layout(no: int) -> Array:
	return SHALLOWS[no]


static func pose(no: int, t: float, q: float, hit: float, open: float, walk: float) -> Dictionary:
	match no:
		1: return _angler(t,q,hit,open)
		2: return _tortoise(t,q,hit,open,walk)
		3: return _mantis(t,q,hit,open)
		4: return _orchard(t,q,hit,open,walk)
		5: return _dragon(t,q,hit,open)
		6: return _argosy(t,q,hit,open)
		7: return _jelly(t,q,hit,open)
		8: return _hart(t,q,hit,open,walk)
	return {}


static func _angler(t:float,q:float,h:float,o:float)->Dictionary:
	var breath:=sin(3.8*t)
	var call:=pow(maxf(0.,sin(2.*t)),5.)
	var swing:=sin(3.05*t+.32*sin(1.1*t))
	# The hook hangs under gravity. Its lantern counter-rotates as the
	# stem bows, while the tongue darts ahead of the throat's expansion.
	return {
		"body":[0.,2.1*q-3.*h,1.5*q],
		"spine":[.049*breath-.067*q+.094*h,0.,-1.2*breath,1.,1.+.043*breath],
		"jaw":[-.09*call-.13*q-.17*h,0.,.85*call+1.5*q,1.,1.+.12*call+.12*q],
		"tongue":[.075*sin(5.32*t)+.2*q-.18*h,-1.85*h,0.,1.+.59*h-.16*q],
		"tip":.17*sin(5.32*t-1.)+.16*o+.36*h,
		"crown":(.067+.037*o)*swing-.125*q+.06*h,
		"stem":.079*sin(t*3.-1.2)+.09*q,
		"bulb":-.22*sin(t*3.05-1.6)+.085*q,
		"bud_far":.105*sin(t*4.1)-.14*o,
		"bud_near":.13*sin(t*4.1-.78)+.17*o,
		"leaf":.06*sin(4.*t-.4)-.15*q-.12*o,
		"arm":.046*breath+.12*q-.2*h,
		"foot":-.064*breath-.12*q+.24*h,
		"paw":-.057*breath-.19*q+.12*h
	}


static func _tortoise(t:float,q:float,h:float,o:float,w:float)->Dictionary:
	var beat:=t*7.6
	var stride:=w*(1.-q)
	var sway:=sin(beat)*stride
	var lift:=cos(beat)*stride
	var breath:=sin(t*2.5)
	return {
		"body":[.017*sway,-.7*sway,-1.46*absf(lift)],
		"shell":[-.024*breath+.03*sway-.08*q,0.,-1.1*breath-2.*o,1.,1.+.05*o+.027*breath],
		"neck":[.053*breath+.13*o+.19*q,6.2*q,1.9*q,.98-.11*q],
		"jaw":-.1*sin(t*3.+1.4)-.095*o+.19*q,
		"shoulder":[.19*sway-.13*q,0.,-maxf(0.,lift)*3.-2.*q],
		"foot":[-.07*sway-.08*q,0.,-5.*q,1.,1.-.18*q],
		"foot_far":[-.21*sway+.32*q,3.*q,minf(0.,lift)*3.1-4.*q],
		"foot_back":.15*sway+.12*q,
		"haunch":-.16*sway+.12*q,
		"heel":[.055*sway+.17*q,0.,minf(0.,lift)*3.-4.2*q,1.,1.-.22*q]
	}


static func _mantis(t:float,q:float,h:float,o:float)->Dictionary:
	var beat:=t*12.5
	var hunt:=sin(t*3.5)
	var spread:=.17*q+.10*o-.33*h
	return {
		"body":[.026*hunt,1.5*q-2.*h,-1.3*sin(beat)-3.5*q+4.*h],
		"thorax":-.051*hunt+.096*q-.14*h,
		"neck":.091*sin(t*2.1+sin(t*2.9))-.066*q,
		"crown":.07*sin(t*6.2+.7),
		"sickle_l":.11*sin(t*3.2)-spread,
		"sickle_r":.13*cos(t*3.2)+spread,
		"hook_l":.12*cos(t*4.2)-.22*q+.34*h,
		"hook_r":.095*sin(t*4.2)+.24*q-.32*h,
		"blade_l":.11*sin(t*3.2-1.)+.08*q-.19*h,
		"blade_r":.115*cos(t*3.2-1.)-.105*q+.21*h,
		"wing_l":[.122*sin(beat)+.1*o+.16*q,4.5,0.],
		"wing_r":-.14*sin(beat-.28)-.11*o-.12*q,
		"hem_l":.083*sin(beat-1.3),
		"hem_r":-.092*sin(beat-1.63),
		"tail":.076*sin(t*3.5-.85)+.12*q-.23*h,
		"foot_l":.07*hunt+.18*q,
		"foot_r":-.07*hunt-.12*q,
		"spur_l":.085*cos(t*3.5)-.16*h,
		"spur_r":-.08*cos(t*3.5)+.18*h,
		"heel_l":-.085*cos(t*3.5-.8)+.04*q,
		"heel_r":.072*sin(t*3.5-.3)-.065*q+.12*h
	}


static func _orchard(t:float,q:float,h:float,o:float,w:float)->Dictionary:
	var beat:=t*5.4
	var step:=sin(beat)*(.11+.89*w)
	var lift:=cos(beat)*w
	var swing:=sin(2.9*t)
	# Hands arrive one after the other. Fruit on the loaded branch
	# catches up after the shoulders have already stopped.
	return {
		"body":[.023*step,1.92*q-2.*h,-1.8*absf(lift)+2.4*h],
		"chest":[.058*swing+.083*q-.08*h,0.,-1.1*swing-2.4*q],
		"neck":.041*cos(beat)+.13*q-.14*h,
		"jaw":-.07*sin(t*4.)-.17*q-.22*h,
		"crown":-.067*cos(t*2.9)-.073*o-.092*q+.12*h,
		"bough_l":.098*sin(t*3.-.9)+.11*o,
		"bough_r":-.086*sin(t*3.-1.22)-.108*o,
		"fruit_l":.21*sin(t*3.-1.86)-.18*h,
		"fruit_r":-.186*sin(t*3.-2.91)+.27*h,
		"arm":[.119*step+.13*q-.11*h,0.,-1.81*maxf(0.,lift)-2.88*q],
		"paw":[-.043*step+.04*q-.046*h,0.,-1.*q],
		"far":-.13*step-.16*q,
		"paw_far":[-.116*step-.28*q+.3*h,0.,3.*minf(0.,lift)-2.*q],
		"foot":[-.083*step,0.,2.*minf(0.,lift)]
	}


static func _dragon(t:float,q:float,h:float,o:float)->Dictionary:
	var wave:=t*3.67+.34*sin(t*1.23)
	var amp:=1.+.22*o
	return {
		"body":[.024*sin(wave),0.,-1.7*cos(wave)],
		"neck":.073*sin(wave)+.13*q-.096*h,
		"throat":.068*sin(wave-.7)-.085*h,
		"face":.064*cos(wave)+.083*q-.116*h,
		"jaw":-.054*sin(t*5.)-.22*q-.13*h,
		"antler":.034*sin(wave-.17)-.054*o,
		"horn":.046*sin(wave-1.37)+.07*q,
		"tine":.035*sin(wave-.88)+.051*o,
		"drop":.04*sin(wave-1.88)-.05*q,
		"foot":.14*sin(wave-1.4)-.18*q,
		"spine":-.081*sin(wave-.6),
		"coil":.093*sin(wave-1.9),
		"leg":.11*sin(wave-2.3)+.18*q,
		"tail":amp*.088*sin(wave-2.8)-.105*q,
		"loop":amp*.13*sin(wave-3.85)+.139*h,
		"crest":amp*.144*sin(wave-4.83)-.128*h,
		"plume":amp*.19*sin(wave-5.72)-.167*q
	}


static func _argosy(t:float,q:float,h:float,o:float)->Dictionary:
	var sea:=t*2.38
	var pulse:=sin(sea)
	var wind:=t*6.6+.33*sin(t)
	var gust:=.09*q-.16*h
	return {
		"body":[.035*pulse,0.,1.37*sin(sea-.6)],
		"neck":.058*sin(sea+.64)-.14*q+.156*h,
		"jaw":-.073*sin(sea*1.98)-.14*h,
		"eye_near":.16*sin(t*3.14)+.3*q,
		"eye_far":-.19*cos(t*3.35)-.15*q,
		"shell":[.047*sin(sea-.86)+.059*q-.11*h,0.,-1.1*sin(sea-.67)],
		"mast":.083*sin(sea-1.64)+gust,
		"sail":[.034*sin(wind)+.04*sin(wind-.4)+.042*o,0.,0.],
		"pennant":.091*sin(wind-1.2)-.13*h,
		"bow":.07*sin(sea-1.36)+gust-.047*o,
		"jib":.055*cos(wind-.5),
		"stern":.063*sin(sea-2.1)+gust+.058*o,
		"flag":.088*sin(wind-1.98),
		"wake":[.028*cos(wind),0.,1.64*sin(wind-.6)],
		"tail":.086*sin(wind-1.69)-.108*h
	}


static func _jelly(t:float,q:float,h:float,o:float)->Dictionary:
	var beat:=t*4.13
	var jet:=pow(.5+.5*cos(beat+.39*sin(beat)),2.)
	var release:=.23*jet+.1*q-.16*h
	var sway:=t*2.9
	return {
		"body":[.024*sin(sway),0.,3.6*sin(beat-.62)],
		"canopy":[0.,0.,-1.2*jet+2.6*release],
		"rim_l":.07-.217*jet+.13*o,
		"rim_r":-.07+.217*jet-.13*o,
		"tail_l":.092*sin(sway)+release*.4+.109*o,
		"tail_r":.097*sin(sway+.64)-release*.4-.11*o,
		"whip_l":.17*sin(sway-1.4),
		"whip_r":.144*sin(sway-.78),
		"curl_l":.183*sin(sway-2.41)+.09*h,
		"curl_r":.203*sin(sway-1.84)-.11*h,
		"skirt":.071*sin(sway-.8),
		"train":.119*sin(sway-1.8),
		"ruffle":.18*sin(sway-2.82)
	}


static func _hart(t:float,q:float,h:float,o:float,w:float)->Dictionary:
	var beat:=t*8.31
	var stride:=.35+.65*w
	var lead:=sin(beat)*stride
	var chase:=sin(beat-1.06)*stride
	var leap:=maxf(0.,cos(beat-.2))*stride
	return {
		"body":[.023*lead+.049*q-.093*h,1.8*q-2.2*h,-3.18*leap+1.35*q-2.1*h],
		"neck":.047*sin(t*3.5)-.089*q+.102*h,
		"face":.025*lead-.13*q+.085*h,
		"ear":.18*pow(maxf(0.,cos(t*5.1)),8.)-.08*q,
		"antler":.028*chase-.055*q+.072*h,
		"horn":.04*lead-.072*o,
		"mane":.077*sin(t*5.8-.25)-.06*q,
		"tail":.094*sin(t*5.8-.85)-.17*o-.126*q,
		"tassel":.175*sin(t*5.8-1.87)-.14*h,
		"tip":.23*sin(t*5.8-2.89),
		"foot_far":-.14*lead+.18*q-.12*h,
		"knee_far":.16*chase+.23*q,
		"foot_near":.16*lead+.09*q-.116*h,
		"knee_near":-.13*chase-.15*q+.24*h,
		"haunch":-.092*chase-.062*q+.071*h,
		"shin":.206*lead+.12*q-.163*h,
		"haunch_far":.116*lead+.042*q-.115*h,
		"shin_far":-.153*chase+.119*h
	}
