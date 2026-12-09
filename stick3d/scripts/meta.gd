extends Node
## Autoload "Meta": everything the player keeps between stages: gold, stars, Dojo upgrades,
## costumes and the daily reward streak. Saved to its own file so settings stay separate.

signal changed

const PATH := "user://stick3d_meta.cfg"

## Dojo upgrades: level costs (gold) and what each level gives.
const UPGRADES := [
	{"id": "hp", "name": "DEMİR BEDEN", "desc": "+1 can maskesi", "max": 3, "cost": [150, 350, 700]},
	{"id": "chi", "name": "İÇ ATEŞ", "desc": "Her canda +3 chi ile başla", "max": 3, "cost": [120, 300, 600]},
	{"id": "power", "name": "KAPLAN PENÇESİ", "desc": "Vuruşlar %20 daha güçlü", "max": 3, "cost": [200, 450, 900]},
	{"id": "magnet", "name": "ALTIN NEFES", "desc": "Altınlar uzaktan çekilir", "max": 2, "cost": [100, 250]},
]

## Scarf and mask colours. "stars" is the number of stars needed before it can be bought.
const SCARVES := [
	{"id": "red", "name": "Kan Kırmızısı", "col": Color(0.8, 0.06, 0.09), "price": 0, "stars": 0},
	{"id": "white", "name": "Kar Beyazı", "col": Color(0.92, 0.92, 0.95), "price": 200, "stars": 0},
	{"id": "gold", "name": "İmparator Altını", "col": Color(1.0, 0.72, 0.15), "price": 400, "stars": 3},
	{"id": "jade", "name": "Yeşim", "col": Color(0.15, 0.75, 0.5), "price": 400, "stars": 3},
	{"id": "violet", "name": "Gece Moru", "col": Color(0.55, 0.2, 0.9), "price": 600, "stars": 5},
	{"id": "sky", "name": "Gök Mavisi", "col": Color(0.25, 0.6, 1.0), "price": 600, "stars": 5},
]
const MASKS := [
	{"id": "shadow", "name": "Gölge Başlık", "col": Color(0.03, 0.03, 0.038), "eye": Color(0.95, 0.97, 1.0), "price": 0, "stars": 0},
	{"id": "bone", "name": "Kemik Maske", "col": Color(0.93, 0.91, 0.86), "eye": Color(0.05, 0.05, 0.05), "price": 0, "stars": 0},
	{"id": "oni", "name": "Kızıl Oni", "col": Color(0.75, 0.1, 0.08), "eye": Color(1.0, 0.85, 0.3), "price": 350, "stars": 2},
	{"id": "ink", "name": "Mürekkep", "col": Color(0.06, 0.06, 0.07), "eye": Color(0.9, 0.15, 0.1), "price": 500, "stars": 4},
	{"id": "jade", "name": "Yeşim Ruhu", "col": Color(0.45, 0.85, 0.65), "eye": Color(0.02, 0.15, 0.1), "price": 700, "stars": 6},
]

const DAILY := [60, 90, 130, 170, 220, 280, 600]
const STAR_BONUS := 40  # gold for each star earned the first time

var _cfg := ConfigFile.new()
var _dirty := false


func _ready() -> void:
	_cfg.load(PATH)


func save() -> void:
	_cfg.save(PATH)
	_dirty = false


func _g(sec: String, key: String, def: Variant) -> Variant:
	return _cfg.get_value(sec, key, def)


func _s(sec: String, key: String, v: Variant) -> void:
	_cfg.set_value(sec, key, v)
	_dirty = true
	changed.emit()


# ---------------------------------------------------------------- gold

func gold() -> int:
	return int(_g("wallet", "gold", 0))


func add_gold(n: int) -> void:
	_s("wallet", "gold", gold() + n)
	_s("stats", "gold_total", int(_g("stats", "gold_total", 0)) + maxi(0, n))


func spend(n: int) -> bool:
	if gold() < n:
		return false
	_s("wallet", "gold", gold() - n)
	save()
	return true


# ---------------------------------------------------------------- stars

## Bits: 1 cleared, 2 no deaths, 4 under the target time.
func stars_mask(stage: int) -> int:
	return int(_g("stars", "s%d" % stage, 0))


func stars_of(stage: int) -> int:
	var m := stars_mask(stage)
	return (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1)


func total_stars() -> int:
	var t := 0
	for k in _cfg.get_section_keys("stars") if _cfg.has_section("stars") else []:
		t += stars_of(int(String(k).substr(1)))
	return t


## Records a clear; returns the stars that are new this time (as a mask).
func record_clear(stage: int, deaths: int, time: float, par: float) -> int:
	var got := 1
	if deaths == 0:
		got |= 2
	if time <= par:
		got |= 4
	var old := stars_mask(stage)
	var fresh := got & ~old
	_s("stars", "s%d" % stage, old | got)
	var n_new := (fresh & 1) + ((fresh >> 1) & 1) + ((fresh >> 2) & 1)
	if n_new > 0:
		add_gold(n_new * STAR_BONUS)
	save()
	return fresh


# ---------------------------------------------------------------- dojo

func level(id: String) -> int:
	return int(_g("dojo", id, 0))


func upgrade_def(id: String) -> Dictionary:
	for u in UPGRADES:
		if u["id"] == id:
			return u
	return {}


func buy_upgrade(id: String) -> bool:
	var u := upgrade_def(id)
	var l := level(id)
	if u.is_empty() or l >= int(u["max"]):
		return false
	if not spend(int(u["cost"][l])):
		return false
	_s("dojo", id, l + 1)
	save()
	return true


func max_hp() -> int:
	return 5 + level("hp")


func start_chi() -> int:
	return 3 * level("chi")


func power_mult() -> float:
	return 1.0 + 0.2 * level("power")


func magnet_range() -> float:
	return 2.2 + 2.0 * level("magnet")


# ---------------------------------------------------------------- costumes

func owns(kind: String, id: String) -> bool:
	if id == "red" or id == "bone" or id == "shadow":
		return true
	return bool(_g("own_" + kind, id, false))


func buy_costume(kind: String, item: Dictionary) -> bool:
	if owns(kind, item["id"]) or total_stars() < int(item["stars"]):
		return false
	if not spend(int(item["price"])):
		return false
	_s("own_" + kind, item["id"], true)
	equip(kind, item["id"])
	return true


func equip(kind: String, id: String) -> void:
	_s("wear", kind, id)
	save()


func worn(kind: String) -> String:
	return String(_g("wear", kind, "red" if kind == "scarf" else "shadow"))


func _find(list: Array, id: String) -> Dictionary:
	for it in list:
		if it["id"] == id:
			return it
	return list[0]


func scarf_color() -> Color:
	return _find(SCARVES, worn("scarf"))["col"]


func mask() -> Dictionary:
	return _find(MASKS, worn("mask"))


# ---------------------------------------------------------------- daily reward

func _today() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


func daily_ready() -> bool:
	return int(_g("daily", "last", -1)) != _today()


## Day of the streak the next claim is (0..6).
func daily_day() -> int:
	var last := int(_g("daily", "last", -1))
	var streak := int(_g("daily", "streak", 0))
	if last == _today() - 1:
		return streak % DAILY.size()
	if last == _today():
		return (streak - 1 + DAILY.size()) % DAILY.size()
	return 0


func claim_daily() -> int:
	if not daily_ready():
		return 0
	var day := daily_day()
	var g: int = DAILY[day]
	_s("daily", "streak", day + 1)
	_s("daily", "last", _today())
	add_gold(g)
	save()
	return g
