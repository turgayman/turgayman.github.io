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
		"cam_min_x": -4.0,
		"cam_max_x": 206.0,
		"cam_min_y": -1.0,
		"music": "forest",
		"theme": {
			"sky_top": Color(0.03, 0.05, 0.09), "sky_mid": Color(0.12, 0.2, 0.27), "sky_low": Color(0.42, 0.52, 0.56),
			"moon": Color(0.95, 0.97, 0.9), "moon_pos": Vector2(0.72, 0.72),
			"fog": Color(0.22, 0.31, 0.37), "fog_density": 0.02,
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
			"title": "DEMİR YUMRUK TAO", "subtitle": "Bambu Tapınağının Bekçisi"},
		"exit": [202.0, 1.0],
	},
]
