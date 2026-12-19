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
		"subtitle": "Ay doğdu. Yapraklar karanlıkta kan kırmızı. Tapınağın kılıç ustası bekliyor.",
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
	{
		"name": "KARLI ZİRVE MANASTIRI",
		"num": "III",
		"subtitle": "Kar sessizce yağıyor. Gölgeler karın üstünde iz bırakmıyor.",
		"spawn": [1.5, 0.0],
		"par": 250.0,
		"cam_min_x": -4.0,
		"cam_max_x": 228.0,
		"cam_min_y": -1.0,
		"music": "forest",
		"theme": {
			"sky_top": Color(0.05, 0.08, 0.14), "sky_mid": Color(0.32, 0.4, 0.52), "sky_low": Color(0.78, 0.84, 0.9),
			"moon": Color(0.95, 0.97, 1.0), "moon_pos": Vector2(0.3, 0.74), "moon_r": 1.2, "stars": 0.6,
			"fog": Color(0.48, 0.56, 0.67), "fog_density": 0.022,
			"ambient": Color(0.5, 0.57, 0.7), "ambient_energy": 0.45,
			"moon_light": Color(0.85, 0.92, 1.0), "moon_energy": 1.0, "rim": Color(0.7, 0.85, 1.0), "rim_energy": 1.0,
			"far": Color(0.48, 0.56, 0.66), "mid": Color(0.26, 0.31, 0.4), "near": Color(0.05, 0.06, 0.08),
			"rock": Color(0.2, 0.22, 0.26), "moss": Color(0.62, 0.68, 0.76), "grass": Color(0.82, 0.86, 0.92),
			"bamboo": Color(0.07, 0.13, 0.12), "bamboo_far": Color(0.45, 0.52, 0.6),
			"leaf": Color(0.9, 0.95, 1.0), "leaf2": Color(0.8, 0.88, 0.95), "leaf_far": Color(0.6, 0.68, 0.76),
			"mist": Color(0.85, 0.9, 0.96), "firefly": Color(0.8, 0.9, 1.0), "ray": Color(0.25, 0.3, 0.36),
			"deco": "snow", "grass_k": 0.45,
		},
		"solids": [
			[-16.0, -10.0, -6.0, 26.0],    # left cliff
			[-6.0, -10.0, 26.0, 0.0],      # the path up
			[26.0, -10.0, 32.0, 1.4],      # stone steps
			[32.0, -10.0, 38.0, 2.8],
			[38.0, -10.0, 70.0, 2.8],      # monastery gate yard (arena 1)
			[70.0, -10.0, 92.0, -3.0],     # frozen gorge under the stepping stones
			[92.0, -10.0, 120.0, 2.8],     # snowfield
			[120.0, -10.0, 150.0, 6.0],    # upper terrace (arena 2)
			[150.0, -10.0, 158.0, 4.0],    # steps down
			[158.0, -10.0, 228.0, 2.0],    # the bell court (boss)
			[228.0, -10.0, 238.0, 26.0],   # right cliff
		],
		"oneways": [
			[73.5, 76.0, 1.6], [78.5, 81.0, 2.6], [83.5, 86.0, 1.6], [88.0, 90.5, 2.4],  # stepping stones
			[113.8, 117.4, 4.6],                                                         # up to the terrace
			[134.0, 137.5, 9.2],                                                         # a beam over arena 2
		],
		"hazards": [
			[70.0, -3.0, 92.0, -2.3],
		],
		"saws": [
			[77.2, -1.6, 0.55, 0.0, 4.4, 2.2, 0.0],
			[87.0, -1.6, 0.55, 0.0, 4.4, 2.2, 0.5],
			[99.0, 3.35, 0.55, 9.0, 0.0, 3.4, 0.0],
		],
		"shrines": [[3.5, 0.0], [95.0, 2.8], [154.0, 4.0]],
		"enemies": [
			["bandit", 16.0, 0.0],
			["shade", 23.0, 0.0],
			["lantern", 82.0, 7.0],
			["shade", 104.0, 2.8],
			["spear", 110.0, 2.8],
			["shade", 172.0, 2.0],
		],
		"arenas": [
			{"at": 46.0, "x0": 40.0, "x1": 68.0, "y": 2.8,
				"waves": [["shade", "bandit"], ["guard", "shade", "spear"]]},
			{"at": 128.0, "x0": 123.0, "x1": 148.0, "y": 6.0,
				"waves": [["shade", "shade"], ["guard", "spear", "shade"], ["shade", "archer", "bandit"]]},
		],
		"boss": {"kind": "frost", "at": 184.0, "x0": 176.0, "x1": 222.0, "y": 2.0, "spawn_x": 216.0, "hp": 80,
			"title": "BUZ KEŞİŞİ", "subtitle": "Karlı Zirvenin Sessiz Ustası", "rage": "Buz Keşişi'nin nefesi her şeyi donduruyor!"},
		"exit": [225.0, 2.0],
	},
	{
		"name": "YAĞMURLU FENER LİMANI",
		"num": "IV",
		"subtitle": "Yağmur fenerleri söndürmeye çalışıyor. Limanda zincir sesleri.",
		"spawn": [1.5, 0.5],
		"par": 260.0,
		"cam_min_x": -4.0,
		"cam_max_x": 232.0,
		"cam_min_y": -1.0,
		"music": "forest",
		"theme": {
			"sky_top": Color(0.02, 0.04, 0.06), "sky_mid": Color(0.08, 0.14, 0.18), "sky_low": Color(0.26, 0.33, 0.35),
			"moon": Color(0.8, 0.9, 0.95), "moon_pos": Vector2(0.78, 0.8), "moon_r": 0.8, "stars": 0.0,
			"fog": Color(0.16, 0.24, 0.27), "fog_density": 0.034,
			"ambient": Color(0.25, 0.35, 0.4), "ambient_energy": 0.42,
			"moon_light": Color(0.6, 0.8, 0.9), "moon_energy": 0.8, "rim": Color(1.0, 0.62, 0.32), "rim_energy": 1.0,
			"far": Color(0.18, 0.26, 0.29), "mid": Color(0.09, 0.14, 0.16), "near": Color(0.02, 0.03, 0.04),
			"rock": Color(0.12, 0.11, 0.1), "moss": Color(0.1, 0.14, 0.12), "grass": Color(0.12, 0.16, 0.14),
			"bamboo": Color(0.1, 0.16, 0.14), "bamboo_far": Color(0.2, 0.28, 0.3),
			"mist": Color(0.4, 0.52, 0.56), "firefly": Color(1.0, 0.7, 0.35), "ray": Color(0.15, 0.18, 0.18),
			"deco": "harbor", "grass_k": 0.35,
		},
		"solids": [
			[-16.0, -10.0, -6.0, 26.0],    # sea wall
			[-6.0, -10.0, 30.0, 0.5],      # the quay
			[30.0, -10.0, 44.0, -3.0],     # open water
			[44.0, -10.0, 78.0, 0.5],      # fish market pier (arena 1)
			[78.0, -10.0, 84.0, 2.0],      # stacked crates
			[84.0, -10.0, 110.0, 0.5],
			[110.0, -10.0, 134.0, -3.0],   # the harbour mouth, boats to hop
			[134.0, -10.0, 170.0, 3.0],    # warehouse deck (arena 2)
			[170.0, -10.0, 176.0, 1.5],
			[176.0, -10.0, 232.0, 0.5],    # the lighthouse pier (boss)
			[232.0, -10.0, 242.0, 26.0],   # lighthouse rock
		],
		"oneways": [
			[33.0, 35.5, 1.4], [38.0, 40.5, 1.9],                                        # floating crates
			[113.0, 116.0, 1.0], [119.0, 122.0, 1.6], [125.0, 128.0, 1.0], [130.5, 133.2, 1.9],  # boats
			[156.0, 159.5, 6.0],                                                         # a hoist beam
		],
		"hazards": [
			[30.0, -3.0, 44.0, -2.3],
			[110.0, -3.0, 134.0, -2.3],
		],
		"saws": [
			[93.0, 1.05, 0.55, 8.0, 0.0, 3.4, 0.0],      # rolling along the pier
			[117.5, -1.6, 0.55, 0.0, 4.2, 2.2, 0.3],
			[129.0, -1.6, 0.55, 0.0, 4.2, 2.2, 0.8],
		],
		"shrines": [[3.5, 0.5], [86.0, 0.5], [172.5, 1.5]],
		"enemies": [
			["bandit", 15.0, 0.5],
			["monk", 24.0, 0.5],
			["archer", 81.0, 2.0],
			["monk", 96.0, 0.5],
			["shade", 103.0, 0.5],
			["lantern", 121.0, 6.0],
			["shade", 186.0, 0.5],
		],
		"arenas": [
			{"at": 52.0, "x0": 46.0, "x1": 76.0, "y": 0.5,
				"waves": [["monk", "bandit"], ["archer", "shade", "bandit"]]},
			{"at": 142.0, "x0": 137.0, "x1": 167.0, "y": 3.0,
				"waves": [["monk", "spear"], ["shade", "archer", "monk"], ["guard", "shade", "shade"]]},
		],
		"boss": {"kind": "storm", "at": 196.0, "x0": 188.0, "x1": 228.0, "y": 0.5, "spawn_x": 222.0, "hp": 90,
			"title": "FIRTINA EJDERİ", "subtitle": "Fener Limanının Mızrak Ustası", "rage": "Gök gürledi, Ejder öfkelendi!"},
		"exit": [229.5, 0.5],
	},
	{
		"name": "GÖLGE İMPARATORUN SARAYI",
		"num": "V",
		"subtitle": "Ay kararıyor. Sarayın kalbinde İmparator bekliyor.",
		"spawn": [1.5, 0.0],
		"par": 300.0,
		"cam_min_x": -4.0,
		"cam_max_x": 254.0,
		"cam_min_y": -1.0,
		"music": "forest",
		"theme": {
			"sky_top": Color(0.04, 0.01, 0.06), "sky_mid": Color(0.2, 0.05, 0.18), "sky_low": Color(0.55, 0.15, 0.2),
			"moon": Color(1.0, 0.5, 0.4), "moon_pos": Vector2(0.5, 0.68), "moon_r": 1.8, "stars": 0.5, "eclipse": 0.35,
			"fog": Color(0.15, 0.05, 0.12), "fog_density": 0.02,
			"ambient": Color(0.35, 0.2, 0.4), "ambient_energy": 0.42,
			"moon_light": Color(1.0, 0.55, 0.6), "moon_energy": 0.9, "rim": Color(0.8, 0.4, 1.0), "rim_energy": 1.1,
			"far": Color(0.26, 0.1, 0.2), "mid": Color(0.14, 0.04, 0.1), "near": Color(0.03, 0.01, 0.03),
			"rock": Color(0.09, 0.06, 0.08), "moss": Color(0.12, 0.05, 0.09), "grass": Color(0.14, 0.05, 0.09),
			"bamboo": Color(0.12, 0.04, 0.08), "bamboo_far": Color(0.3, 0.12, 0.22),
			"mist": Color(0.5, 0.25, 0.45), "firefly": Color(0.85, 0.45, 1.0), "ray": Color(0.25, 0.08, 0.2),
			"deco": "palace", "grass_k": 0.0,
		},
		"solids": [
			[-16.0, -10.0, -6.0, 26.0],    # outer wall
			[-6.0, -10.0, 28.0, 0.0],      # the outer court
			[28.0, -10.0, 34.0, 1.4],      # palace steps
			[34.0, -10.0, 40.0, 2.8],
			[40.0, -10.0, 72.0, 2.8],      # hall of guards (arena 1)
			[72.0, -10.0, 96.0, -3.0],     # the moat
			[96.0, -10.0, 124.0, 2.8],
			[124.0, -10.0, 152.0, 6.0],    # the high gallery (arena 2)
			[152.0, -10.0, 158.0, 4.0],
			[158.0, -10.0, 190.0, 2.0],    # corridor of blades
			[190.0, -10.0, 254.0, 1.0],    # the throne hall (boss)
			[254.0, -10.0, 264.0, 26.0],
		],
		"oneways": [
			[75.0, 77.5, 1.8], [80.0, 82.5, 3.0], [85.0, 87.5, 1.8], [90.0, 92.5, 2.8],  # moat lanterns
			[117.0, 120.4, 4.5],
			[136.0, 139.5, 9.2],
		],
		"hazards": [
			[72.0, -3.0, 96.0, -2.3],
		],
		"saws": [
			[78.8, -1.6, 0.55, 0.0, 4.6, 2.0, 0.0],
			[88.8, -1.6, 0.55, 0.0, 4.6, 2.0, 0.5],
			[104.0, 3.35, 0.55, 10.0, 0.0, 3.2, 0.0],
			[168.0, 2.55, 0.55, 0.0, 3.0, 1.8, 0.0],      # the corridor: time the gaps
			[176.0, 2.55, 0.55, 0.0, 3.0, 1.8, 0.5],
			[184.0, 2.55, 0.55, 0.0, 3.0, 1.8, 0.0],
		],
		"shrines": [[3.5, 0.0], [98.0, 2.8], [160.0, 2.0]],
		"enemies": [
			["shade", 17.0, 0.0],
			["monk", 24.0, 0.0],
			["lantern", 84.0, 7.0],
			["shade", 101.0, 2.8],
			["archer", 110.0, 2.8],
			["monk", 115.0, 2.8],
			["shade", 172.0, 2.0],
			["shade", 180.0, 2.0],
		],
		"arenas": [
			{"at": 48.0, "x0": 42.0, "x1": 70.0, "y": 2.8,
				"waves": [["shade", "shade", "monk"], ["guard", "spear", "archer"], ["shade", "monk", "shade"]]},
			{"at": 131.0, "x0": 126.0, "x1": 150.0, "y": 6.0,
				"waves": [["monk", "monk"], ["shade", "shade", "archer"], ["guard", "monk", "shade", "shade"]]},
		],
		"boss": {"kind": "emperor", "at": 204.0, "x0": 196.0, "x1": 248.0, "y": 1.0, "spawn_x": 242.0, "hp": 110,
			"title": "GÖLGE İMPARATOR", "subtitle": "Ayı Yutan Karanlığın Efendisi", "rage": "İmparator ayı karanlığa gömdü!"},
		"exit": [250.5, 1.0],
	},
]


