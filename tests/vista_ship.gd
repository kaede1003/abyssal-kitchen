## Common 2× art for the folded starship and its surface restaurant.
## Every moving assembly occupies its own island in the atlas.
extends "res://tests/vista_paint.gd"

const INK = 0x0a142b
const LINE = 0x172440
const BLUE = 0x254267
const METAL = 0x425878
const STEEL = 0x66829c
const EDGE = 0x99b0c1
const BONE = 0xc7c9c3
const IVORY = 0xfff2d1
const PEARL = 0xfffcdf
const CREAM = 0xf2d8ad
const SAND = 0xc2957e
const SHELL = 0xff7050
const VERMILION = 0xe6433b
const RUBY = 0xb12f3d
const WINE = 0x692341
const SHADOW = 0x43213a
const FIRE = 0xff8735
const FLARE = 0xffbd4e
const GOLD = 0xffe894
const CYAN = 0x68f5ef
const GLASS = 0x218fb5
const ICE = 0xe3fff7

func bake() -> Image:
	blank(768, 352)
	randomize_from(55783)
	_outline()
	_tail()
	_drive()
	_canopy()
	_prow()
	_keel()
	_bay()
	origin = Vector2i(384, 80)
	_shutters()
	origin = Vector2i(616, 0)
	_sign()
	origin = Vector2i(384, 160)
	_ramp()
	origin = Vector2i(0, 192)
	_pad()
	for i in range(2):
		origin = Vector2i(192 + 68 * i, 192)
		_tender(i)
	for i in range(4):
		origin = Vector2i(64 * i, 240)
		_jet(i)
		origin = Vector2i(256 + 32 * i, 240)
		_lift(i)
	origin = Vector2i(0, 304)
	_effects()
	for j in range(4):
		origin = Vector2i(392 + j * 28,0)
		_pilot(j)
	return image

func _outline() -> void:
	# The flanks carry the bright armour in a single uninterrupted sweep. The
	# nacelle intake and both landing sockets are integrated into its lower edge.
	var silhouette := [13,57,44,37,96,33,121,28,159,28,179,20,239,20,276,31,330,63,344,77,368,90,382,102,382,108,365,118,338,123,317,134,275,138,254,149,115,149,84,143,54,143,25,128,32,117,16,90]
	poly(silhouette, INK)
	poly([19,58,47,40,110,35,198,29,275,36,327,66,343,81,369,94,380,102,380,106,364,115,336,120,314,131,272,136,252,146,117,146,79,140,54,140,29,127,35,117,18,86], METAL)
	poly([22,59,46,40,108,34,202,31,274,38,332,72,351,88,378,102,313,120,266,134,48,135,34,119], BONE)
	poly([41,48,102,39,267,39,331,74,326,94,211,114,45,77], IVORY)
	poly([150,39,174,30,207,28,253,42,71,54,61,46], PEARL)
	poly([32,91,325,91,312,131,258,143,108,143,46,130], VERMILION)
	poly([31,106,308,108,305,130,269,137,72,139,38,124], RUBY)
	poly([30,120,266,124,265,133,241,139,80,140,52,134], WINE)

func _tail() -> void:
	# Swept double tail. Side rudder is crimson, trailing edge is cream.
	poly([77,43,60,6,72,6,117,37], INK)
	poly([79,37,63,8,72,8,111,35], STEEL)
	poly([64,9,73,9,84,17,69,17], BONE)
	line(68, 14, 80, 14, RUBY)
	poly([34,51,9,11,11,8,31,8,85,33,116,38,92,48,47,53], INK)
	poly([36,50,12,11,31,11,83,35,108,39,89,45,47,50], RUBY)
	poly([35,42,13,11,29,11,81,36,54,39], VERMILION)
	poly([20,13,31,13,70,32,50,30], SHELL)
	path([13,11,31,11,81,35], IVORY)
	poly([17,16,41,16,48,20,20,20], IVORY)
	poly([21,21,46,21,49,22,22,22], SAND)
	poly([28,29,41,29,46,33,32,33], WINE)
	for i in range(3):
		line(30 + i * 4, 29, 32 + i * 4, 31, INK)
	rect(12, 8, 8, 1, FIRE)
	rect(12, 8, 4, 1, GOLD)
	# Folding communications spine and layered armoured collar.
	poly([76,41,88,30,140,24,163,24,188,37,202,43,90,47], LINE)
	poly([81,41,88,32,140,26,162,26,185,37,190,40], STEEL)
	poly([88,39,91,33,140,27,161,27,172,34], BONE)
	path([88,33,140,26,161,26,174,34], PEARL)
	poly([96,36,101,33,127,30,124,34], LINE)
	for x in range(102,126,5):
		line(x, 33, x - 2, 36, METAL)
	for i in range(2):
		rect(163 + 7 * i, 16 + 4 * i, 2, 14, INK)
		rect(164 + 7 * i, 17 + 4 * i, 1, 11, EDGE)
		rect(162 + 7 * i, 15 + 4 * i, 3, 2, SHELL)
	glow(163, 16, 6, 5, FIRE, .46)

