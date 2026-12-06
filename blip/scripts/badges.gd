extends "res://scripts/overlay.gd"
## Achievements: a list of badges with progress; reached ones pay out gold when claimed.

var _list: VBoxContainer
var _head: Label


func _ready() -> void:
	frame("ROZETLER", UI.PURPLE, Vector2(980, 640))
	_head = UI.label("", 22, Color(UI.INK, 0.7), false, 0)
	body.add_child(_head)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(920, 480)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	_build()


func _sorted() -> Array:
	var order := {"ready": 0, "locked": 1, "claimed": 2}
	var arr: Array = Catalog.ACHIEVEMENTS.duplicate()
	var idx := {}
	for i in arr.size():
		idx[arr[i]["id"]] = i
	arr.sort_custom(func(a, b):
		var sa: int = order[Meta.ach_state(String(a["id"]))]
		var sb: int = order[Meta.ach_state(String(b["id"]))]
		if sa != sb:
			return sa < sb
		return int(idx[a["id"]]) < int(idx[b["id"]]))
	return arr


func _build() -> void:
	for c in _list.get_children():
		c.queue_free()
	var got := 0
	for a in Catalog.ACHIEVEMENTS:
		if Meta.ach_state(String(a["id"])) != "locked":
			got += 1
	_head.text = "%d / %d rozet kazandın. Hazır olanlara dokun, altını al!" % [got, Catalog.ACHIEVEMENTS.size()]
	var first: Button = null
	for a in _sorted():
		var id: String = a["id"]
		var st := Meta.ach_state(id)
		var row := PanelContainer.new()
		var col := UI.CREAM.darkened(0.05)
		if st == "ready":
			col = UI.YELLOW.lightened(0.45)
		elif st == "claimed":
			col = UI.GREEN.lightened(0.55)
		row.add_theme_stylebox_override("panel", UI.box(col, 18, 4, 4))
		_list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		row.add_child(h)
		var medal := Control.new()
		medal.custom_minimum_size = Vector2(60, 60)
		medal.draw.connect(func(): _draw_medal(medal, st))
		h.add_child(medal)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UI.label(String(a["name"]), 26, UI.INK, true, 0))
		var have := mini(Meta.stat(String(a["stat"])), int(a["n"]))
		var d := String(a["desc"])
		if st == "locked":
			d += "   (%d / %d)" % [have, int(a["n"])]
		v.add_child(UI.label(d, 19, Color(UI.INK, 0.7), false, 0))
		var b: Button
		if st == "ready":
			b = UI.button("AL  +%d" % int(a["gold"]), UI.YELLOW, 24, 180)
			b.pressed.connect(func(): _claim(id, b))
			if first == null:
				first = b
		elif st == "claimed":
			b = UI.button("Alındı", UI.GREY, 22, 180)
			b.disabled = true
		else:
			b = UI.button("+%d" % int(a["gold"]), UI.CREAM, 22, 180)
			b.disabled = true
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	if first != null:
		first.call_deferred("grab_focus")


func _draw_medal(c: Control, st: String) -> void:
	var m := Vector2(30, 30)
	var col := Color(0.75, 0.75, 0.8)
	if st != "locked":
		col = Color(1.0, 0.8, 0.26)
	c.draw_colored_polygon(PackedVector2Array([m + Vector2(-14, -4), m + Vector2(-4, -4), m + Vector2(-10, 28), m + Vector2(-20, 24)]), UI.RED)
	c.draw_colored_polygon(PackedVector2Array([m + Vector2(4, -4), m + Vector2(14, -4), m + Vector2(20, 24), m + Vector2(10, 28)]), UI.BLUE)
	c.draw_circle(m + Vector2(0, -4), 22.0, UI.INK)
	c.draw_circle(m + Vector2(0, -4), 18.0, col)
	Cosmetics._star(c, m + Vector2(0, -4), 11.0, Color.WHITE if st != "locked" else Color(1, 1, 1, 0.6))


func _claim(id: String, b: Button) -> void:
	var g := Meta.claim_achievement(id)
	if g <= 0:
		return
	var at := b.get_global_rect().get_center()
	Sfx.play("unlock", -3.0)
	coin_burst(at, 16)
	float_text(at + Vector2(0, -40), "+%d" % g)
	_build()
