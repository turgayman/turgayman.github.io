extends Node
## Autoload "Meta": the player's progress outside the levels: owned and equipped cosmetics,
## stats and achievements, the 7-day login calendar, daily missions, chests, the wheel and the
## ship. Everything is stored in Game's save file. Screens read from here and call in here.

const Catalog = preload("res://scripts/catalog.gd")

signal changed  # anything the menus show has changed (gold, badges, ...)

var daily_prompted := false  # the daily reward pops up once per app start


# ---------------------------------------------------------------- storage helpers

func _sg(section: String, key: String, def: Variant) -> Variant:
	return Game.save_get(section, key, def)


func _sp(section: String, key: String, v: Variant) -> void:
	Game.save_put(section, key, v)


static func today() -> String:
	return Time.get_date_string_from_system()


static func day_before(d: String) -> String:
	var u := Time.get_unix_time_from_datetime_string(d + "T12:00:00")
	return Time.get_date_string_from_unix_time(u - 86400)


# ---------------------------------------------------------------- cosmetics

func owns(id: String) -> bool:
	var it := Catalog.item(id)
	if it.is_empty():
		return false
	if int(it["price"]) == 0:
		return true
	if it.has("stars") and Game.total_stars() >= int(it["stars"]):
		return true
	var owned: Array = _sg("meta", "owned", [])
	return id in owned


func can_afford(id: String) -> bool:
	return Game.gold() >= int(Catalog.item(id).get("price", 0))


func buy(id: String) -> bool:
	var it := Catalog.item(id)
	if it.is_empty() or owns(id):
		return false
	var price := int(it["price"])
	if Game.gold() < price:
		return false
	Game.add_gold(-price)
	_grant(id)
	inc("bought", 1)
	mission_event("spend", price)
	equip(id)
	changed.emit()
	return true


func _grant(id: String) -> void:
	var owned: Array = _sg("meta", "owned", [])
	if not (id in owned):
		owned.append(id)
		_sp("meta", "owned", owned)


func equipped(cat: String) -> String:
	var def := ""
	for c in Catalog.CATS:
		if c["id"] == cat:
			def = c["default"]
	var id: String = _sg("equip", cat, def)
	# settings from older versions
	if cat == "skin":
		id = _sg("settings", "skin", id) if id == def else id
	if cat == "trail" and id == def:
		var old: String = _sg("settings", "trail", "none")
		if old != "none":
			id = "trail_" + old
	return id if owns(id) else def


func equip(id: String) -> void:
	var it := Catalog.item(id)
	if it.is_empty() or not owns(id):
		return
	_sp("equip", String(it["cat"]), id)
	changed.emit()


## Items that unlock for free at a star count, crossed going from `before` to `after`.
static func star_unlocks(before: int, after: int) -> Array:
	var out: Array = []
	for it in Catalog.ITEMS:
		if it.has("stars"):
			var need := int(it["stars"])
			if need > before and need <= after:
				out.append(String(it["name"]))
	return out


static func star_unlock_ids(before: int, after: int) -> Array:
	var out: Array = []
	for it in Catalog.ITEMS:
		if it.has("stars"):
			var need := int(it["stars"])
			if need > before and need <= after:
				out.append(String(it["id"]))
	return out


# ---------------------------------------------------------------- stats and achievements

func stat(key: String) -> int:
	return int(_sg("stats2", key, 0))


func inc(key: String, n: int = 1) -> void:
	set_stat(key, stat(key) + n)


func set_stat(key: String, v: int) -> void:
	_sp("stats2", key, v)
	for a in Catalog.ACHIEVEMENTS:
		if a["stat"] == key and v >= int(a["n"]):
			var done: Array = _sg("meta", "ach_done", [])
			if not (a["id"] in done):
				done.append(a["id"])
				_sp("meta", "ach_done", done)
				_toast("Rozet: " + String(a["name"]))
	changed.emit()


func ach_state(id: String) -> String:
	## "locked", "ready" (reached, reward waiting), "claimed"
	var claimed: Array = _sg("meta", "ach_claimed", [])
	if id in claimed:
		return "claimed"
	var done: Array = _sg("meta", "ach_done", [])
	return "ready" if id in done else "locked"


func claim_achievement(id: String) -> int:
	if ach_state(id) != "ready":
		return 0
	for a in Catalog.ACHIEVEMENTS:
		if a["id"] == id:
			var claimed: Array = _sg("meta", "ach_claimed", [])
			claimed.append(id)
			_sp("meta", "ach_claimed", claimed)
			Game.add_gold(int(a["gold"]))
			changed.emit()
			return int(a["gold"])
	return 0


func achievements_ready() -> int:
	var n := 0
	for a in Catalog.ACHIEVEMENTS:
		if ach_state(String(a["id"])) == "ready":
			n += 1
	return n


# ---------------------------------------------------------------- daily login calendar

