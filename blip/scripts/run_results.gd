extends "res://scripts/overlay.gd"
## End card of the daily level and the endless run: what you did, the record, the gold.

const BossDefs = preload("res://scripts/boss_defs.gd")

var level
var cleared := false
var _total := 0


func _ready() -> void:
	var daily: bool = level.mode == "daily"
	var tower: bool = level.mode == "tower"
	if tower:
		frame("BOSS KULESİ · KAT %d" % (level.tower_floor + 1), UI.RED, Vector2(760, 0))
	else:
		frame("GÜNÜN BÖLÜMÜ" if daily else "SONSUZ KOŞU", UI.ORANGE if daily else UI.PURPLE, Vector2(760, 0))
	var lines: Array = []
	if level.coins_got > 0:
		lines.append(["Toplanan altın", level.coins_got])
	if tower:
		_tower(lines)
	elif daily:
		_daily(lines)
	else:
		_endless(lines)
	var pct: int = Meta.gold_bonus_pct()
	var sum := 0
	for l in lines:
		sum += int(l[1])
	if pct > 0 and sum > 0:
		var extra := int(ceil(float(sum) * float(pct) / 100.0))
		lines.append(["Gemi motoru %%%d" % pct, extra])
		sum += extra
	_total = sum
	Game.add_gold(sum)
	Game.flush()
	if not lines.is_empty():
		var parts: PackedStringArray = []
		for l in lines:
			parts.append("%s +%d" % [l[0], int(l[1])])
		var gl := UI.label("  ·  ".join(parts), 20, Color(UI.INK, 0.7), false, 0)
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gl.custom_minimum_size.x = 700
		body.add_child(gl)
	var gt := UI.coin_amount(sum, 44)
	body.add_child(gt)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var again := UI.button("Tekrar", UI.GREEN, 32, 220)
	if tower:
		var fl: int = level.tower_floor
		again.pressed.connect(func(): Game.main.play_tower(fl))
		row.add_child(again)
		if cleared and fl + 1 < BossDefs.TOWER.size():
			var nx := UI.button("Sonraki Kat ›", UI.RED, 32, 260)
			nx.pressed.connect(func(): Game.main.play_tower(fl + 1))
			row.add_child(nx)
			again = nx
		var tw2 := UI.button("Kule", UI.BLUE, 32, 180)
		tw2.pressed.connect(func():
			_closing = true
			Game.main.show_tower())
		row.add_child(tw2)
	else:
		again.pressed.connect(func(): Game.main.play_run(level.mode, level.run_seed if daily else -1))
		row.add_child(again)
		var menu := UI.button("Ana Menü", UI.BLUE, 32, 220)
		menu.pressed.connect(close)
		row.add_child(menu)
	again.call_deferred("grab_focus")
	if sum > 0:
		var tw := create_tween()
		tw.tween_interval(0.4)
		tw.tween_callback(func():
			coin_burst(gt.get_global_rect().get_center(), 14)
			Sfx.play("crystal", -6.0, 1.3))


func _stat_row(name_s: String, val: String, extra: String = "") -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 16)
	var a := UI.label(name_s, 28, Color(UI.INK, 0.65), true, 0)
	a.custom_minimum_size.x = 200
	h.add_child(a)
	h.add_child(UI.label(val, 32, UI.INK, true, 0))
	if extra != "":
		h.add_child(UI.label(extra, 22, UI.RED, true, 0))
	body.add_child(h)


func _daily(lines: Array) -> void:
	var t: float = level.time
	var par := float(level.data.get("par", 30.0))
	var day: int = level.run_seed
	var first: bool = int(Meta._sg("runs", "daily_day", 0)) != day
	var best := float(Meta._sg("runs", "daily_best", 9999.0)) if not first else 9999.0
	var rec := t < best
	if first:
		Meta._sp("runs", "daily_day", day)
		Meta.inc("dailies", 1)
		Meta.mission_event("daily", 1)
		Meta.mission_event("clear", 1)
		lines.append(["Bugünün ilk bitirişi", 100])
		Meta.season_xp(50)
	if rec:
		Meta._sp("runs", "daily_best", t)
	var rk := Game.rank(t, par)
	if rk == "S":
		lines.append(["S derecesi", 15])
	var sub := UI.label("%s  ·  %s" % [Runs_today(), "Herkes için aynı bölüm"], 24, UI.INK, false, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	_stat_row("Süre", Game.fmt_time(t), "  YENİ REKOR!" if rec and not first else "")
	_stat_row("Bugünün en iyisi", Game.fmt_time(minf(t, best)))
	_stat_row("Hedef (S)", Game.fmt_time(par))
	_stat_row("Derece", rk)
	_stat_row("Ölüm", str(level.deaths))


func _tower(lines: Array) -> void:
	var fl: int = level.tower_floor
	var d := BossDefs.get_def(BossDefs.TOWER[fl])
	var first: bool = cleared and Game.tower_beat(fl)
	Meta.set_stat("tower", Game.tower_cleared())
	var big := UI.label(String(d.get("name", "")), 56, UI.RED)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(big)
	var sub := UI.label("%s  ·  YENİLDİ!" % String(d.get("sub", "")), 24, UI.INK, false, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	_stat_row("Süre", Game.fmt_time(level.time))
	_stat_row("Ölüm", str(level.deaths))
	_stat_row("Kule", "%d / %d kat" % [Game.tower_cleared(), BossDefs.TOWER.size()])
	if first:
		lines.append(["İlk zafer", 120 + fl * 10])
		Meta.season_xp(60)
		if (fl + 1) % 8 == 0:
			Meta.add_chest()
			lines.append(["Kule sandığı kazandın", 0])
	else:
		lines.append(["Tekrar zafer", 20])
	if level.deaths == 0:
		lines.append(["Hiç ölmeden", 25])


func Runs_today() -> String:
	return preload("res://scripts/runs.gd").today_name()


func _endless(lines: Array) -> void:
	var d: int = level.distance()
	var best := int(Meta._sg("runs", "endless_best", 0))
	var rec := d > best
	if rec:
		Meta._sp("runs", "endless_best", d)
	Meta.set_stat("endless_best", maxi(d, best))
	Meta.mission_event("endless_m", d)
	Meta.season_xp(mini(60, d / 4))
	Meta.inc("runs", 1)
	var big := UI.label("%d m" % d, 72, UI.PURPLE)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(big)
	if rec and best > 0:
		var nr := UI.label("YENİ REKOR!", 30, UI.RED)
		nr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(nr)
		Sfx.play("star", -4.0)
	_stat_row("En iyi", "%d m" % maxi(d, best))
	if cleared:
		_stat_row("Sonuna ulaştın!", "")
	if d >= 10:
		lines.append(["Mesafe", int(d / 5)])


func close() -> void:
	if _closing:
		return
	super.close()
	Game.main.show_title()
