extends "res://scripts/overlay.gd"
## The weekly event (one goal, three reward steps) and the Season Road (50 tiers of rewards
## earned by playing; the Altın Bilet row is shown but not for sale yet).

var _ev: VBoxContainer
var _road: HBoxContainer
var _scroll: ScrollContainer
var _head: Label
var _xpbar: Control


func _ready() -> void:
	frame("SEZON " + str(Meta.season_number()), UI.ORANGE, Vector2(1180, 620))
	_ev = VBoxContainer.new()
	_ev.add_theme_constant_override("separation", 6)
	body.add_child(_ev)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 16)
	body.add_child(sh)
	_head = UI.label("", 30, UI.INK, true, 0)
	sh.add_child(_head)
	_xpbar = Control.new()
	_xpbar.custom_minimum_size = Vector2(380, 30)
	_xpbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xpbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xpbar.draw.connect(_draw_xp)
	sh.add_child(_xpbar)
	var left := UI.label("%d gün kaldı" % Meta.season_days_left(), 22, Color(UI.INK, 0.6), false, 0)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(left)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(1120, 300)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_road = HBoxContainer.new()
	_road.add_theme_constant_override("separation", 10)
	_scroll.add_child(_road)
	var tip := UI.label("XP: bölüm bitir, görev al, Günün Bölümü ve Sonsuz Koşu oyna. Altın Bilet yakında!", 20, Color(UI.INK, 0.6), false, 0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(tip)
	_build()


func _draw_xp() -> void:
	var r := Rect2(Vector2.ZERO, _xpbar.size)
	UI.pill(_xpbar, r, Color(0.86, 0.86, 0.9), 0.0)
	var xp := Meta.season_xp_total()
	var full := Meta.season_tier() >= Meta.SEASON_TIERS
	var p := 1.0 if full else float(xp % Meta.SEASON_XP) / float(Meta.SEASON_XP)
	if p > 0.0:
		UI.pill(_xpbar, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * p), r.size.y)), UI.ORANGE, 0.0)
	var txt := "TAMAMLANDI!" if full else "%d / %d XP" % [xp % Meta.SEASON_XP, Meta.SEASON_XP]
	_xpbar.draw_string(Game.font_ui, Vector2(0, 22), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 19, UI.INK)


func _build() -> void:
	for c in _ev.get_children():
		c.queue_free()
	for c in _road.get_children():
		c.queue_free()
	var focus: Button = null
	# --- weekly event
	var w := Meta.weekly()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UI.box(UI.YELLOW.lightened(0.6), 18, 4, 4))
	_ev.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	box.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label("%s  ·  %d gün kaldı" % [w["title"], Meta.week_days_left()], 22, UI.ORANGE.darkened(0.25), true, 0))
	v.add_child(UI.label(String(w["text"]), 26, UI.INK, true, 0))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(620, 28)
	var reached := Meta.weekly_reached(w)
	var claimed := int(w["claimed"])
	bar.draw.connect(func():
		var r := Rect2(Vector2.ZERO, bar.size)
		UI.pill(bar, r, Color(0.86, 0.86, 0.9), 0.0)
		var p := float(w["p"]) / float(w["n"])
		if p > 0.0:
			UI.pill(bar, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * p), r.size.y)), UI.GREEN, 0.0)
		for i in Meta.WEEKLY_STEPS.size():
			var f: float = Meta.WEEKLY_STEPS[i]
			var c := Vector2(r.size.x * f - (14.0 if f >= 1.0 else 0.0), r.size.y * 0.5)
			var col := UI.GREY if i >= reached else (UI.YELLOW if i >= claimed else UI.GREEN.darkened(0.2))
			bar.draw_circle(c, 15.0, UI.INK)
			bar.draw_circle(c, 11.0, col)
		bar.draw_string(Game.font_ui, Vector2(0, 21), "%d / %d" % [int(w["p"]), int(w["n"])], HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 40.0, 18, UI.INK))
	v.add_child(bar)
	var b: Button
	if claimed < reached:
		var g: int = Meta.WEEKLY_PAY[claimed]
		var last := claimed == Meta.WEEKLY_STEPS.size() - 1
		b = UI.button("AL  +%d%s" % [g, " +Sandık" if last else ""], UI.YELLOW, 24, 260)
		b.pressed.connect(func(): _claim_week(b))
		focus = b
	elif claimed >= Meta.WEEKLY_STEPS.size():
		b = UI.button("Bitti! Haftaya yine gel", UI.GREY, 20, 260)
		b.disabled = true
	else:
		var g2: int = Meta.WEEKLY_PAY[claimed]
		b = UI.button("Sıradaki: +%d" % g2, UI.CREAM, 22, 260)
		b.disabled = true
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	# --- season road
	var tier := Meta.season_tier()
	var got := Meta.season_claimed()
	_head.text = "Sezon Yolu  ·  Kademe %d / %d" % [tier, Meta.SEASON_TIERS]
	_xpbar.queue_redraw()
	for t in range(1, Meta.SEASON_TIERS + 1):
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		_road.add_child(col)
		var num := UI.label(str(t), 24, UI.ORANGE if t <= tier else Color(UI.INK, 0.45), true, 0)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(num)
		var rw := Meta.season_reward(t)
		col.add_child(_tile(t, rw, t <= got, t == got + 1 and t <= tier))
		if t == got + 1 and t <= tier:
			var cb := UI.button("AL", UI.YELLOW, 22, 120)
			cb.pressed.connect(func(): _claim_tier(cb))
			col.add_child(cb)
			if focus == null:
				focus = cb
		else:
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(120, 50)
			col.add_child(sp)
		col.add_child(_premium(t))
	if focus != null:
		focus.call_deferred("grab_focus")
	# show the current tier
	var at := maxi(0, got - 2) * 130
	get_tree().process_frame.connect(func(): _scroll.scroll_horizontal = at, CONNECT_ONE_SHOT)


