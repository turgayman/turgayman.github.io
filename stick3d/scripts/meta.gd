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
	{"id": "star", "name": "SHURİKEN", "desc": "Havadayken Chi: üç shuriken (1 chi)", "max": 1, "cost": [400], "move": true},
	{"id": "wallrun", "name": "DUVAR KOŞUSU", "desc": "Zıplayıp duvara doğru bas: yukarı koş", "max": 1, "cost": [350], "move": true},
	{"id": "dive", "name": "KARTAL DALIŞI", "desc": "Havada Aşağı + Atıl: kılıçla çapraz dalış", "max": 1, "cost": [500], "move": true},
]

## Scarf and mask colours. "stars" is the number of stars needed before it can be bought.
const SCARVES := [
	{"id": "red", "name": "Neon Mavi", "col": Color(0.15, 0.85, 1.0), "price": 0, "stars": 0},
	{"id": "white", "name": "Ay Beyazı", "col": Color(0.9, 0.94, 1.0), "price": 200, "stars": 0},
	{"id": "gold", "name": "İmparator Altını", "col": Color(1.0, 0.72, 0.15), "price": 400, "stars": 3},
	{"id": "jade", "name": "Yeşim", "col": Color(0.2, 1.0, 0.55), "price": 400, "stars": 3},
	{"id": "violet", "name": "Gece Moru", "col": Color(0.72, 0.3, 1.0), "price": 600, "stars": 5},
	{"id": "sky", "name": "Kan Kırmızısı", "col": Color(1.0, 0.16, 0.22), "price": 600, "stars": 5},
]
## Eye glows. An eye colour with zero alpha follows the neon colour.
const MASKS := [
	{"id": "shadow", "name": "Neon Gözler", "col": Color(0.03, 0.03, 0.038), "eye": Color(0, 0, 0, 0), "price": 0, "stars": 0},
	{"id": "bone", "name": "Ay Gözleri", "col": Color(0.03, 0.03, 0.038), "eye": Color(0.95, 0.97, 1.0), "price": 0, "stars": 0},
	{"id": "oni", "name": "Oni Gözleri", "col": Color(0.03, 0.03, 0.038), "eye": Color(1.0, 0.8, 0.2), "price": 350, "stars": 2},
	{"id": "ink", "name": "Kan Gözleri", "col": Color(0.03, 0.03, 0.038), "eye": Color(1.0, 0.15, 0.12), "price": 500, "stars": 4},
	{"id": "jade", "name": "Yeşim Gözleri", "col": Color(0.03, 0.03, 0.038), "eye": Color(0.3, 1.0, 0.6), "price": 700, "stars": 6},
]

const DAILY := [60, 90, 130, 170, 220, 280, 600]

## Daily quests: three are drawn each day. "n" is the goal, scaled by the day's tier.
const QUESTS := [
	{"id": "kills", "text": "%d düşman yen", "n": [15, 25, 40], "gold": [60, 90, 130]},
	{"id": "dodges", "text": "%d kusursuz kaçış yap", "n": [3, 6, 10], "gold": [60, 90, 130]},
	{"id": "clears", "text": "%d bölüm bitir", "n": [1, 2, 3], "gold": [70, 110, 160]},
	{"id": "palms", "text": "%d Avuç Dalgası at", "n": [2, 4, 6], "gold": [50, 80, 110]},
	{"id": "gold", "text": "%d altın topla", "n": [150, 300, 500], "gold": [50, 80, 120]},
	{"id": "bosses", "text": "%d usta yen", "n": [1, 1, 2], "gold": [90, 90, 180]},
	{"id": "heals", "text": "%d kez meditasyonla iyileş", "n": [1, 2, 3], "gold": [50, 70, 100]},
	{"id": "duels", "text": "%d düello oyna", "n": [1, 2, 3], "gold": [50, 80, 110]},
]