## The journey on the map. "stage" is the index in STAGES, or -1 for a chapter still being made.
const CHAPTERS := [
	{"num": "I", "name": "Gece Bambu Ormanı", "stage": 0, "col": Color(0.45, 0.7, 0.8), "boss": "Demir Yumruk Tao"},
	{"num": "II", "name": "Kızıl Akçaağaç Tapınağı", "stage": 1, "col": Color(0.95, 0.45, 0.25), "boss": "Kızıl Lotus"},
	{"num": "III", "name": "Karlı Zirve Manastırı", "stage": 2, "col": Color(0.8, 0.9, 1.0), "boss": "Buz Keşişi"},
	{"num": "IV", "name": "Yağmurlu Fener Limanı", "stage": 3, "col": Color(0.5, 0.8, 0.75), "boss": "Fırtına Ejderi"},
	{"num": "V", "name": "Gölge İmparatorun Sarayı", "stage": 4, "col": Color(0.75, 0.35, 0.9), "boss": "Gölge İmparator"},
]


## Hayatta Kalma: a walled yard in the look of stage `theme_idx`, two low ledges and a high one.
## Waves come from both sides until the heroes fall.
static func survival_arena(theme_idx: int) -> Dictionary:
	var src: Dictionary = STAGES[clampi(theme_idx, 0, STAGES.size() - 1)]
	return {
		"name": "HAYATTA KALMA",
		"num": String(src["num"]) + " · " + String(src["name"]),
		"subtitle": "Dalgalar bitmez. Ne kadar dayanabilirsin?",
		"spawn": [13.5, 0.0],
		"par": 9999.0,
		"cam_min_x": -2.0,
		"cam_max_x": 32.0,
		"cam_min_y": -1.0,
		"music": String(src.get("music", "forest")),
		"theme": src["theme"],
		"solids": [
			[-14.0, -10.0, 0.0, 26.0],
			[0.0, -10.0, 30.0, 0.0],
			[30.0, -10.0, 44.0, 26.0],
		],
		"oneways": [[5.0, 8.5, 2.6], [21.5, 25.0, 2.6], [13.0, 17.0, 4.8]],
		"hazards": [],
		"saws": [],
		"shrines": [],
		"enemies": [],
		"arenas": [],
		"exit": [],
	}