func daily_ready() -> bool:
	return String(_sg("daily", "last", "")) != today()


## Day of the cycle (1..7) the next claim would be.
func daily_next_day() -> int:
	var last: String = _sg("daily", "last", "")
	var streak := int(_sg("daily", "streak", 0))
	if last == today():
		return streak
	if last == day_before(today()) and streak < 7:
		return streak + 1
	return 1


func daily_reward(day: int) -> int:
	var base: int = Catalog.DAILY[clampi(day, 1, 7) - 1]
	return int(round(float(base) * (1.0 + 0.25 * float(ship_level("cockpit")))))


## Claims today's reward; returns {"day", "gold", "chest"}.
func claim_daily() -> Dictionary:
	if not daily_ready():
		return {}
	var day := daily_next_day()
	var gold := daily_reward(day)
	Game.add_gold(gold)
	var chest := day == 7
	if chest:
		add_chest()
	_sp("daily", "last", today())
	_sp("daily", "streak", day)
	var run := int(_sg("daily", "run", 0))
	var prev: String = _sg("daily", "prev", "")
	run = run + 1 if prev == day_before(today()) else 1
	_sp("daily", "run", run)
	_sp("daily", "prev", today())
	set_stat("streak", maxi(stat("streak"), run))
	changed.emit()
	return {"day": day, "gold": gold, "chest": chest}


# ---------------------------------------------------------------- daily missions

func missions() -> Array:
	var d: String = _sg("missions", "date", "")
	if d != today():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(today() + "blip")
		var pool: Array = Catalog.MISSIONS.duplicate()
		var list: Array = []
		while list.size() < 3 and not pool.is_empty():
			var m: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
			var k := rng.randi_range(0, 1)
			list.append({"kind": m["kind"], "n": int(m["n"][k]), "reward": int(m["reward"][k]),
				"text": String(m["text"]) % int(m["n"][k]), "p": 0, "claimed": false})
		_sp("missions", "date", today())
		_sp("missions", "list", list)
		_sp("missions", "bonus", false)
	return _sg("missions", "list", [])


func mission_event(kind: String, amount: int = 1) -> void:
	var list := missions()
	var hit := false
	for m in list:
		if m["kind"] == kind and int(m["p"]) < int(m["n"]):
			var was_done := int(m["p"]) >= int(m["n"])
			m["p"] = mini(int(m["n"]), int(m["p"]) + amount)
			hit = true
			if not was_done and int(m["p"]) >= int(m["n"]):
				_toast("Görev tamam: " + String(m["text"]))
	if hit:
		_sp("missions", "list", list)
		changed.emit()


func claim_mission(i: int) -> int:
	var list := missions()
	if i < 0 or i >= list.size():
		return 0
	var m: Dictionary = list[i]
	if m["claimed"] or int(m["p"]) < int(m["n"]):
		return 0
	m["claimed"] = true
	_sp("missions", "list", list)
	Game.add_gold(int(m["reward"]))
	inc("missions", 1)
	changed.emit()
	return int(m["reward"])


func missions_bonus_ready() -> bool:
	if bool(_sg("missions", "bonus", false)):
		return false
	for m in missions():
		if not m["claimed"]:
			return false
	return true


func claim_missions_bonus() -> bool:
	if not missions_bonus_ready():
		return false
	_sp("missions", "bonus", true)
	add_chest()
	changed.emit()
	return true


func missions_ready() -> int:
	var n := 0
	for m in missions():
		if not m["claimed"] and int(m["p"]) >= int(m["n"]):
			n += 1
	return n + (1 if missions_bonus_ready() else 0)


# ---------------------------------------------------------------- chests

func chests() -> int:
	return int(_sg("meta", "chests", 0))


func add_chest(n: int = 1) -> void:
	_sp("meta", "chests", chests() + n)
	changed.emit()


## Opens a chest: some gold and, often, a cosmetic the player does not have yet.
func open_chest() -> Dictionary:
	if chests() <= 0:
		return {}
	_sp("meta", "chests", chests() - 1)
	var gold := randi_range(8, 25) * 10
	var item := ""
	if randf() < 0.5:
		var pool: Array = []
		for it in Catalog.ITEMS:
			if int(it["price"]) > 0 and int(it["price"]) <= 650 and not it.has("stars") and not owns(String(it["id"])):
				pool.append(it["id"])
		if not pool.is_empty():
			item = pool[randi() % pool.size()]
			_grant(item)
	if item == "":
		gold += 100
	Game.add_gold(gold)
	inc("chests", 1)
	changed.emit()
	return {"gold": gold, "item": item}


# ---------------------------------------------------------------- wheel

func wheel_ready() -> bool:
	return String(_sg("wheel", "last", "")) != today()