## Achievements: reach "n" of a lifetime stat, then claim the gold.
const ACHIEVEMENTS := [
	{"id": "first_blood", "name": "İlk Kan", "desc": "İlk düşmanını yen", "stat": "kills", "n": 1, "gold": 30},
	{"id": "hundred", "name": "Yüz Kılıç", "desc": "100 düşman yen", "stat": "kills", "n": 100, "gold": 150},
	{"id": "thousand", "name": "Bin Gölge", "desc": "500 düşman yen", "stat": "kills", "n": 500, "gold": 400},
	{"id": "tao", "name": "Demir Kırıcı", "desc": "Demir Yumruk Tao'yu yen", "stat": "boss_tao", "n": 1, "gold": 100},
	{"id": "lotus", "name": "Lotus Solduran", "desc": "Kızıl Lotus'u yen", "stat": "boss_lotus", "n": 1, "gold": 120},
	{"id": "frost", "name": "Buzu Eriten", "desc": "Buz Keşişi'ni yen", "stat": "boss_frost", "n": 1, "gold": 150},
	{"id": "storm", "name": "Fırtına Dindiren", "desc": "Fırtına Ejderi'ni yen", "stat": "boss_storm", "n": 1, "gold": 180},
	{"id": "emperor", "name": "Gölgenin Sonu", "desc": "Gölge İmparator'u yen", "stat": "boss_emperor", "n": 1, "gold": 300},
	{"id": "wind", "name": "Rüzgâr Gibi", "desc": "25 kusursuz kaçış", "stat": "dodges", "n": 25, "gold": 100},
	{"id": "ghost", "name": "Hayalet", "desc": "150 kusursuz kaçış", "stat": "dodges", "n": 150, "gold": 250},
	{"id": "inner", "name": "İç Ateş", "desc": "20 Avuç Dalgası", "stat": "palms", "n": 20, "gold": 80},
	{"id": "stars", "name": "Yıldız Yağmuru", "desc": "60 shuriken fırlat", "stat": "stars_thrown", "n": 60, "gold": 100},
	{"id": "eagle", "name": "Kartal", "desc": "20 Kartal Dalışı", "stat": "dives", "n": 20, "gold": 100},
	{"id": "flawless", "name": "Kusursuz", "desc": "3 bölümü ölmeden bitir", "stat": "flawless", "n": 3, "gold": 150},
	{"id": "dragon", "name": "Altın Ejder", "desc": "Toplam 5000 altın kazan", "stat": "gold_total", "n": 5000, "gold": 200},
	{"id": "duelist", "name": "Düello Ustası", "desc": "10 düello kazan", "stat": "duel_wins", "n": 10, "gold": 200},
	{"id": "survivor", "name": "Dayanıklı", "desc": "Hayatta Kalma'da 10 dalga dayan", "stat": "survival_best", "n": 10, "gold": 150},
	{"id": "unbroken", "name": "Kırılmaz", "desc": "Hayatta Kalma'da 25 dalga dayan", "stat": "survival_best", "n": 25, "gold": 400},
	{"id": "comrade", "name": "Yol Arkadaşı", "desc": "Wi-Fi'da yoldaşınla 3 bölüm bitir", "stat": "coop_clears", "n": 3, "gold": 200},
	{"id": "legend", "name": "Efsane", "desc": "Destanın beş bölümünü de bitir", "stat": "chapters", "n": 5, "gold": 500},
]

## Belt ranks, earned with rank points (stars, achievements, foes and masters beaten).
const BELTS := [
	{"name": "BEYAZ KUŞAK", "col": Color(0.92, 0.92, 0.9), "pts": 0},
	{"name": "SARI KUŞAK", "col": Color(0.95, 0.8, 0.2), "pts": 60},
	{"name": "TURUNCU KUŞAK", "col": Color(0.95, 0.5, 0.15), "pts": 150},
	{"name": "YEŞİL KUŞAK", "col": Color(0.2, 0.65, 0.3), "pts": 280},
	{"name": "MAVİ KUŞAK", "col": Color(0.2, 0.45, 0.9), "pts": 450},
	{"name": "KAHVERENGİ KUŞAK", "col": Color(0.45, 0.27, 0.12), "pts": 650},
	{"name": "SİYAH KUŞAK", "col": Color(0.05, 0.05, 0.05), "pts": 900},
]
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
	if n > 0:
		_day_add("gold", n)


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


# ---------------------------------------------------------------- stats, quests, achievements, belts

func stat(k: String) -> int:
	return int(_g("stats", k, 0))


## Counts something the player did, for achievements and today's quests.
func track(k: String, n: int = 1) -> void:
	_s("stats", k, stat(k) + n)
	_day_add(k, n)


