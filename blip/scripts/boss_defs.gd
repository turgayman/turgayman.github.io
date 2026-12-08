extends RefCounted
## The 32 bosses: looks (Monster Builder parts), how they move, their attacks and where they
## fight. Every world has four: after levels 3, 6 and 9, and its old guardian at the end (one of
## the four hand-made bosses in bosses.gd). The Boss Tower has all 32, one per floor.
##
## move: walk, hop, fly, tele (vanishes and comes back somewhere else)
## atk:  stomp, orb, spread, ring, homing, rain, bounce, spikes, beam, imps, roll
## rage: extra attacks from half health on
## fx:   colour of its shots

const DEFS := {
	# ---------------------------------------------------------------- Yeşil Vadi
	"gormak": {"name": "GORMAK", "sub": "Vadi Ezicisi", "world": 0, "hp": 3, "combo": 2, "spd": 0.85,
		"move": "walk", "atk": ["stomp", "stomp"], "rage": ["rain"], "fx": Color(0.55, 0.85, 0.3),
		"look": {"body": "D", "arm": "C", "leg": "E", "col": Color(0.42, 0.62, 0.3), "eye": "eye_angry_green", "eyes": 2,
			"mouth": "mouthF", "roar": "mouthJ", "brow": "B", "horn": "horn_small", "size": 0.35}},
	"vexra": {"name": "VEXRA", "sub": "Zehirli Pençe", "world": 0, "hp": 3, "combo": 2, "spd": 0.9,
		"move": "hop", "atk": ["orb", "stomp"], "rage": ["spread"], "fx": Color(0.6, 0.95, 0.25),
		"look": {"body": "C", "arm": "B", "leg": "B", "col": Color(0.55, 0.3, 0.62), "eye": "eye_yellow", "eyes": 1,
			"mouth": "mouth_closed_fangs", "roar": "mouthC", "brow": "C", "antenna": "antenna_large", "det": Color(0.6, 0.95, 0.3), "size": 0.3}},
	"trogan": {"name": "TROGAN", "sub": "Taş Yumruk", "world": 0, "hp": 4, "combo": 2, "spd": 0.9,
		"move": "walk", "atk": ["roll", "rain"], "rage": ["stomp"], "fx": Color(0.75, 0.7, 0.62),
		"look": {"body": "A", "arm": "D", "leg": "D", "col": Color(0.55, 0.55, 0.6), "eye": "eye_angry_red", "eyes": 2,
			"mouth": "mouth_closed_teeth", "roar": "mouthJ", "brow": "A", "spikes": true, "det": Color(0.85, 0.82, 0.75), "size": 0.5}},
	"slime": {"name": "ZEHİR KÜTLESİ", "sub": "Yeşil Vadi'nin çürük kalbi", "world": 0, "classic": "slime"},

	# ---------------------------------------------------------------- Altın Çöl
	"skarrah": {"name": "SKARRAH", "sub": "Kum Avcısı", "world": 1, "hp": 4, "combo": 2, "spd": 0.95,
		"move": "walk", "atk": ["spread", "stomp"], "rage": ["bounce"], "fx": Color(1.0, 0.62, 0.2),
		"look": {"body": "C", "arm": "A", "leg": "A", "col": Color(0.82, 0.58, 0.3), "eye": "eye_red", "eyes": 2,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "B", "horn": "dark_horn_large", "size": 0.45}},
	"azgar": {"name": "AZGAR", "sub": "Güneş Kavurucu", "world": 1, "hp": 4, "combo": 2, "spd": 0.95,
		"move": "fly", "atk": ["homing", "rain", "orb"], "rage": ["ring"], "fx": Color(1.0, 0.5, 0.15),
		"look": {"body": "B", "arm": "E", "leg": "", "col": Color(0.92, 0.42, 0.2), "eye": "eye_psycho_light", "eyes": 3,
			"mouth": "mouthF", "roar": "mouthC", "brow": "A", "wings": true, "horn": "horn_large", "det": Color(1.0, 0.85, 0.45), "size": 0.35}},
	"khazrak": {"name": "KHAZRAK", "sub": "Çöl Kasırgası", "world": 1, "hp": 4, "combo": 3, "spd": 1.0,
		"move": "tele", "atk": ["spikes", "spread"], "rage": ["homing"], "fx": Color(0.95, 0.75, 0.3),
		"look": {"body": "E", "arm": "B", "leg": "C", "col": Color(0.35, 0.3, 0.45), "eye": "eye_yellow", "eyes": 2,
			"mouth": "mouth_closed_fangs", "roar": "mouthG", "brow": "C", "ear": "ear", "limb": Color(0.28, 0.24, 0.38), "size": 0.6}},
	"worm": {"name": "KUM YUTAN", "sub": "Çölün derinliklerinden", "world": 1, "classic": "worm"},

	# ---------------------------------------------------------------- Buzul Tepeleri
	"buzdis": {"name": "BUZDİŞ", "sub": "Donmuş Çene", "world": 2, "hp": 4, "combo": 3, "spd": 1.0,
		"move": "hop", "atk": ["stomp", "bounce"], "rage": ["rain"], "fx": Color(0.55, 0.85, 1.0),
		"look": {"body": "F", "arm": "C", "leg": "E", "col": Color(0.88, 0.94, 1.0), "limb": Color(0.7, 0.8, 0.92), "eye": "eye_angry_blue", "eyes": 2,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "A", "horn": "horn_large", "det": Color(0.55, 0.8, 1.0), "size": 0.55}},
	"kryon": {"name": "KRYON", "sub": "Kar Fırtınası", "world": 2, "hp": 5, "combo": 3, "spd": 1.0,
		"move": "fly", "atk": ["rain", "spread", "orb"], "rage": ["homing"], "fx": Color(0.6, 0.9, 1.0),
		"look": {"body": "C", "arm": "", "leg": "", "col": Color(0.3, 0.55, 0.85), "eye": "eye_human_blue", "eyes": 1,
			"mouth": "mouth_closed_teeth", "roar": "mouthC", "brow": "B", "wings": true, "antenna": "antenna_small", "det": Color(0.7, 0.92, 1.0), "size": 0.4}},
	"valgrim": {"name": "VALGRIM", "sub": "Buz Devi", "world": 2, "hp": 5, "combo": 3, "spd": 0.95,
		"move": "walk", "atk": ["beam", "stomp", "roll"], "rage": ["rain"], "fx": Color(0.5, 0.85, 1.0),
		"look": {"body": "B", "arm": "D", "leg": "A", "col": Color(0.45, 0.7, 0.9), "eye": "eye_angry_blue", "eyes": 2,
			"mouth": "mouthF", "roar": "mouthJ", "brow": "A", "horn": "horn_large", "spikes": true, "det": Color(0.85, 0.95, 1.0), "size": 0.75}},
	"bee": {"name": "BUZ İĞNESİ", "sub": "Kanatlı dehşet", "world": 2, "classic": "bee"},

	# ---------------------------------------------------------------- Mantar Mağarası
	"groth": {"name": "GROTH", "sub": "Mağara Canavarı", "world": 3, "hp": 5, "combo": 3, "spd": 1.0,
		"move": "walk", "atk": ["roll", "imps", "rain"], "rage": ["stomp"], "fx": Color(0.75, 0.55, 0.95),
		"look": {"body": "D", "arm": "A", "leg": "C", "col": Color(0.42, 0.3, 0.25), "eye": "eye_angry_red", "eyes": 3,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "A", "ear": "ear_round", "nose": "nose_brown", "size": 0.6}},
	"skorn": {"name": "SKORN", "sub": "Kara Diken", "world": 3, "hp": 5, "combo": 3, "spd": 1.05,
		"move": "tele", "atk": ["spikes", "ring"], "rage": ["homing"], "fx": Color(0.8, 0.35, 0.95),
		"look": {"body": "F", "arm": "B", "leg": "B", "col": Color(0.2, 0.18, 0.24), "limb": Color(0.16, 0.14, 0.2), "eye": "eye_psycho_light", "eyes": 2,
			"mouth": "mouth_closed_fangs", "roar": "mouthC", "brow": "C", "horn": "horn_large", "spikes": true, "det": Color(0.85, 0.4, 0.95), "size": 0.6}},
	"vulkarr": {"name": "VULKARR", "sub": "Magma Yumruğu", "world": 3, "hp": 6, "combo": 3, "spd": 1.05,
		"move": "hop", "atk": ["stomp", "bounce", "beam"], "rage": ["rain"], "fx": Color(1.0, 0.45, 0.15),
		"look": {"body": "A", "arm": "C", "leg": "D", "col": Color(0.62, 0.18, 0.14), "eye": "eye_red", "eyes": 2,
			"mouth": "mouthF", "roar": "mouthJ", "brow": "A", "horn": "dark_horn_large", "spikes": true, "det": Color(1.0, 0.6, 0.2), "size": 0.65}},
	"lava": {"name": "MAGMA LORDU", "sub": "Mağaranın ateş kalbi", "world": 3, "classic": "lava"},

	# ---------------------------------------------------------------- Boss Kulesi
	"drakor": {"name": "DRAKOR", "sub": "Gök Gürültüsü", "world": 0, "hp": 5, "combo": 3, "spd": 1.05,
		"move": "fly", "atk": ["beam", "orb", "spread"], "rage": ["rain"], "fx": Color(0.95, 0.95, 0.4),
		"look": {"body": "B", "arm": "A", "leg": "", "col": Color(0.22, 0.4, 0.5), "eye": "eye_yellow", "eyes": 2,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "A", "wings": true, "horn": "horn_large", "det": Color(0.95, 0.9, 0.5), "size": 0.5}},
	"karakurt": {"name": "KARAKURT", "sub": "Gölge Örümceği", "world": 3, "hp": 5, "combo": 3, "spd": 1.1,
		"move": "walk", "atk": ["imps", "homing", "spikes"], "rage": ["ring"], "fx": Color(0.85, 0.2, 0.3),
		"look": {"body": "B", "arm": "B", "arms4": true, "leg": "B", "col": Color(0.14, 0.13, 0.17), "limb": Color(0.12, 0.11, 0.15), "eye": "eye_human_red", "eyes": 3,
			"mouth": "mouth_closed_fangs", "roar": "mouthC", "brow": "", "size": 0.45}},
	"malgoth": {"name": "MALGOTH", "sub": "Çürüme Lordu", "world": 0, "hp": 5, "combo": 3, "spd": 1.05,
		"move": "walk", "atk": ["bounce", "imps", "stomp"], "rage": ["spread"], "fx": Color(0.55, 0.9, 0.3),
		"look": {"body": "F", "arm": "E", "leg": "A", "col": Color(0.4, 0.48, 0.28), "eye": "eye_angry_green", "eyes": 1,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "B", "antenna": "antenna_large", "nose": "nose_green", "det": Color(0.6, 0.9, 0.3), "size": 0.7}},
	"zyrax": {"name": "ZYRAX", "sub": "Kristal Kâhin", "world": 2, "hp": 5, "combo": 3, "spd": 1.1,
		"move": "tele", "atk": ["ring", "homing", "beam"], "rage": ["spread"], "fx": Color(0.5, 0.95, 0.95),
		"look": {"body": "E", "arm": "E", "leg": "B", "col": Color(0.3, 0.75, 0.78), "eye": "eye_psycho_dark", "eyes": 3,
			"mouth": "mouth_closed_teeth", "roar": "mouthG", "brow": "C", "stalk": "eye", "det": Color(0.6, 1.0, 1.0), "size": 0.6}},
	"thalor": {"name": "THALOR", "sub": "Fırtına Savaşçısı", "world": 1, "hp": 6, "combo": 3, "spd": 1.1,
		"move": "hop", "atk": ["roll", "stomp", "spread"], "rage": ["beam"], "fx": Color(0.5, 0.7, 1.0),
		"look": {"body": "C", "arm": "D", "leg": "A", "col": Color(0.3, 0.38, 0.7), "eye": "eye_angry_blue", "eyes": 2,
			"mouth": "mouthF", "roar": "mouthJ", "brow": "A", "horn": "horn_small", "spikes": true, "det": Color(0.95, 0.9, 0.6), "size": 0.65}},
	"nekrax": {"name": "NEKRAX", "sub": "Kemik Kral", "world": 3, "hp": 6, "combo": 3, "spd": 1.1,
		"move": "hop", "atk": ["spikes", "spread", "imps"], "rage": ["homing"], "fx": Color(0.85, 0.85, 0.75),
		"look": {"body": "A", "arm": "B", "leg": "B", "col": Color(0.9, 0.88, 0.8), "limb": Color(0.8, 0.78, 0.7), "eye": "eye_psycho_dark", "eyes": 2,
			"mouth": "mouth_closed_teeth", "roar": "mouthC", "brow": "C", "horn": "dark_horn_large", "size": 0.55}},
	"ulgran": {"name": "ULGRAN", "sub": "Dağ Yürüyen", "world": 1, "hp": 6, "combo": 3, "spd": 1.0,
		"move": "walk", "atk": ["stomp", "rain", "beam"], "rage": ["roll"], "fx": Color(0.85, 0.65, 0.4),
		"look": {"body": "D", "arm": "C", "leg": "E", "col": Color(0.5, 0.36, 0.26), "eye": "eye_red", "eyes": 2,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "A", "horn": "horn_large", "spikes": true, "det": Color(0.92, 0.85, 0.7), "size": 0.95}},
	"serpa": {"name": "SERPA", "sub": "Zehir Kanat", "world": 0, "hp": 6, "combo": 3, "spd": 1.15,
		"move": "fly", "atk": ["spread", "homing", "rain"], "rage": ["ring"], "fx": Color(0.55, 1.0, 0.4),
		"look": {"body": "C", "arm": "B", "leg": "", "col": Color(0.25, 0.55, 0.35), "eye": "eye_yellow", "eyes": 2,
			"mouth": "mouth_closed_fangs", "roar": "mouthC", "brow": "C", "wings": true, "antenna": "antenna_large", "det": Color(0.7, 1.0, 0.45), "size": 0.45}},
	"hexon": {"name": "HEXON", "sub": "Lanetli Göz", "world": 3, "hp": 6, "combo": 3, "spd": 1.15,
		"move": "tele", "atk": ["beam", "ring", "spikes"], "rage": ["homing"], "fx": Color(0.95, 0.3, 0.5),
		"look": {"body": "B", "arm": "", "leg": "C", "col": Color(0.45, 0.15, 0.3), "limb": Color(0.35, 0.12, 0.24), "eye": "eye_human_red", "eyes": 1, "eye_s": 1.35,
			"mouth": "mouth_closed_teeth", "roar": "mouthG", "brow": "A", "horn": "horn_small", "spikes": true, "det": Color(0.95, 0.5, 0.6), "size": 0.6}},
	"baltazor": {"name": "BALTAZOR", "sub": "Demir Çene", "world": 1, "hp": 6, "combo": 3, "spd": 1.15,
		"move": "walk", "atk": ["roll", "bounce", "spikes"], "rage": ["stomp"], "fx": Color(0.8, 0.82, 0.9),
		"look": {"body": "A", "arm": "D", "leg": "D", "col": Color(0.42, 0.45, 0.52), "eye": "eye_angry_red", "eyes": 2,
			"mouth": "mouthF", "roar": "mouthJ", "brow": "B", "horn": "dark_horn_small", "ear": "ear", "size": 0.75}},
	"grimhold": {"name": "GRIMHOLD", "sub": "Kale Bekçisi", "world": 2, "hp": 7, "combo": 3, "spd": 1.1,
		"move": "walk", "atk": ["stomp", "imps", "beam"], "rage": ["rain"], "fx": Color(0.65, 0.8, 1.0),
		"look": {"body": "E", "arm": "C", "leg": "A", "col": Color(0.36, 0.42, 0.55), "eye": "eye_angry_blue", "eyes": 2,
			"mouth": "mouth_closed_teeth", "roar": "mouthJ", "brow": "A", "horn": "horn_large", "spikes": true, "det": Color(0.85, 0.9, 1.0), "size": 0.9}},
	"vorthak": {"name": "VORTHAK", "sub": "Kan Ayısı", "world": 0, "hp": 7, "combo": 3, "spd": 1.15,
		"move": "hop", "atk": ["stomp", "spread", "rain"], "rage": ["roll"], "fx": Color(0.95, 0.3, 0.25),
		"look": {"body": "B", "arm": "A", "leg": "E", "col": Color(0.5, 0.2, 0.18), "eye": "eye_red", "eyes": 2,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "A", "ear": "ear_round", "nose": "nose_brown", "size": 0.85}},
	"obsidya": {"name": "OBSİDYA", "sub": "Kara Cam", "world": 3, "hp": 7, "combo": 3, "spd": 1.2,
		"move": "tele", "atk": ["spikes", "ring", "homing"], "rage": ["beam"], "fx": Color(0.7, 0.4, 1.0),
		"look": {"body": "C", "arm": "E", "leg": "C", "col": Color(0.18, 0.16, 0.26), "limb": Color(0.14, 0.12, 0.2), "eye": "eye_psycho_light", "eyes": 3,
			"mouth": "mouthF", "roar": "mouthC", "brow": "C", "horn": "horn_large", "spikes": true, "det": Color(0.7, 0.45, 1.0), "size": 0.7}},
	"morvox": {"name": "MORVOX", "sub": "Gece Avcısı", "world": 2, "hp": 7, "combo": 3, "spd": 1.2,
		"move": "fly", "atk": ["homing", "beam", "spread"], "rage": ["rain"], "fx": Color(0.75, 0.5, 1.0),
		"look": {"body": "D", "arm": "B", "leg": "", "col": Color(0.25, 0.2, 0.4), "eye": "eye_yellow", "eyes": 2,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "A", "wings": true, "ear": "ear", "det": Color(0.8, 0.7, 1.0), "size": 0.55}},
	"dregoth": {"name": "DREGOTH", "sub": "Uçurum Ejderi", "world": 1, "hp": 7, "combo": 3, "spd": 1.2,
		"move": "fly", "atk": ["rain", "ring", "beam"], "rage": ["homing", "spread"], "fx": Color(1.0, 0.55, 0.2),
		"look": {"body": "E", "arm": "A", "leg": "", "col": Color(0.55, 0.15, 0.12), "eye": "eye_red", "eyes": 2,
			"mouth": "mouthF", "roar": "mouthJ", "brow": "A", "wings": true, "horn": "dark_horn_large", "spikes": true, "det": Color(1.0, 0.7, 0.3), "size": 0.75}},
	"kaos": {"name": "KAOS", "sub": "Son Kristalin Bekçisi", "world": 3, "hp": 8, "combo": 4, "spd": 1.2,
		"move": "tele", "atk": ["beam", "spikes", "ring", "homing", "stomp"], "rage": ["rain", "spread", "imps"], "fx": Color(1.0, 0.3, 0.6),
		"look": {"body": "F", "arm": "D", "arms4": true, "leg": "A", "col": Color(0.12, 0.1, 0.14), "limb": Color(0.1, 0.08, 0.12), "eye": "eye_human_red", "eyes": 3,
			"mouth": "mouthI", "roar": "mouthJ", "brow": "A", "horn": "dark_horn_large", "spikes": true, "det": Color(1.0, 0.35, 0.6), "size": 1.0}},
}

