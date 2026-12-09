extends RefCounted
## Stage layouts. Units are metres, Y is up, the ground the player walks on starts at y = 0.
## solids: [x0, y0, x1, y1]   oneways: [x0, x1, y]   hazards: [x0, y0, x1, y1]
## shrines: [x, y] checkpoints   enemies: [kind, x, y] placed in the level
## arenas: gates close at x0 / x1 when the player passes "at"; waves spawn one after another.

const STAGES := [
	{
		"name": "GECE BAMBU ORMANI",
		"num": "I",
		"subtitle": "Ay ışığında sessiz bir orman. Haydutlar yolu tutmuş.",
		"spawn": [1.5, 0.0],
		"par": 210.0,
		"cam_min_x": -4.0,
		"cam_max_x": 206.0,
		"cam_min_y": -1.0,
		"music": "forest",
		"theme": {
			"sky_top": Color(0.03, 0.05, 0.09), "sky_mid": Color(0.12, 0.2, 0.27), "sky_low": Color(0.42, 0.52, 0.56),
			"moon": Color(0.95, 0.97, 0.9), "moon_pos": Vector2(0.72, 0.72),
			"fog": Color(0.27, 0.37, 0.43), "fog_density": 0.026,
			"ambient": Color(0.3, 0.38, 0.5), "ambient_energy": 0.36,
			"moon_light": Color(0.72, 0.85, 1.0), "moon_energy": 0.95, "rim": Color(0.5, 0.8, 0.9), "rim_energy": 0.9,
			"far": Color(0.28, 0.38, 0.43), "mid": Color(0.14, 0.2, 0.24), "near": Color(0.03, 0.05, 0.06),
			"rock": Color(0.09, 0.09, 0.11), "moss": Color(0.07, 0.12, 0.08), "grass": Color(0.08, 0.15, 0.09),
			"bamboo": Color(0.13, 0.22, 0.13), "bamboo_far": Color(0.25, 0.35, 0.38),
			"mist": Color(0.6, 0.72, 0.78), "firefly": Color(0.75, 1.0, 0.55), "ray": Color(0.17, 0.21, 0.22),
			"deco": "bamboo",
		},
		"solids": [
			[-16.0, -10.0, -6.0, 26.0],    # left cliff
			[-6.0, -10.0, 32.0, 0.0],      # start ground
			[13.0, 0.0, 17.0, 0.8],        # low rock to hop over
			[32.0, -10.0, 56.0, -3.4],     # ravine floor (thorns on it)
			[56.0, -10.0, 100.0, 0.0],     # arena 1 ground
			[100.0, -10.0, 152.0, 4.0],    # upper ground
			[118.0, 4.0, 119.4, 10.5],     # lone wall to climb (wall jump practice)
			[152.0, -10.0, 158.0, 2.0],    # step down
			[158.0, -10.0, 206.0, 1.0],    # boss arena floor
			[206.0, -10.0, 216.0, 26.0],   # right cliff
		],
		"oneways": [
			[35.0, 37.6, 0.5], [40.2, 42.8, 1.5], [45.6, 48.2, 0.7], [51.0, 53.6, 1.7],
			[96.4, 99.0, 2.1],
			[114.4, 117.2, 6.6], [120.2, 123.2, 9.2], [123.8, 126.6, 6.4],
		],
		"hazards": [
			[32.0, -3.4, 56.0, -2.7],
		],
		"saws": [
			[38.9, -1.6, 0.55, 0.0, 4.2, 2.4, 0.0],       # rising and falling between the first stones
			[49.6, -1.6, 0.55, 0.0, 4.4, 2.0, 0.5],
			[108.0, 4.55, 0.55, 7.0, 0.0, 3.6, 0.25],     # rolling along the upper ground
		],
		"shrines": [[3.5, 0.0], [106.0, 4.0]],
		"enemies": [
			["bandit", 24.0, 0.0],
			["lantern", 44.0, 4.2],
			["lantern", 128.0, 8.0],
			["bandit", 133.0, 4.0],
		],
		"arenas": [
			{"at": 66.0, "x0": 60.0, "x1": 93.0, "y": 0.0,
				"waves": [["bandit", "bandit"], ["bandit", "guard", "bandit"]]},
			{"at": 140.0, "x0": 136.0, "x1": 151.0, "y": 4.0,
				"waves": [["guard", "lantern"], ["bandit", "bandit", "lantern"]]},
		],
		"boss": {"kind": "tao", "at": 168.0, "x0": 160.0, "x1": 200.0, "y": 1.0, "spawn_x": 192.0, "hp": 60,
			"title": "DEMİR YUMRUK TAO", "subtitle": "Bambu Tapınağının Bekçisi", "rage": "Tao öfkelendi!"},
		"exit": [202.0, 1.0],
	},
	{
		"name": "KIZIL AKÇAAĞAÇ TAPINAĞI",
		"num": "II",
		"subtitle": "Gün batıyor. Yapraklar kan kırmızı. Tapınağın kılıç ustası bekliyor.",
		"spawn": [1.5, 0.0],
		"par": 240.0,
		"cam_min_x": -4.0,
		"cam_max_x": 234.0,
		"cam_min_y": -1.0,
		"music": "forest",
		"theme": {
			"sky_top": Color(0.13, 0.06, 0.16), "sky_mid": Color(0.6, 0.25, 0.22), "sky_low": Color(1.0, 0.6, 0.32),
			"moon": Color(1.0, 0.72, 0.42), "moon_pos": Vector2(0.26, 0.4), "moon_r": 2.2, "stars": 0.0,
			"fog": Color(0.55, 0.3, 0.24), "fog_density": 0.018,
			"ambient": Color(0.5, 0.32, 0.3), "ambient_energy": 0.42,
			"moon_light": Color(1.0, 0.66, 0.42), "moon_energy": 1.15, "rim": Color(1.0, 0.55, 0.3), "rim_energy": 1.2,
			"sun_rot": Vector3(-24.0, 42.0, 0.0),
			"far": Color(0.55, 0.3, 0.32), "mid": Color(0.3, 0.13, 0.14), "near": Color(0.06, 0.03, 0.03),
			"rock": Color(0.13, 0.09, 0.08), "moss": Color(0.3, 0.12, 0.05), "grass": Color(0.4, 0.16, 0.05),
			"bamboo": Color(0.16, 0.08, 0.06), "bamboo_far": Color(0.5, 0.26, 0.24),
			"leaf": Color(0.85, 0.18, 0.07), "leaf2": Color(0.98, 0.5, 0.1), "leaf_far": Color(0.72, 0.3, 0.22),
			"mist": Color(0.98, 0.62, 0.45), "firefly": Color(1.0, 0.72, 0.35), "ray": Color(0.42, 0.22, 0.12),
			"grade_lo": Color(0.1, 0.03, 0.03), "grade_mid": Color(0.7, 0.58, 0.5),
			"deco": "maple",
		},
		"solids": [
			[-16.0, -10.0, -6.0, 26.0],    # left cliff
			[-6.0, -10.0, 28.0, 0.0],      # start ground
			[28.0, -10.0, 34.0, 1.2],      # temple steps
			[34.0, -10.0, 40.0, 2.4],
			[40.0, -10.0, 74.0, 3.6],      # upper courtyard (arena 1)
			[74.0, -10.0, 96.0, -2.6],     # thorn pit under the leaf bridge
			[96.0, -10.0, 134.0, 3.6],     # second courtyard
			[134.0, -10.0, 141.0, 3.6],    # foot of the cliff
			[141.0, -10.0, 176.0, 9.0],    # cliff top (arena 2)
			[176.0, -10.0, 182.0, 6.0],    # steps down
			[182.0, -10.0, 188.0, 3.0],
			[188.0, -10.0, 232.0, 1.0],    # boss courtyard
			[232.0, -10.0, 242.0, 26.0],   # right cliff
		],
		"oneways": [
			[60.0, 63.5, 6.4],                                          # archer perch in arena 1
			[76.5, 79.0, 4.6], [81.5, 84.0, 5.6], [86.5, 89.0, 4.4], [91.5, 94.0, 5.2],  # leaf bridge
			[116.0, 120.0, 6.2],                                        # archer ledge
			[135.2, 138.4, 6.4],                                        # half way up the cliff
			[158.0, 161.5, 12.0],                                       # archer perch in arena 2
		],
		"hazards": [
			[74.0, -2.6, 96.0, -1.9],
		],
		"saws": [
			[80.2, -1.4, 0.55, 0.0, 4.6, 2.2, 0.0],       # between the leaves of the bridge
			[90.2, -1.4, 0.55, 0.0, 4.6, 2.2, 0.5],
			[101.5, 4.15, 0.55, 10.0, 0.0, 3.6, 0.0],     # across the second courtyard
		],
		"shrines": [[3.5, 0.0], [99.0, 3.6], [143.5, 9.0]],
		"enemies": [
			["bandit", 17.0, 0.0],
			["spear", 24.0, 0.0],
			["lantern", 85.0, 8.4],
			["spear", 108.0, 3.6],
			["archer", 118.0, 6.2],
			["bandit", 126.0, 3.6],
		],
		"arenas": [
			{"at": 48.0, "x0": 42.0, "x1": 72.0, "y": 3.6,
				"waves": [["spear", "bandit"], ["archer", "bandit", "guard"]]},
			{"at": 150.0, "x0": 145.0, "x1": 174.0, "y": 9.0,
				"waves": [["spear", "archer"], ["guard", "spear", "lantern"], ["archer", "bandit", "spear"]]},
		],
		"boss": {"kind": "lotus", "at": 198.0, "x0": 190.0, "x1": 226.0, "y": 1.0, "spawn_x": 220.0, "hp": 70,
			"title": "KIZIL LOTUS", "subtitle": "Akçaağaç Tapınağının Kılıç Ustası", "rage": "Kızıl Lotus kılıcını alevlendirdi!"},
		"exit": [229.5, 1.0],
	},
]


## The journey on the map. "stage" is the index in STAGES, or -1 for a chapter still being made.
const CHAPTERS := [
	{"num": "I", "name": "Gece Bambu Ormanı", "stage": 0, "col": Color(0.45, 0.7, 0.8), "boss": "Demir Yumruk Tao"},
	{"num": "II", "name": "Kızıl Akçaağaç Tapınağı", "stage": 1, "col": Color(0.95, 0.45, 0.25), "boss": "Kızıl Lotus"},
	{"num": "III", "name": "Karlı Zirve Manastırı", "stage": -1, "col": Color(0.8, 0.9, 1.0), "boss": "Buz Keşişi"},
	{"num": "IV", "name": "Yağmurlu Fener Limanı", "stage": -1, "col": Color(0.5, 0.8, 0.75), "boss": "Fırtına Ejderi"},
	{"num": "V", "name": "Gölge İmparatorun Sarayı", "stage": -1, "col": Color(0.75, 0.35, 0.9), "boss": "Gölge İmparator"},
]