func _drive() -> void:
	# Recessed ion motor, heavy clamps, heat baffles.
	poly([3,41,17,41,22,47,43,48,58,60,58,102,40,105,10,92,3,89], INK)
	for i in range(2):
		var y := 44 + i * 23
		bevel(3, y, 17, 21, METAL, STEEL, INK)
		bevel(6, y + 2, 27, 17, BLUE, EDGE, LINE)
		bevel(1, y + 1, 9, 19, LINE, METAL, INK)
		rect(1, y + 4, 5, 12, GLASS)
		rect(1, y + 5, 3, 10, CYAN)
		rect(1, y + 6, 1, 8, ICE)
		for x in [10,14,18]:
			bevel(x, y + 3, 3, 14, METAL, EDGE, LINE)
		rect(8, y + 4, 1, 12, CYAN)
		rect(13, y + 5, 1, 10, GLASS)
		pixel(2, y + 1, ICE)
		glow(4, y + 10, 9, 15, CYAN, .47)
	poly([16,44,30,35,66,35,81,45,59,62,54,89,28,92,22,83], INK)
	poly([19,44,31,37,65,37,78,45,55,61,50,82,29,87,24,81], STEEL)
	poly([20,44,31,37,63,37,75,44,42,45,30,52,24,51], IVORY)
	path([19,44,31,37,61,37], PEARL)
	poly([25,49,39,41,64,41,51,55,47,71,27,73], VERMILION)
	poly([26,52,38,45,46,45,37,56,37,64,27,67], SHELL)
	poly([26,73,47,71,49,76,34,84,28,83], RUBY)
	for x in [30,35,40]:
		line(x, 55, x - 3, 59, WINE)
		line(x + 1, 55, x - 2, 59, INK)
		line(x + 1, 60, x + 3, 57, SHELL)
	# Forward-facing service lock. Its sill lines up with the retracting pier.
	poly([28,96,35,84,51,84,54,91,54,132,29,132], INK)
	poly([31,96,36,87,50,87,52,93,52,131,31,131], STEEL)
	poly([34,99,38,90,47,90,50,98,50,131,34,131], LINE)
	rect(35, 101, 14, 29, SHADOW)
	rect(36, 97, 11, 3, FIRE)
	rect(38, 97, 8, 2, GOLD)
	rect(35, 104, 1, 21, FIRE)
	rect(48, 104, 1, 21, FIRE)
	for i in [0,1,2]:
		rect(37, 129 - i * 3, 11, 1, RUBY)