## Where they fight in the story: after levels 3, 6 and 9 of a world, then its guardian.
const CAMPAIGN := [["gormak", "vexra", "trogan", "slime"], ["skarrah", "azgar", "khazrak", "worm"],
	["buzdis", "kryon", "valgrim", "bee"], ["groth", "skorn", "vulkarr", "lava"]]

## The Boss Tower: every boss once, easiest first.
const TOWER := ["gormak", "vexra", "trogan", "slime", "skarrah", "azgar", "khazrak", "worm",
	"buzdis", "kryon", "valgrim", "bee", "groth", "skorn", "vulkarr", "lava",
	"drakor", "malgoth", "karakurt", "zyrax", "thalor", "nekrax", "ulgran", "serpa",
	"hexon", "baltazor", "grimhold", "vorthak", "obsidya", "morvox", "dregoth", "kaos"]

## Arena layout per boss (see level arenas in tools/lvl.py and arena() below).
static func arena_kind(id: String) -> String:
	var d: Dictionary = DEFS.get(id, {})
	if d.has("classic"):
		return "classic"
	match String(d.get("move", "walk")):
		"fly":
			return "sky"
		"tele":
			return "trio"
	return "duo"


static func get_def(id: String) -> Dictionary:
	return DEFS.get(id, {})


## The arena map: a walled room 22x14, floor at row 10 (feet at y = 640).
static func arena(kind: String) -> Array:
	var rows: Array = []
	for y in 14:
		var r := ""
		for x in 22:
			var ch := "."
			if y == 0 or y >= 10 or x == 0 or x == 21:
				ch = "#"
			r += ch
		rows.append(r)
	match kind:
		"classic":
			_put(rows, 3, 6, "---")
			_put(rows, 16, 6, "---")
		"sky":
			_put(rows, 2, 8, "---")
			_put(rows, 17, 8, "---")
			_put(rows, 8, 6, "------")
		"trio":
			_put(rows, 2, 8, "---")
			_put(rows, 17, 8, "---")
			_put(rows, 9, 7, "----")
		_:
			_put(rows, 2, 8, "--")
			_put(rows, 18, 8, "--")
	_put(rows, 3, 9, "P")
	_put(rows, 16, 9, "B")
	return rows


static func _put(rows: Array, x: int, y: int, s: String) -> void:
	var r: String = rows[y]
	rows[y] = r.substr(0, x) + s + r.substr(x + s.length())
