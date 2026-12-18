extends RefCounted
## Auto-packed 4x-density articulated sprite layout for Diners and Beasts.
## Each part entry is [atlas_x, atlas_y, w, h, offset_x, offset_y] where
## (offset_x, offset_y) is top-left relative to the actor's foot anchor (0, 0).

const DINERS_SIZE := Vector2i(511, 181)
const BEASTS_SIZE := Vector2i(453, 177)

const DINER_PARTS := {
	"cook_body": [425, 70, 40, 33, -18, -45],
	"cook_head": [3, 3, 52, 64, -25, -102],
	"cook_leg_l": [110, 160, 15, 16, -15, -16],
	"cook_leg_r": [151, 160, 17, 15, 0, -16],
	"cook_tail": [209, 125, 25, 30, -40, -43],
	"guard_body": [258, 70, 56, 34, -29, -50],
	"guard_head": [448, 3, 51, 53, -26, -96],
	"guard_leg_l": [351, 125, 16, 20, -16, -20],
	"guard_leg_r": [394, 125, 19, 19, 0, -20],
	"jelly_bell": [193, 3, 60, 55, -29, -88],
	"jelly_tent_l": [279, 125, 20, 23, -32, -38],
	"jelly_tent_m": [180, 70, 37, 38, -20, -38],
	"jelly_tent_r": [237, 125, 12, 26, 15, -38],
	"lamp_body": [112, 125, 45, 31, -24, -46],
	"lamp_head": [123, 3, 67, 57, -31, -96],
	"lamp_leg_l": [370, 125, 21, 19, -21, -19],
	"lamp_leg_r": [416, 125, 16, 19, 0, -19],
	"merchant_body": [118, 70, 59, 47, -33, -49],
	"merchant_head": [3, 70, 60, 52, -33, -94],
	"merchant_leg_l": [92, 160, 15, 16, -15, -16],
	"merchant_leg_r": [171, 160, 16, 15, 0, -16],
	"mole_body": [160, 125, 46, 30, -23, -44],
	"mole_head": [390, 3, 55, 53, -30, -90],
	"mole_leg_l": [487, 125, 21, 18, -21, -18],
	"mole_leg_r": [3, 160, 18, 18, 0, -18],
	"moss_body": [375, 70, 47, 33, -24, -45],
	"moss_head": [58, 3, 62, 58, -34, -96],
	"moss_leg_l": [74, 160, 15, 16, -15, -16],
	"moss_leg_r": [52, 160, 19, 16, 0, -16],
	"pilot_body": [317, 70, 55, 34, -30, -46],
	"pilot_head": [66, 70, 49, 51, -22, -90],
	"pilot_leg_l": [24, 160, 25, 16, -25, -16],
	"pilot_leg_r": [128, 160, 20, 15, 0, -16],
	"prop_anger": [252, 125, 24, 24, -12, -12],
	"prop_wok": [302, 125, 46, 22, -23, -11],
	"robot_body": [52, 125, 57, 31, -30, -46],
	"robot_head": [256, 3, 53, 54, -30, -94],
	"robot_tread": [435, 125, 49, 18, -29, -18],
	"slug_body": [312, 3, 75, 53, -40, -53],
	"slug_shell": [220, 70, 35, 37, -37, -53],
	"slug_stalks": [3, 125, 46, 32, -13, -80],
}

# Per-diner landmarks relative to foot anchor (0, 0) in 4x painted pixels:
# [width, height, neck_y, leg_y, eye_lx, eye_rx, eye_y, feat_x, feat_y]
const DINER_INFO := {
	"moss": [62, 96, -39, -12, -4, 10, -52, -10, -84],
	"mole": [55, 90, -38, -14, -6, 9, -56, 6, -73],
	"slug": [75, 80, -49, 0, -4, 20, -69, -20, -36],
	"lamp": [67, 96, -40, -15, 1, 1, -62, 26, -74],
	"jelly": [63, 88, -34, 0, -8, 8, -50, 0, -70],
	"merchant": [60, 94, -43, -12, -5, 11, -61, 4, -74],
	"pilot": [57, 90, -40, -12, 0, 12, -58, -4, -72],
	"guard": [56, 96, -44, -16, -1, 11, -62, 5, -62],
	"cook": [67, 102, -39, -12, -7, 11, -55, 0, -90],
	"robot": [57, 94, -41, -16, -5, 10, -58, -18, -88],
}

const BEAST_PARTS := {
	"bat_body": [344, 3, 42, 63, -21, -63],
	"bat_wing_l": [167, 119, 45, 52, -58, -71],
	"bat_wing_r": [78, 119, 46, 55, 12, -74],
	"boss_arm_l": [53, 3, 48, 106, -72, -125],
	"boss_arm_r": [3, 3, 47, 113, 26, -128],
	"boss_body": [104, 3, 87, 100, -47, -100],
	"boss_core_open": [359, 119, 30, 34, -15, -17],
	"boss_head": [194, 3, 67, 68, -35, -160],
	"crab_body": [264, 3, 77, 63, -37, -63],
	"crab_claw_l": [330, 119, 26, 41, -41, -71],
	"crab_claw_r": [301, 119, 26, 42, 15, -72],
	"golem_arm_l": [215, 119, 38, 50, -52, -74],
	"golem_arm_r": [127, 119, 37, 55, 16, -74],
	"golem_body": [389, 3, 61, 58, -28, -58],
	"golem_head": [256, 119, 42, 44, -19, -96],
	"slime_body": [3, 119, 72, 55, -36, -55],
	"slime_drop": [392, 119, 30, 25, -6, -72],
}

# Per-beast pivot points relative to foot anchor (0, 0) in 4x painted pixels.
const BEAST_PIVOTS := {
	"crab": {"claw_l": Vector2(-17, -33), "claw_r": Vector2(16, -33), "body": Vector2(0, -32)},
	"bat": {"wing_l": Vector2(-16, -34), "wing_r": Vector2(15, -34), "body": Vector2(0, -32)},
	"slime": {"drop": Vector2(4, -52), "body": Vector2(0, 0)},
	"golem": {"head": Vector2(0, -54), "arm_l": Vector2(-20, -54), "arm_r": Vector2(20, -54), "body": Vector2(0, -37)},
	"boss": {"head": Vector2(0, -94), "arm_l": Vector2(-29, -94), "arm_r": Vector2(30, -94), "body": Vector2(0, -74), "core": Vector2(-3, -74)},
}