func _canopy() -> void:
	# The bridge is swept back, its continuous iridescent canopy running over
	# the forward third of the dorsal hull and down into the prow.
	poly([144,44,167,26,189,18,229,18,256,22,286,35,321,56,345,79,311,84,276,74,261,53,206,46], INK)
	poly([151,43,169,28,190,20,228,20,255,24,285,37,319,58,341,78,310,82,276,72,262,51,206,44], METAL)
	var glass := [162,41,171,30,190,22,227,22,254,26,282,38,317,59,333,75,307,78,275,66,263,49,209,42]
	poly(glass, BLUE)
	poly([165,40,173,31,191,23,227,23,254,27,282,39,313,58,325,69,295,66,269,54,260,45,211,41], GLASS)
	poly([170,38,176,31,192,24,226,24,253,28,282,40,311,58,282,48,253,37,207,33], 0x35bece)
	poly([179,30,191,23,226,23,254,27,282,39,294,47,273,39,247,32,212,29], CYAN)
	path([184,26,191,23,225,23,254,27,276,36], ICE)
	poly([177,37,202,25,215,25,193,37], 0x8cf5e4)
	line(193, 39, 218, 26, 0x77f3f4)
	poly([222,40,239,28,243,28,229,41], 0x63e0ee)
	poly([267,45,278,39,282,40,272,49], 0x8af7ef)
	poly([303,57,314,59,324,70,321,71], 0x48c3e2)
	# Bridge silhouettes below the glass, and structural ribs.
	path([168,40,211,41,235,43,261,47,269,58,290,69,310,75], LINE)
	for x in [201,216,235,246]:
		rect(x, 38 if x < 230 else 41, 7, 3, BLUE)
		rect(x + 1, 37 if x < 230 else 40, 4, 1, 0x70ece4)
	poly([216,22,221,22,212,43,207,43], INK)
	line(220, 24, 213, 41, STEEL)
	poly([255,26,260,28,249,46,244,45], LINE)
	line(260, 29, 250, 46, STEEL)
	poly([297,48,302,50,291,72,286,68], LINE)
	line(300, 50, 290, 68, STEEL)
	poly([153,40,186,39,253,45,276,53,309,75,333,74,340,79,310,86,268,70,242,53,153,50], INK)
	poly([156,42,185,41,252,47,276,55,310,77,332,76,334,78,310,83,270,68,242,51,157,48], BONE)
	path([157,42,185,41,252,47,275,55,310,77], PEARL)
	poly([270,56,310,80,324,79,319,82,309,85,280,73], SHELL)
	path([167,26,190,18,231,18,256,22,282,33], IVORY)
	line(189, 18, 227, 18, PEARL)

func _prow() -> void:
	poly([279,72,308,85,337,79,359,85,382,101,382,108,362,118,337,121,308,136,276,138], INK)
	poly([280,74,307,87,337,81,358,87,378,101,379,107,359,115,335,118,306,132,277,135], STEEL)
	poly([282,74,309,85,335,80,357,86,379,101,345,98,324,91,289,90], IVORY)
	poly([324,86,337,82,356,87,370,96,345,91], PEARL)
	poly([311,91,337,86,346,87,327,91], VERMILION)
	poly([286,92,326,91,347,98,378,102,378,106,347,107,320,103], RUBY)
	poly([290,91,325,91,343,97,365,100,381,102,380,104,348,104,321,99], SHELL)
	poly([312,101,348,109,374,108,359,114,334,117,309,128], LINE)
	poly([337,111,369,109,359,112,343,114], CYAN)
	rect(365, 105, 14, 2, GOLD)
	rect(372, 105, 8, 1, ICE)
	rect(376, 102, 5, 2, IVORY)
	poly([319,117,364,115,342,121,310,130,277,137,270,132], METAL)
	poly([326,117,363,115,321,125,300,128], SAND)
	line(328, 117, 358, 115, CREAM)
	# Circular lift turbine and three concentric segmented raceways.
	var cx := 299
	var cy := 108
	for q in [[26,INK],[24,STEEL],[23,EDGE],[22,METAL],[20,LINE],[18,INK],[16,GLASS],[15,CYAN],[13,BLUE],[11,LINE],[8,METAL],[6,INK],[4,CYAN],[2,ICE]]:
		disc(cx, cy, q[0], q[1])
	for i in range(12):
		var a := i * TAU / 12
		line(cx + roundi(cos(a)*12),cy + roundi(sin(a)*12),cx + roundi(cos(a + .10)*17),cy + roundi(sin(a + .10)*17), INK)
		pixel(cx + roundi(cos(a)*21),cy + roundi(sin(a)*21), PEARL)
	glow(cx, cy, 23, 23, CYAN, .21)
	poly([271,70,294,80,278,96,276,122,290,131,269,130], VERMILION)
	path([276,75,290,81,276,94], SHELL)
	path([277,95,277,122,290,130], WINE)
	poly([309,127,343,114,334,122,299,136,285,137], IVORY)
	poly([304,133,335,120,321,129,302,136], SAND)
	line(300, 135, 319, 128, PEARL)
	for i in range(3):
		line(331 + i * 4, 99, 333 + i * 4, 102, WINE)
	glow(374, 105, 9, 8, FLARE, .47)