func set_stat_max(k: String, v: int) -> void:
	if v > stat(k):
		_s("stats", k, v)


func _day_add(k: String, n: int) -> void:
	_day_roll()
	_s("day", k, int(_g("day", k, 0)) + n)


## A new day starts a new page of quests.
func _day_roll() -> void:
	if int(_g("day", "d", -1)) != _today():
		if _cfg.has_section("day"):
			_cfg.erase_section("day")
		_cfg.set_value("day", "d", _today())


func daily_quests() -> Array:
	_day_roll()
	var r := RandomNumberGenerator.new()
	r.seed = _today() * 7919 + 13
	var pool := range(QUESTS.size())
	var out: Array = []
	for i in 3:
		var j: int = pool.pop_at(r.randi() % pool.size())
		var q: Dictionary = QUESTS[j]
		var tier := i
		var goal: int = q["n"][tier]
		out.append({"id": q["id"], "text": String(q["text"]) % goal, "n": goal, "gold": int(q["gold"][tier]),
			"prog": mini(goal, int(_g("day", q["id"], 0))), "claimed": bool(_g("day", "claimed%d" % i, false))})
	return out


func claim_quest(i: int) -> int:
	var q: Dictionary = daily_quests()[i]
	if q["claimed"] or q["prog"] < q["n"]:
		return 0
	_s("day", "claimed%d" % i, true)
	add_gold(int(q["gold"]))
	save()
	return int(q["gold"])


func quests_ready() -> int:
	var n := 0
	for q in daily_quests():
		if not q["claimed"] and q["prog"] >= q["n"]:
			n += 1
	return n


func ach_claimed(id: String) -> bool:
	return bool(_g("ach", id, false))


func ach_done(a: Dictionary) -> bool:
	return stat(String(a["stat"])) >= int(a["n"])


func claim_ach(a: Dictionary) -> int:
	if ach_claimed(a["id"]) or not ach_done(a):
		return 0
	_s("ach", a["id"], true)
	add_gold(int(a["gold"]))
	save()
	return int(a["gold"])


func achs_ready() -> int:
	var n := 0
	for a in ACHIEVEMENTS:
		if ach_done(a) and not ach_claimed(a["id"]):
			n += 1
	return n


func ach_count() -> int:
	var n := 0
	for a in ACHIEVEMENTS:
		if ach_claimed(a["id"]):
			n += 1
	return n


func rank_points() -> int:
	return total_stars() * 10 + ach_count() * 15 + mini(stat("kills"), 1500) / 10 + mini(stat("bosses"), 30) * 10


func belt_index() -> int:
	var p := rank_points()
	var b := 0
	for i in BELTS.size():
		if p >= int(BELTS[i]["pts"]):
			b = i
	return b


func belt() -> Dictionary:
	return BELTS[belt_index()]


## 0..1 toward the next belt (1 at black).
func belt_progress() -> float:
	var i := belt_index()
	if i >= BELTS.size() - 1:
		return 1.0
	var a := float(BELTS[i]["pts"])
	var b := float(BELTS[i + 1]["pts"])
	return clampf((float(rank_points()) - a) / (b - a), 0.0, 1.0)


# ---------------------------------------------------------------- online name and the weekly event

## The name shown on the online boards: picked once, "Ninja" and four digits.
func nick() -> String:
	var n := String(_g("profile", "nick", ""))
	if n == "":
		n = "Ninja%04d" % (randi() % 10000)
		_s("profile", "nick", n)
		save()
	return n


## ISO year and week of today, e.g. [2026, 50]. The relay server counts weeks the same way.
static func iso_week() -> Array:
	var d := Time.get_date_dict_from_system()
	var day := Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"]})
	var wd := (int(d["weekday"]) + 6) % 7  # Monday = 0
	var thu := day + (3 - wd) * 86400
	var td := Time.get_date_dict_from_unix_time(thu)
	var jan1 := Time.get_unix_time_from_datetime_dict({"year": td["year"], "month": 1, "day": 1})
	return [int(td["year"]), int((thu - jan1) / 86400) / 7 + 1]


## This week's Hayatta Kalma event: the chapter whose yard pays double gold.
static func week_theme(chapters: int = 5) -> int:
	var w := iso_week()
	return (int(w[0]) * 53 + int(w[1])) % chapters


const EVENT_GOLD_K := 2
