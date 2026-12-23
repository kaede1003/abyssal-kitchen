extends RefCounted
## Surgical zero-seam Live2D part bounds & pivots for the 6 alien visitor rigs.
const RIGS := {
	"caravan_trader": {
		"anchor_x": 146,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			148,
			138
		],
		"leg_y": 212,
		"back_piv": [
			104,
			166
		],
		"prop_piv": [
			60,
			92
		],
		"eyes": [
			[
				144,
				96,
				8,
				10
			],
			[
				187,
				95,
				7,
				10
			]
		],
		"lid": "#deb58f",
		"mouth": [
			164,
			115
		],
		"glow_eyes": false,
		"glow": {
			"part": "back",
			"pos": [
				60,
				92
			],
			"col": "#ffbe5c",
			"r": 26
		},
		"leg_l_piv": [
			122,
			212
		],
		"leg_r_piv": [
			166,
			212
		],
		"parts": {
			"back": [
				39,
				47,
				81,
				186
			],
			"leg_l": [
				92,
				200,
				56,
				46
			],
			"leg_r": [
				140,
				200,
				60,
				44
			],
			"body": [
				94,
				126,
				123,
				94
			],
			"head": [
				84,
				28,
				130,
				115
			]
		}
	},
	"caravan_mystic": {
		"anchor_x": 134,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			134,
			136
		],
		"leg_y": 216,
		"back_piv": [
			96,
			166
		],
		"prop_piv": [
			191,
			129
		],
		"eyes": [
			[
				118,
				98,
				8,
				11
			],
			[
				150,
				98,
				8,
				11
			]
		],
		"lid": "#141020",
		"mouth": [
			138,
			118
		],
		"glow_eyes": true,
		"glow": {
			"part": "prop",
			"pos": [
				191,
				128
			],
			"col": "#6eeeff",
			"r": 32
		},
		"leg_l_piv": [
			112,
			216
		],
		"leg_r_piv": [
			154,
			216
		],
		"parts": {
			"back": [
				47,
				150,
				61,
				86
			],
			"leg_l": [
				86,
				202,
				52,
				44
			],
			"leg_r": [
				132,
				202,
				51,
				41
			],
			"body": [
				47,
				126,
				157,
				110
			],
			"head": [
				60,
				28,
				120,
				115
			],
			"prop": [
				175,
				120,
				33,
				32
			]
		}
	},
	"caravan_jelly": {
		"anchor_x": 128,
		"foot_y": 244,
		"kind": "jelly",
		"neck": [
			128,
			118
		],
		"leg_y": 158,
		"back_piv": [
			128,
			118
		],
		"prop_piv": [
			98,
			60
		],
		"eyes": [
			[
				114,
				132,
				7,
				10
			],
			[
				154,
				132,
				7,
				10
			]
		],
		"lid": "#8bf5e8",
		"mouth": [
			133,
			146
		],
		"glow_eyes": false,
		"glow": {
			"part": "head",
			"pos": [
				128,
				112
			],
			"col": "#b48aff",
			"r": 46
		},
		"tent_piv": [
			128,
			158
		],
		"parts": {
			"tentacles": [
				50,
				152,
				155,
				94
			],
			"head": [
				58,
				48,
				146,
				119
			],
			"prop": [
				66,
				28,
				73,
				50
			]
		}
	},
	"quest_courier": {
		"anchor_x": 130,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			132,
			130
		],
		"leg_y": 212,
		"back_piv": [
			88,
			142
		],
		"prop_piv": [
			182,
			172
		],
		"eyes": [
			[
				124,
				98,
				7,
				11
			],
			[
				174,
				97,
				6,
				10
			]
		],
		"lid": "#edf6ff",
		"mouth": [
			152,
			112
		],
		"glow_eyes": false,
		"glow": {
			"part": "prop",
			"pos": [
				196,
				170
			],
			"col": "#6eeeff",
			"r": 26
		},
		"leg_l_piv": [
			112,
			212
		],
		"leg_r_piv": [
			152,
			212
		],
		"parts": {
			"back": [
				27,
				93,
				84,
				72
			],
			"leg_l": [
				86,
				200,
				48,
				46
			],
			"leg_r": [
				128,
				200,
				51,
				43
			],
			"body": [
				54,
				120,
				126,
				100
			],
			"head": [
				66,
				28,
				142,
				108
			],
			"prop": [
				163,
				131,
				64,
				79
			]
		}
	},
	"quest_scholar": {
		"anchor_x": 130,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			132,
			150
		],
		"leg_y": 212,
		"back_piv": [
			130,
			174
		],
		"prop_piv": [
			173,
			185
		],
		"eyes": [
			[
				123,
				125,
				8,
				10
			],
			[
				160,
				124,
				8,
				10
			]
		],
		"lid": "#f6ebc8",
		"mouth": [
			142,
			139
		],
		"glow_eyes": false,
		"glow": {
			"part": "prop",
			"pos": [
				190,
				166
			],
			"col": "#d8ff72",
			"r": 24
		},
		"leg_l_piv": [
			114,
			212
		],
		"leg_r_piv": [
			148,
			212
		],
		"parts": {
			"back": [
				66,
				163,
				105,
				76
			],
			"leg_l": [
				92,
				202,
				42,
				44
			],
			"leg_r": [
				128,
				202,
				46,
				42
			],
			"body": [
				76,
				140,
				110,
				80
			],
			"head": [
				46,
				28,
				163,
				127
			],
			"prop": [
				170,
				131,
				40,
				62
			]
		}
	},
	"quest_critic": {
		"anchor_x": 134,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			134,
			146
		],
		"leg_y": 216,
		"back_piv": [
			82,
			198
		],
		"prop_piv": [
			186,
			172
		],
		"eyes": [
			[
				113,
				106,
				8,
				10
			],
			[
				159,
				106,
				8,
				10
			]
		],
		"lid": "#f5b878",
		"mouth": [
			136,
			126
		],
		"glow_eyes": false,
		"glow": {
			"part": "prop",
			"pos": [
				210,
				128
			],
			"col": "#ffe078",
			"r": 22
		},
		"leg_l_piv": [
			116,
			216
		],
		"leg_r_piv": [
			154,
			216
		],
		"parts": {
			"back": [
				30,
				147,
				73,
				72
			],
			"leg_l": [
				92,
				204,
				48,
				42
			],
			"leg_r": [
				134,
				204,
				41,
				39
			],
			"body": [
				76,
				138,
				122,
				84
			],
			"head": [
				63,
				28,
				134,
				125
			],
			"prop": [
				182,
				106,
				44,
				82
			]
		}
	}
}