func _keel() -> void:
	# Central keel plate, independent lift vents and a row of service lights.
	poly([30,128,61,130,119,132,258,130,299,130,307,135,278,143,243,152,119,152,65,145,42,141], INK)
	poly([40,132,102,134,273,132,300,133,275,140,241,148,121,148,70,143,47,139], STEEL)
	poly([43,132,124,133,266,132,280,134,243,144,120,144,53,138], BONE)
	poly([51,135,118,135,131,140,180,141,176,145,118,145,71,141], RUBY)
	poly([48,132,110,134,121,139,118,141,55,137], SHELL)
	poly([195,145,212,135,274,132,265,137,244,143], RUBY)
	poly([208,140,215,134,264,132,257,135,229,140], VERMILION)
	path([57,131,275,131,288,128], PEARL)
	for x in range(118,222,23):
		line(x, 136, x + 4, 142, SAND)
		rect(x + 8, 137, 8, 2, LINE)
		rect(x + 9, 137, 5, 1, FLARE)
	for x in [127, 190]:
		poly([x,137,x+37,137,x+30,153,x+6,153], INK)
		poly([x+2,139,x+34,139,x+28,150,x+8,150], METAL)
		poly([x+3,139,x+34,139,x+31,144,x+6,144], STEEL)
		for i in range(4):
			rect(x+8+i*6, 141, 4, 2, LINE)
		rect(x + 7, 146, 25, 4, INK)
		rect(x + 9, 149, 21, 2, GLASS)
		rect(x + 12, 150, 15, 1, CYAN)
		for i in range(4):
			rect(x + 8 + i * 6, 151, 4, 2, BLUE)

func _bay() -> void:
	# The chamfered broadside bay, spine and shoulders rise
	# directly into the bridge and the asymmetric wing root.
	poly([43,69,58,43,172,38,247,45,273,54,283,66,281,83,278,133,49,133,47,100], INK)
	poly([46,69,60,45,171,40,244,46,272,56,280,68,277,131,51,131,50,86], METAL)
	poly([47,66,60,45,172,40,246,46,273,56,275,63,61,63,49,82], IVORY)
	poly([48,61,58,47,156,42,208,45,260,52,270,57,69,56], VERMILION)
	poly([54,57,62,47,152,42,156,46,77,51,69,56], SHELL)
	poly([155,43,206,45,258,52,218,52,181,48], SHELL)
	poly([75,52,126,49,121,54,71,55], WINE)
	for x in range(80,121,7):
		line(x, 51, x - 2, 54, INK)
	for x in [175,187,199]:
		poly([x,49,x+5,49,x+10,54,x+5,54], CREAM)
	rect(54, 57, 224, 76, INK)
	rect(56, 58, 220, 73, SHADOW)
	rect(50, 77, 3, 52, STEEL)
	rect(51, 105, 1, 17, CYAN)
	rect(278, 92, 2, 30, INK)
	rect(279, 94, 1, 19, CYAN)
	rect(59, 56, 205, 1, CREAM)
	rect(55, 132, 220, 1, IVORY)