## Picks the slice (index into Catalog.WHEEL); apply it with wheel_pay after the animation.
func wheel_spin() -> int:
	if not wheel_ready():
		return -1
	_sp("wheel", "last", today())
	var weights := [16, 14, 16, 6, 16, 6, 12, 3]
	var total := 0
	for w in weights:
		total += w
	var r := randi() % total
	for i in weights.size():
		r -= weights[i]
		if r < 0:
			return i
	return 0


func wheel_pay(i: int) -> void:
	var s = Catalog.WHEEL[i]
	if s is String:
		add_chest()
	else:
		Game.add_gold(int(s))
	inc("spins", 1)
	changed.emit()


# ---------------------------------------------------------------- ship

func ship_level(part: String) -> int:
	return int(_sg("ship", part, 0))


func ship_cost(part: String) -> int:
	var lv := ship_level(part)
	for p in Catalog.SHIP:
		if p["id"] == part and lv < 3:
			return int(p["cost"][lv])
	return -1


func ship_upgrade(part: String) -> bool:
	var c := ship_cost(part)
	if c < 0 or Game.gold() < c:
		return false
	Game.add_gold(-c)
	_sp("ship", part, ship_level(part) + 1)
	inc("ship", 1)
	mission_event("spend", c)
	changed.emit()
	return true


func ship_total() -> int:
	var n := 0
	for p in Catalog.SHIP:
		n += ship_level(String(p["id"]))
	return n


## Extra coin pickup reach from the antenna, in pixels.
func magnet_reach() -> float:
	return 40.0 * float(ship_level("antenna"))


func gold_bonus_pct() -> int:
	return 10 * ship_level("engine")


# ---------------------------------------------------------------- events from levels

func on_level_clear(coins: int, star: bool, rank: String, deaths: int, first: bool, wi: int, li: int) -> Dictionary:
	var out := {"chest": false}
	inc("clears", 1)
	mission_event("clear", 1)
	if star:
		mission_event("star", 1)
	if rank == "S":
		mission_event("rank_s", 1)
		set_stat("s_ranks", Game.s_rank_count())
	if deaths == 0:
		inc("nodeath", 1)
		mission_event("nodeath", 1)
	set_stat("stars", Game.total_stars())
	var worlds := 0
	for w in Game.Levels.WORLDS.size():
		var lv: Array = Game.Levels.WORLDS[w]["levels"]
		if not Game.level_record(w, lv.size() - 1).is_empty():
			worlds += 1
	if worlds > stat("worlds"):
		set_stat("worlds", worlds)
	# a chest the first time each world's last level is cleared
	var lvls: Array = Game.Levels.WORLDS[wi]["levels"]
	if first and li == lvls.size() - 1:
		add_chest()
		out["chest"] = true
	return out


func on_coin() -> void:
	inc("coins", 1)
	mission_event("coins", 1)


func on_death() -> void:
	inc("deaths", 1)


func on_flag() -> void:
	inc("flags", 1)
	mission_event("flag", 1)


## Anything waiting to be collected on the menus (for the badge dots).
func badges() -> Dictionary:
	return {"daily": daily_ready(), "missions": missions_ready(), "ach": achievements_ready(),
		"wheel": wheel_ready(), "chests": chests()}


# ---------------------------------------------------------------- toasts
## Small banners ("Rozet: ...", "Görev tamam: ...") that slide in at the top of any screen.

const UI = preload("res://scripts/ui.gd")

var _toasts: Array = []
var _toast_t := 0.0
var _toast_text := ""
var _toast_layer: CanvasLayer
var _toast_c: Control


func _ready() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 60
	add_child(_toast_layer)
	_toast_c = Control.new()
	_toast_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_c.draw.connect(_draw_toast)
	_toast_layer.add_child(_toast_c)


func _toast(text: String) -> void:
	_toasts.append(text)


func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast_c.queue_redraw()
	elif not _toasts.is_empty():
		_toast_text = _toasts.pop_front()
		_toast_t = 2.6
		Sfx.play("unlock", -8.0, 1.5)
	elif _toast_text != "":
		_toast_text = ""
		_toast_c.queue_redraw()


func _draw_toast() -> void:
	if _toast_text == "" or _toast_t <= 0.0:
		return
	var vs := _toast_c.size
	var age := 2.6 - _toast_t
	var k := minf(1.0, minf(age * 5.0, _toast_t * 5.0))
	var f := Game.font_title
	var w := f.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 90.0
	var r := Rect2(vs.x * 0.5 - w * 0.5, lerpf(-70.0, 14.0, k), w, 56)
	UI.pill(_toast_c, r, UI.YELLOW.lightened(0.2))
	var m := r.position + Vector2(34, 28)
	_toast_c.draw_circle(m, 18.0, UI.INK)
	_toast_c.draw_circle(m, 14.0, UI.YELLOW)
	_toast_c.draw_string(f, Vector2(r.position.x + 60, r.position.y + 38), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UI.INK)
