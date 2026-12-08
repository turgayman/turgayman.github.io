extends "res://scripts/overlay.gd"
## Today's three missions with progress bars and rewards, plus a chest for finishing all three.

var _rows: VBoxContainer
var _bonus: Button


func _ready() -> void:
	frame("GÜNLÜK GÖREVLER", UI.BLUE, Vector2(900, 560))
	var sub := UI.label("Görevler her gün yenilenir. Üçünü de bitir, sandığı kap!", 22, Color(UI.INK, 0.7), false, 0)
	body.add_child(sub)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 12)
	body.add_child(_rows)
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 16)
	body.add_child(bh)
	var chest := Control.new()
	chest.custom_minimum_size = Vector2(110, 96)
	chest.draw.connect(func(): Cosmetics.draw_chest(chest, Vector2(55, 90), 90.0, 0.0, 0.5 if Meta.missions_bonus_ready() else 0.0))
	bh.add_child(chest)
	_bonus = UI.button("", UI.PURPLE, 28, 420)
	_bonus.pressed.connect(_claim_bonus)
	bh.add_child(_bonus)
	_build()


func _build() -> void:
	for c in _rows.get_children():
		c.queue_free()
	var list := Meta.missions()
	var first: Button = null
	for i in list.size():
		var m: Dictionary = list[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UI.box(UI.CREAM.darkened(0.05) if not m["claimed"] else UI.GREEN.lightened(0.5), 18, 4, 4))
		_rows.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UI.label(String(m["text"]), 26, UI.INK, true, 0))
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(440, 26)
		var p := float(m["p"]) / float(m["n"])
		var txt := "%d / %d" % [int(m["p"]), int(m["n"])]
		bar.draw.connect(func():
			var r := Rect2(Vector2.ZERO, bar.size)
			UI.pill(bar, r, Color(0.86, 0.86, 0.9), 0.0)
			if p > 0.0:
				UI.pill(bar, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * p), r.size.y)), UI.GREEN, 0.0)
			bar.draw_string(Game.font_ui, Vector2(0, 20), txt, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 18, UI.INK))
		v.add_child(bar)
		var done := int(m["p"]) >= int(m["n"])
		var b: Button
		if m["claimed"]:
			b = UI.button("Alındı", UI.GREY, 24, 190)
			b.disabled = true
		elif done:
			b = UI.button("AL  +%d" % int(m["reward"]), UI.YELLOW, 26, 190)
			var idx := i
			b.pressed.connect(func(): _claim(idx, b))
			if first == null:
				first = b
		else:
			b = UI.button("+%d" % int(m["reward"]), UI.CREAM, 24, 190)
			b.disabled = true
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	var bonus_taken := not Meta.missions_bonus_ready()
	var all_claimed := true
	for m in list:
		if not m["claimed"]:
			all_claimed = false
	if Meta.missions_bonus_ready():
		_bonus.text = "SANDIĞI AL!"
		_bonus.disabled = false
		first = _bonus
	elif all_claimed and bonus_taken:
		_bonus.text = "Sandık alındı, yarın yine gel"
		_bonus.disabled = true
	else:
		_bonus.text = "%d görevi bitir: Sandık" % Meta.MISSION_COUNT
		_bonus.disabled = true
	if first != null:
		first.call_deferred("grab_focus")


func _claim(i: int, b: Button) -> void:
	var g := Meta.claim_mission(i)
	if g <= 0:
		return
	var at := b.get_global_rect().get_center()
	Sfx.play("unlock", -3.0)
	coin_burst(at, 14)
	float_text(at + Vector2(0, -40), "+%d" % g)
	_build()


func _claim_bonus() -> void:
	if not Meta.claim_missions_bonus():
		return
	Sfx.play("crystal", -2.0)
	float_text(_bonus.get_global_rect().get_center() + Vector2(0, -50), "+1 SANDIK", UI.PURPLE, 36)
	_build()