func _shutters() -> void:
	# The external shell has independent upper and lower pressure doors.
	rect(0, 0, 224, 74, INK)
	poly([1,2,219,2,222,8,222,36,81,36,48,33,1,37], STEEL)
	poly([2,1,215,1,221,8,221,28,139,28,115,33,25,33,2,31], IVORY)
	poly([0,2,189,2,151,12,123,17,21,17], VERMILION)
	poly([0,2,148,2,114,8,13,9], SHELL)
	poly([27,18,113,18,173,11,197,6,218,7,205,12,154,21,71,26,42,26], BONE)
	poly([88,33,131,25,199,18,222,12,222,31,211,36,92,36], LINE)
	poly([104,33,137,27,197,21,221,16,221,26,209,32], BLUE)
	for i in range(9):
		var x := 125 + i * 10
		var y := 29 - i
		poly([x,y,x + 8,y - 1,x + 6,31,x - 2,31], GLASS)
		rect(x, y, 6, 1, CYAN)
	for x in [42,54,66]:
		poly([x,5,x + 6,5,x + 11,12,x + 5,12], CREAM)
	for x in range(5,64,8):
		line(x, 24, x + 5, 30, LINE)
		line(x + 1, 24, x + 6, 30, LINE)
	poly([1,40,218,40,222,46,221,70,1,72], METAL)
	poly([1,40,216,40,220,46,207,57,161,59,103,67,21,69,1,62], BONE)
	poly([3,40,203,40,198,43,51,48,12,53,2,48], IVORY)
	poly([0,56,64,48,183,46,163,53,49,64,10,63], VERMILION)
	poly([19,61,40,54,132,49,79,55], SHELL)
	poly([88,70,162,59,208,59,219,50,219,68,185,70], LINE)
	for x in range(124,211,7):
		line(x, 68, x + 2, 65, GLASS)
		pixel(x + 1, 67, CYAN)
	for x in [6,72,101,151,202]:
		line(x, 0, x + 5, 6, SAND)
		line(x + 5, 6, x + 4, 11, SAND)
		rect(x + 3, 17, 3, 1, STEEL)
		line(x, 48, x + 8, 58, RUBY)
		rect(x + 8, 59, 1, 7, STEEL)
	for x in range(3,218,19):
		rect(x, 37, 9, 1, CYAN)
		pixel(x - 1, 38, GLASS)

func _sign() -> void:
	# Retractable orbital bowl sign. Top and inner rims are lit glass.
	for x in [31,57]:
		bevel(x, 39, 7, 16, METAL, STEEL, INK)
		rect(x + 2, 43, 2, 11, CYAN)
	bevel(19, 50, 59, 6, LINE, EDGE, INK)
	bevel(27, 50, 41, 4, METAL, STEEL, INK)
	poly([15,21,78,21,78,29,72,39,61,46,32,46,21,39,15,29], INK)
	poly([18,24,75,24,73,32,66,39,60,43,33,43,23,36], FLARE)
	poly([21,25,72,25,68,33,59,39,35,39,26,34], SHELL)
	poly([62,27,72,25,68,33,61,39,48,39], VERMILION)
	rect(36, 41, 22, 4, FLARE)
	rect(35, 42, 23, 2, GOLD)
	for x in [34,47,60]:
		var y := 2 if x == 47 else 5
		for dx in range(-2,5):
			path([x + dx,y,x + dx - 4,y + 5,x + dx,y + 10,x + dx - 2,20], INK)
		for dx in range(3):
			path([x + dx,y,x + dx - 4,y + 5,x + dx,y + 10,x + dx - 2,20], PEARL)
	oval(46, 22, 33, 6, INK)
	oval(46, 22, 30, 4, IVORY)
	oval(46, 22, 26, 2, RUBY)
	rect(24, 25, 44, 2, PEARL)
	rect(25, 28, 6, 1, PEARL)
	for i in range(-2,5):
		path([76,13 + i,87,12 + i,90,14 + i,90,17 + i,84,22 + i,69,29 + i,43,36 + i,22,39 + i,8,39 + i,4,37 + i,4,34 + i,13,28 + i], INK)
	for i in range(3):
		path([76,13 + i,87,12 + i,90,14 + i,90,17 + i,84,22 + i,69,29 + i,43,36 + i,22,39 + i,8,39 + i,4,37 + i,4,34 + i,13,28 + i], FLARE if i else GOLD)
	rect(10, 39, 14, 1, PEARL)
	rect(74, 27, 5, 1, PEARL)
	disc(13, 14, 4, INK)
	disc(13, 14, 2, FLARE)
	pixel(13, 13, PEARL)
	glow(45, 26, 42, 23, FIRE, .19)

