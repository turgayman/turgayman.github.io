extends "res://scripts/overlay.gd"
## The shop: colours, hats, trails and death effects for gold. Pick an item to try it on the
## live preview, then buy or wear it.

const FxScript = preload("res://scripts/fx.gd")

var _tab := "skin"
var _sel := {}  # tab -> selected item id
var _tabs := {}
var _grid: GridContainer
var _cards: Array = []
var _preview: Control
var _fx: Node2D
var _name: Label
var _info: Label
var _action: Button
var _px := 0.0
var _pdir := 1.0
var _pdead := 0.0
var _pcycle := 0.0
var _hop := 0.0


func _ready() -> void:
	frame("MAĞAZA", UI.YELLOW, Vector2(1200, 650))
	for c in Catalog.CATS:
		_sel[c["id"]] = Meta.equipped(String(c["id"]))
	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 22)
	body.add_child(main)

	# left: live preview + buy / wear
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size.x = 360
	main.add_child(left)
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(360, 330)
	_preview.clip_contents = true
	_preview.draw.connect(_draw_preview)
	left.add_child(_preview)
	_fx = FxScript.new()
	_preview.add_child(_fx)
	_name = UI.label("", 32, UI.INK, true, 0)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_name)
	_info = UI.label("", 20, Color(UI.INK, 0.7), false, 0)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(360, 52)
	left.add_child(_info)
	_action = UI.button("TAK", UI.GREEN, 32, 360)
	_action.pressed.connect(_do_action)
	left.add_child(_action)

	# right: tabs + item grid
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	main.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	right.add_child(tabs)
	for c in Catalog.CATS:
		var id: String = c["id"]
		var b := UI.button(String(c["name"]), UI.CREAM, 28, 180)
		b.pressed.connect(func(): _set_tab(id))
		tabs.add_child(b)
		_tabs[id] = b
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(760, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(_grid)
	Meta.changed.connect(_refresh)
	_set_tab("skin")
	(_tabs["skin"] as Button).call_deferred("grab_focus")


func _set_tab(id: String) -> void:
	_tab = id
	for k in _tabs:
		var b: Button = _tabs[k]
		b.add_theme_stylebox_override("normal", UI.box(UI.YELLOW if k == id else UI.CREAM))
	for c in _cards:
		c.queue_free()
	_cards.clear()
	for it in Catalog.items_in(id):
		var b := Button.new()
		b.custom_minimum_size = Vector2(178, 146)
		b.focus_mode = Control.FOCUS_ALL
		var iid: String = it["id"]
		b.set_meta("id", iid)
		b.pressed.connect(func(): _pick(iid))
		b.focus_entered.connect(func(): Sfx.play("ui_move", -10.0))
		var art := Control.new()
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.draw.connect(func(): _draw_card(art, iid))
		b.add_child(art)
		_grid.add_child(b)
		_cards.append(b)
	_pcycle = 0.0
	_pdead = 0.0
	_fx.clear_all()
	_refresh()


func _pick(id: String) -> void:
	Sfx.play("ui_select", -6.0)
	_sel[_tab] = id
	if Meta.owns(id) and Meta.equipped(_tab) != id:
		Meta.equip(id)
		Sfx.play("unlock", -8.0, 1.4)
		_hop = 1.0
	_pcycle = 0.0
	_pdead = 0.0
	_refresh()


func _refresh() -> void:
	for b in _cards:
		var id: String = b.get_meta("id")
		var on: bool = _sel[_tab] == id
		var eq: bool = Meta.equipped(_tab) == id
		var col := UI.CREAM
		if eq:
			col = UI.GREEN.lightened(0.35)
		var sb := UI.box(col, 20, 5, 6)
		if on:
			sb.border_color = UI.YELLOW.darkened(0.25)
			sb.set_border_width_all(8)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", UI.box(col.lightened(0.3), 20, 5, 6))
		var fsb := sb.duplicate()
		fsb.border_color = Color.WHITE
		b.add_theme_stylebox_override("focus", fsb)
		b.add_theme_stylebox_override("pressed", UI.box(col.darkened(0.1), 20, 5, 2))
		(b.get_child(0) as Control).queue_redraw()
	var it := Catalog.item(String(_sel[_tab]))
	_name.text = String(it.get("name", ""))
	var id2: String = it.get("id", "")
	var price := int(it.get("price", 0))
	if Meta.equipped(_tab) == id2:
		_action.text = "TAKILI"
		_action.disabled = true
		_info.text = "Bunu giyiyorsun."
	elif Meta.owns(id2):
		_action.text = "TAK"
		_action.disabled = false
		_info.text = "Senin. Takmak için dokun."
	else:
		_action.text = "SATIN AL  %d" % price
		_action.disabled = Game.gold() < price
		var txt := "Fiyat: %d altın." % price
		if Game.gold() < price:
			txt = "%d altın daha lazım. Bölümlerde altın topla!" % (price - Game.gold())
		if it.has("stars"):
			txt += "  Ya da %d yıldızla bedava." % int(it["stars"])
		_info.text = txt
	_action.add_theme_stylebox_override("normal", UI.box(UI.YELLOW if not Meta.owns(id2) else UI.GREEN))


func _do_action() -> void:
	var id: String = _sel[_tab]
	if Meta.owns(id):
		Meta.equip(id)
		Sfx.play("unlock", -6.0, 1.3)
		_hop = 1.0
	elif Meta.buy(id):
		Sfx.play("unlock", -2.0)
		Sfx.play("crystal", -8.0, 1.4)
		var at := _action.get_global_rect().get_center()
		coin_burst(at, 16)
		float_text(at + Vector2(0, -50), "-%d" % int(Catalog.item(id)["price"]), UI.YELLOW)
		_hop = 1.0
		_pcycle = 0.0
		for i in 16:
			_fx.sparkle(Vector2(180, 200) + Vector2(randf_range(-70, 70), randf_range(-90, 40)), Color(1.0, 0.85, 0.3))
		_fx.ring(Vector2(180, 220), Color(1, 1, 1), 140.0)
	_refresh()


func _look(cat: String) -> String:
	return String(_sel[cat]) if _tab == cat else Meta.equipped(cat)


func _process(dt: float) -> void:
	super._process(dt)
	_hop = maxf(0.0, _hop - dt * 2.2)
	_pcycle += dt
	if _tab == "trail":
		_px += _pdir * 260.0 * dt
		if absf(_px) > 120.0:
			_pdir = -signf(_px)
			_px = clampf(_px, -120.0, 120.0)
		var tr := _look("trail")
		if int(_pcycle * 60.0) % 3 == 0 and tr != "trail_none":
			var at := Vector2(180 + _px, 250) + Vector2(randf_range(-10, 10), randf_range(-10, 10))
			match tr:
				"trail_bubbles":
					if randf() < 0.5:
						_fx.bubble(at)
				"trail_hearts":
					if randf() < 0.4:
						_fx.heart(at, Color(1.0, 0.45, 0.6))
				"trail_fire":
					_fx.flame(at + Vector2(0, 8))
				"trail_rainbow":
					_fx.sparkle(at, Color.from_hsv(fmod(t * 1.1, 1.0), 0.65, 1.0))
				_:
					_fx.sparkle(at, Color(1.0, 0.92, 0.45))
	else:
		_px = lerpf(_px, 0.0, 1.0 - exp(-dt * 8.0))
	if _tab == "death":
		if _pdead > 0.0:
			_pdead -= dt
			if _pdead <= 0.0:
				_pcycle = 0.0
				_fx.ring(Vector2(180, 250), Color(1, 1, 1, 0.9), 60.0)
		elif _pcycle > 1.2:
			_fx.death_effect(_look("death"), Vector2(180, 250), Vector2(0, -200))
			Sfx.play("splat", -10.0, 1.1)
			_pdead = 1.4
	else:
		_pdead = 0.0
	_preview.queue_redraw()
	for b in _cards:
		if _tab in ["trail", "death"]:
			(b.get_child(0) as Control).queue_redraw()


func _draw_preview() -> void:
	var s := _preview.size
	UI.pill(_preview, Rect2(Vector2(4, 4), s - Vector2(8, 14)), Color(0.78, 0.9, 1.0), 4.0)
	# little hill
	_preview.draw_rect(Rect2(14, 284, s.x - 28, 26), Color(0.45, 0.78, 0.4))
	_preview.draw_rect(Rect2(14, 280, s.x - 28, 6), Color(0.62, 0.9, 0.5))
	if _pdead > 0.0:
		return
	var y := 286.0 - sin(_hop * PI) * 60.0
	var fr := "idle"
	if _tab == "trail":
		fr = "walk_a" if int(t * 10.0) % 2 == 0 else "walk_b"
	elif _hop > 0.0:
		fr = "jump"
	var face := _pdir if _tab == "trail" else 1.0
	Cosmetics.draw_blip(_preview, Vector2(180 + _px, y), _look("skin"), _look("hat"), fr, 1.35, face, t)


func _draw_card(art: Control, id: String) -> void:
	var s := art.size
	var it := Catalog.item(id)
	var c := Vector2(s.x * 0.5, 58)
	match _tab:
		"skin":
			Cosmetics.draw_blip(art, Vector2(c.x, 99), id, "hat_none", "front", 0.85)
		"hat":
			if id == "hat_none":
				Cosmetics.draw_icon(art, id, c, 70.0)
			else:
				Cosmetics.draw_blip(art, Vector2(c.x, 99), "green", id, "front", 0.64, 1.0, t)
		_:
			Cosmetics.draw_icon(art, id, c + Vector2(0, -2), 80.0, t)
	var nm := String(it.get("name", ""))
	art.draw_string(Game.font_ui, Vector2(0, s.y - 30), nm, HORIZONTAL_ALIGNMENT_CENTER, s.x, 19, UI.INK)
	var line := ""
	var col := UI.INK
	if Meta.equipped(_tab) == id:
		line = "TAKILI"
		col = UI.GREEN.darkened(0.35)
	elif Meta.owns(id):
		line = "Senin"
		col = UI.BLUE.darkened(0.2)
	else:
		line = "%d" % int(it["price"])
		col = UI.INK if Game.gold() >= int(it["price"]) else UI.RED
		var w := Game.font_title.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		art.draw_texture_rect(Game.tex("tiles/hud_coin"), Rect2(s.x * 0.5 - (w + 28) * 0.5, s.y - 28, 24, 24), false)
		art.draw_string(Game.font_title, Vector2(s.x * 0.5 - (w + 28) * 0.5 + 28, s.y - 8), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
		return
	art.draw_string(Game.font_title, Vector2(0, s.y - 8), line, HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, col)