func _tile(t: int, rw: Dictionary, done: bool, ready_now: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(120, 110)
	c.draw.connect(func():
		var r := Rect2(Vector2(2, 2), c.size - Vector2(4, 4))
		var bg := UI.GREEN.lightened(0.45) if done else (UI.YELLOW.lightened(0.35) if ready_now else UI.CREAM.darkened(0.06))
		UI.pill(c, r, bg, 3.0)
		if int(rw["chests"]) > 0:
			Cosmetics.draw_chest(c, Vector2(60, 70), 56.0, 0.0, 0.0)
			if int(rw["chests"]) > 1:
				c.draw_string(Game.font_title, Vector2(70, 34), "x%d" % int(rw["chests"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.PURPLE)
		else:
			c.draw_texture_rect(Game.tex("tiles/hud_coin"), Rect2(38, 16, 44, 44), false)
		c.draw_string(Game.font_title, Vector2(0, 98), "+%d" % int(rw["gold"]), HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 22, UI.ORANGE.darkened(0.3))
		if done:
			c.draw_string(Game.font_title, Vector2(84, 34), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.GREEN.darkened(0.3)))
	return c


func _premium(t: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(120, 80)
	var txt := Meta.season_premium(t)
	c.draw.connect(func():
		var r := Rect2(Vector2(2, 2), c.size - Vector2(4, 4))
		UI.pill(c, r, Color(0.98, 0.86, 0.45), 3.0)
		c.draw_rect(r.grow(-3.0), Color(UI.INK, 0.25))
		c.draw_string(Game.font_ui, Vector2(0, 30), "ALTIN BİLET", HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 15, Color(1, 1, 1, 0.9))
		c.draw_string(Game.font_title, Vector2(0, 60), txt, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 19, Color(1, 1, 1, 0.85)))
	if t == 1:
		c.tooltip_text = "Altın Bilet yakında!"
	return c


func _claim_tier(b: Button) -> void:
	var r := Meta.claim_season()
	if r.is_empty():
		return
	var at := b.get_global_rect().get_center()
	Sfx.play("unlock", -3.0)
	coin_burst(at, 12)
	float_text(at + Vector2(0, -60), "+%d" % int(r["gold"]))
	if int(r["chests"]) > 0:
		float_text(at + Vector2(0, -110), "+%d SANDIK" % int(r["chests"]), UI.PURPLE, 30)
	_build()


func _claim_week(b: Button) -> void:
	var r := Meta.claim_weekly()
	if r.is_empty():
		return
	var at := b.get_global_rect().get_center()
	Sfx.play("crystal", -2.0)
	coin_burst(at, 16)
	float_text(at + Vector2(0, -50), "+%d" % int(r["gold"]))
	if r["chest"]:
		float_text(at + Vector2(0, -100), "+1 SANDIK", UI.PURPLE, 30)
	_build()