func _ramp() -> void:
	# Begins 58 units above ground at the left edge of the dining room.
	for i in range(13):
		var x := 52 - 4 * i
		var y := 24 + roundi(i * 4.5)
		bevel(x, y, 11, 6, METAL, BONE, INK)
		rect(x + 2, y + 1, 6, 1, FLARE)
		if i % 3 == 0:
			rect(x + 2, y - 18, 2, 19, LINE)
			rect(x + 3, y - 17, 1, 16, EDGE)
	for i in range(3):
		line(6, 59 + i, 54, 5 + i, LINE if i > 0 else SHELL)
	rect(1, 80, 13, 3, INK)
	rect(2, 80, 10, 1, STEEL)

func _pad() -> void:
	# The telescoping pier sits above the arrival queue. Even its thickest
	# joint leaves forty-four native pixels of headroom for the ground crew.
	poly([0,4,165,4,165,16,145,16,89,14,65,16,16,15,3,11], INK)
	poly([2,5,162,5,162,11,141,13,28,13,8,11], METAL)
	rect(2, 4, 163, 2, IVORY)
	rect(3, 6, 161, 3, VERMILION)
	for i in range(6,157,9):
		rect(i,9,5,2,INK)
		rect(i,9,3,1,CYAN)
	for x in [5,19,32,46,60,75,92,106]:
		rect(x,3,6,2,CYAN)
	rect(24,5,52,2,GLASS)
	rect(43,5,16,2,ICE)
	for x in range(10,153,22):
		line(x,11,x+4,14,EDGE)
		line(x+4,14,x+11,11,STEEL)
func _tender(v: int) -> void:
	var bright := 0x65f6f0 if v == 0 else 0xffb6da
	var mid := 0x178998 if v == 0 else 0xbb568b
	var dark := 0x235572 if v == 0 else 0x563e84
	poly([2,15,9,13,21,5,30,3,43,5,54,13,62,18,59,23,42,28,16,27,5,22], INK)
	poly([7,15,18,10,27,5,40,5,52,13,60,18,55,23,22,26,7,21], dark)
	poly([11,15,22,7,31,5,40,6,51,14,45,17,16,17], mid)
	poly([16,13,25,7,36,6,44,9,48,13,22,14], bright)
	path([18,12,27,7,37,7,44,10], ICE)
	poly([18,12,32,10,42,12,48,14,46,16,16,16], BLUE)
	line(33, 6, 30, 15, LINE)
	poly([4,15,17,14,32,16,50,13,59,17,56,20,16,21,4,19], IVORY)
	poly([8,18,32,19,55,17,58,19,33,23,11,21], mid)
	poly([10,23,37,23,58,20,47,25,16,26], dark)
	for x in range(19,48,7):
		rect(x, 20, 3, 2, bright)
	rect(4, 15, 4, 8, LINE)
	rect(4, 16, 2, 6, CYAN)
	for x in [17, 43]:
		bevel(x, 26, 5, 5, METAL, EDGE, INK)
		rect(x - 1, 30, 8, 2, INK)
		rect(x, 30, 6, 1, bright)
	poly([7,15,4,5,7,5,17,14], INK)
	poly([8,14,6,7,15,14], mid)
	rect(5, 5, 3, 1, PEARL)
	rect(58, 18, 4, 2, GOLD)
	for x in [14, 43]:
		rect(x, 28, 8, 2, INK)
		rect(x + 1, 28, 5, 1, EDGE)
		rect(x - 1, 30, 10, 2, INK)
		rect(x, 30, 8, 1, bright)
		pixel(x + 1, 30, ICE)
		rect(x + 3, 26, 2, 2, FLARE)
	rect(7, 19, 3, 2, bright)
	rect(54, 19, 4, 2, FLARE)
	glow(56, 19, 5, 4, FIRE, .44)

