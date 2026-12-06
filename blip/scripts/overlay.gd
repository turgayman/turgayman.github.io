extends CanvasLayer
## Base for the menu pop-ups (shop, daily reward, missions, badges, chest, wheel, ship):
## dimmed backdrop, a cream card with a title, the player's gold, and a close button.

const UI = preload("res://scripts/ui.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Cosmetics = preload("res://scripts/cosmetics.gd")

signal closed

var card: PanelContainer
var body: VBoxContainer
var dim: ColorRect
var _gold_label: Label
var _closing := false
var t := 0.0


## Builds the frame and returns the box the screen fills in.
func frame(title: String, col: Color, min_size: Vector2 = Vector2.ZERO, with_gold: bool = true) -> VBoxContainer:
	layer = 40
	dim = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(UI.INK, 0.55)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	card = UI.panel()
	card.custom_minimum_size = min_size
	center.add_child(card)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	card.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	body.add_child(head)
	var tl := UI.label(title, 44, col)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	if with_gold:
		head.add_child(gold_pill())
	var x := UI.button("X", UI.RED, 28, 64)
	x.pressed.connect(close)
	head.add_child(x)
	# pop in
	card.pivot_offset = min_size * 0.5
	card.scale = Vector2(0.85, 0.85)
	card.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.15)
	return body


## Coin icon + the player's gold, kept up to date.
func gold_pill() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var gi := TextureRect.new()
	gi.texture = Game.tex("tiles/hud_coin")
	gi.custom_minimum_size = Vector2(44, 44)
	gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(gi)
	_gold_label = UI.label(str(Game.gold()), 34, UI.YELLOW)
	_gold_label.custom_minimum_size.x = 90
	h.add_child(_gold_label)
	Meta.changed.connect(_on_meta)
	return h


func _on_meta() -> void:
	if _gold_label != null and is_instance_valid(_gold_label):
		_gold_label.text = str(Game.gold())


## A label that pops in, floats up and fades (e.g. "+150").
func float_text(at: Vector2, s: String, col: Color = UI.YELLOW, size: int = 44) -> void:
	var l := UI.label(s, size, col)
	l.position = at - Vector2(100, 30)
	l.size = Vector2(200, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.z_index = 10
	add_child(l)
	l.pivot_offset = Vector2(100, 30)
	l.scale = Vector2(0.3, 0.3)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.3)
	tw.tween_callback(l.queue_free)


## A burst of coins flying out of `at`.
func coin_burst(at: Vector2, n: int = 14) -> void:
	var tx := Game.tex("tiles/hud_coin")
	for i in n:
		var c := TextureRect.new()
		c.texture = tx
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.size = Vector2(34, 34)
		c.position = at - Vector2(17, 17)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.z_index = 9
		add_child(c)
		var a := randf() * TAU
		var to := at + Vector2(cos(a), sin(a) * 0.7) * randf_range(80, 220) - Vector2(17, 17)
		var tw := create_tween()
		tw.tween_property(c, "position", to, randf_range(0.35, 0.55)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 0.3).set_delay(0.35)
		tw.tween_callback(c.queue_free)


func close() -> void:
	if _closing:
		return
	_closing = true
	Game.flush()
	closed.emit()
	queue_free()


func _process(dt: float) -> void:
	t += dt
	if Input.is_action_just_pressed("back"):
		close()
