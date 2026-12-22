extends RefCounted
## Auto-measured pixel coordinates & Live2D part bounds for the 6 alien visitor rigs.
const RIGS := {
	"caravan_trader": {
		"anchor_x": 152,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			154,
			142
		],
		"leg_y": 212,
		"back_piv": [
			108,
			168
		],
		"prop_piv": [
			62,
			92
		],
		"eyes": [
			[
				144,
				97,
				7
			],
			[
				188,
				95,
				6
			]
		],
		"lid": "#deb58f",
		"mouth": [
			172,
			118
		],
		"glow_eyes": false,
		"glow": {
			"part": "back",
			"pos": [
				62,
				92
			],
			"col": "#ffbe5c",
			"r": 26
		},
		"parts": {
			"back": [
				39,
				47,
				80,
				188
			],
			"leg_l": [
				112,
				202,
				42,
				48
			],
			"leg_r": [
				150,
				202,
				51,
				46
			],
			"head": [
				92,
				30,
				123,
				114
			],
			"body": [
				103,
				130,
				113,
				86
			]
		},
		"leg_l_piv": [
			128,
			212
		],
		"leg_r_piv": [
			174,
			212
		]
	},
	"caravan_mystic": {
		"anchor_x": 144,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			146,
			138
		],
		"leg_y": 216,
		"back_piv": [
			108,
			164
		],
		"prop_piv": [
			212,
			136
		],
		"eyes": [
			[
				144,
				100,
				8
			],
			[
				178,
				100,
				8
			]
		],
		"lid": "#141020",
		"mouth": [
			160,
			120
		],
		"glow_eyes": true,
		"glow": {
			"part": "prop",
			"pos": [
				212,
				136
			],
			"col": "#6eeeff",
			"r": 32
		},
		"parts": {
			"prop": [
				194,
				110,
				44,
				49
			],
			"back": [
				18,
				150,
				94,
				92
			],
			"leg_l": [
				100,
				206,
				48,
				44
			],
			"leg_r": [
				144,
				206,
				51,
				42
			],
			"head": [
				87,
				30,
				111,
				111
			],
			"body": [
				101,
				126,
				132,
				94
			]
		},
		"leg_l_piv": [
			122,
			216
		],
		"leg_r_piv": [
			168,
			216
		]
	},
	"caravan_jelly": {
		"anchor_x": 124,
		"foot_y": 244,
		"kind": "jelly",
		"neck": [
			124,
			118
		],
		"leg_y": 158,
		"back_piv": [
			124,
			118
		],
		"prop_piv": [
			96,
			62
		],
		"eyes": [
			[
				111,
				132,
				6
			],
			[
				154,
				132,
				6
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
				124,
				112
			],
			"col": "#b48aff",
			"r": 46
		},
		"parts": {
			"prop": [
				65,
				30,
				66,
				45
			],
			"tentacles": [
				49,
				153,
				157,
				97
			],
			"head": [
				56,
				48,
				145,
				116
			]
		},
		"tent_piv": [
			124,
			158
		]
	},
	"quest_courier": {
		"anchor_x": 132,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			132,
			132
		],
		"leg_y": 212,
		"back_piv": [
			96,
			148
		],
		"prop_piv": [
			172,
			174
		],
		"eyes": [
			[
				121,
				97,
				6
			],
			[
				168,
				95,
				5
			]
		],
		"lid": "#edf6ff",
		"mouth": [
			156,
			112
		],
		"glow_eyes": false,
		"glow": {
			"part": "prop",
			"pos": [
				190,
				166
			],
			"col": "#6eeeff",
			"r": 26
		},
		"parts": {
			"back": [
				26,
				90,
				78,
				136
			],
			"prop": [
				166,
				132,
				63,
				75
			],
			"leg_l": [
				92,
				202,
				46,
				48
			],
			"leg_r": [
				134,
				202,
				46,
				45
			],
			"head": [
				81,
				30,
				133,
				106
			],
			"body": [
				93,
				120,
				80,
				96
			]
		},
		"leg_l_piv": [
			116,
			212
		],
		"leg_r_piv": [
			154,
			212
		]
	},
	"quest_scholar": {
		"anchor_x": 130,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			132,
			156
		],
		"leg_y": 212,
		"back_piv": [
			130,
			174
		],
		"prop_piv": [
			190,
			184
		],
		"eyes": [
			[
				115,
				132,
				5
			],
			[
				156,
				132,
				5
			]
		],
		"lid": "#f4e5c8",
		"mouth": [
			136,
			144
		],
		"glow_eyes": false,
		"glow": {
			"part": "prop",
			"pos": [
				192,
				168
			],
			"col": "#d8ff72",
			"r": 24
		},
		"parts": {
			"prop": [
				173,
				126,
				38,
				69
			],
			"back": [
				64,
				170,
				132,
				69
			],
			"leg_l": [
				92,
				202,
				40,
				48
			],
			"leg_r": [
				128,
				202,
				43,
				46
			],
			"head": [
				45,
				30,
				165,
				129
			],
			"body": [
				91,
				144,
				86,
				72
			]
		},
		"leg_l_piv": [
			112,
			212
		],
		"leg_r_piv": [
			148,
			212
		]
	},
	"quest_critic": {
		"anchor_x": 138,
		"foot_y": 244,
		"kind": "biped",
		"neck": [
			138,
			148
		],
		"leg_y": 216,
		"back_piv": [
			88,
			200
		],
		"prop_piv": [
			196,
			168
		],
		"eyes": [
			[
				116,
				114,
				6
			],
			[
				163,
				114,
				6
			]
		],
		"lid": "#f5b878",
		"mouth": [
			141,
			127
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
		"parts": {
			"back": [
				28,
				146,
				70,
				75
			],
			"prop": [
				186,
				107,
				41,
				84
			],
			"leg_l": [
				98,
				206,
				43,
				44
			],
			"leg_r": [
				137,
				206,
				36,
				42
			],
			"head": [
				89,
				30,
				111,
				121
			],
			"body": [
				89,
				136,
				101,
				84
			]
		},
		"leg_l_piv": [
			122,
			216
		],
		"leg_r_piv": [
			156,
			216
		]
	}
}