func _jet(frame: int) -> void:
	randomize_from(992 + frame)
	glow(40, 16, 23, 15, 0x207fff, .45)
	for i in range(25):
		var radius := 12 - absi(i - 12)
		var length := maxi(1, radius * 4 + r(-7, 7))
		rect(64 - length, 4 + i, length, 1, rgb(0x486aff, .74))
		var inner := maxi(1, int(length * .77))
		rect(64 - inner, 4 + i, inner, 1, 0x20bfff)
		var core := maxi(1, int(inner * .73) - 1)
		rect(64 - core, 4 + i, core, 1, 0x69fff1)
		rect(64 - core / 2, 4 + i, core / 2, 1, 0xf3ffef)
	for i in range(11):
		rect(r(0, 37), r(8, 24), r(1, 6), 1, rgb(CYAN, .55))

func _lift(frame: int) -> void:
	randomize_from(182 + frame)
	for x in range(27):
		var k := 13 - absi(x - 13)
		var length := r(0, 8) + 3 * k
		rect(x, 0, 1, length, rgb(0x349aff, .64))
		rect(x, 0, 1, length * 2 / 3, CYAN)
		rect(x, 0, 1, k + 1, PEARL)
	glow(13, 12, 12, 11, 0x2bc2ff, .44)

func _effects() -> void:
	randomize_from(7182)
	for i in range(4):
		var x := i * 16 + 7
		for j in range(5):
			disc(x + r(-3, 3), r(5, 10), r(2, 4), choose([0x302339, 0x4d3542, 0x654743]))
		rect(x - 3, 6, 3, 2, RUBY)
		rect(x + 2, 9, 2, 2, SHELL)
		pixel(x - 2, 8, FLARE)
	bevel(68, 1, 32, 8, METAL, EDGE, INK)
	rect(70, 2, 14, 2, VERMILION)
	rect(84, 2, 13, 2, IVORY)
	rect(71, 6, 27, 1, LINE)
	for x in range(72,98,5):
		pixel(x, 6, CYAN)
	disc(113, 9, 9, INK)
	disc(113, 9, 7, STEEL)
	disc(113, 9, 5, LINE)
	disc(113, 9, 3, FLARE)
	disc(113, 9, 2, FIRE)
	pixel(112, 8, PEARL)
	glow(149, 16, 16, 16, FLARE, .71)
	glow(185, 16, 16, 16, CYAN, .68)

func _pilot(frame: int) -> void:
	# Four distinct contact and passing poses in the tiny walk cycle on the pier.
	var leg := roundi(sin(frame * PI * .5) * 3)
	var dy := frame % 2
	for s in [-1, 1]:
		var foot: int = 11 + s * leg
		var up := 1 if (s > 0 and frame == 1) or (s < 0 and frame == 3) else 0
		for i in range(-2, 3):
			line(12 + i, 25, foot + i, 29 - up, INK)
		line(12, 25, foot, 29 - up, STEEL)
		rect(foot - 2,29 - up, 6,3,INK)
		rect(foot - 1,29 - up,4,1,IVORY)
	bevel(4, 16 + dy, 6, 9, VERMILION, INK, INK)
	rect(5, 18 + dy, 2, 3, CYAN)
	bevel(7, 14 + dy, 12, 13, VERMILION, IVORY, WINE)
	rect(13, 18 + dy, 5, 4, SAND)
	rect(14, 18 + dy, 4, 2, GOLD)
	rect(11, 23 + dy, 7, 2, INK)
	rect(15, 23 + dy, 2, 2, EDGE)
	var palm := 9 - leg
	for i in range(-2, 3):
		line(9 + i, 18 + dy, palm + i, 22 + dy, WINE)
	line(9, 18 + dy, palm, 22 + dy, SHELL)
	bevel(palm - 2, 21 + dy, 5, 4, STEEL, EDGE, INK)
	oval(12, 10 + dy, 10, 9, INK)
	oval(12, 10 + dy, 9, 8, BONE)
	oval(12, 10 + dy, 8, 7, IVORY)
	oval(15, 10 + dy, 8, 6, INK)
	oval(15, 10 + dy, 7, 5, BLUE)
	rect(11, 6 + dy, 9, 2, GLASS)
	rect(12, 6 + dy, 6, 1, ICE)
	for x in [15,19]:
		rect(x, 10 + dy, 2, 3, CYAN)
		pixel(x, 10 + dy, ICE)
	bevel(3, 8 + dy, 5, 6, RUBY, SHELL, WINE)
	pixel(5, 10 + dy, CREAM)
