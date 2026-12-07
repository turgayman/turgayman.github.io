extends "res://scripts/overlay.gd"
## "New costume!" card that pops up when stars unlock an item: spinning rays, the item on
## Blip, confetti, and a button to wear it right away.

const FxScript = preload("res://scripts/fx.gd")

var item_id := ""
var _art: Control
var _fx: Node2D
var _cat := "skin"


func _ready() -> void:
	var it := Catalog.item(item_id)
	_cat = String(it.get("cat", "skin"))
	frame("YENİ KOSTÜM!", UI.PURPLE, Vector2(640, 540), false)
	_art = Control.new()
	_art.custom_minimum_size = Vector2(600, 290)
	_art.clip_contents = true
	_art.draw.connect(_draw_art)
	body.add_child(_art)
	_fx = FxScript.new()
	_fx.z_index = 0
	_art.add_child(_fx)
	var nm := UI.label(String(it.get("name", "")), 40, UI.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(nm)
	var info := UI.label("%d yıldız topladın, bu artık senin!" % int(it.get("stars", 0)), 22, Color(UI.INK, 0.7), false, 0)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var wear := UI.button("HEMEN TAK", UI.GREEN, 30, 260)
	wear.pressed.connect(_wear)
	row.add_child(wear)
	var later := UI.button("Sonra", UI.CREAM, 30, 180)
	later.pressed.connect(close)
	row.add_child(later)
	wear.call_deferred("grab_focus")
	Sfx.play("unlock", -2.0)
	Sfx.play("crystal", -6.0, 1.3)
	Game.vibrate(80, 0.6)
	_burst.call_deferred()


func _burst() -> void:
	var c := Vector2(300, 150)
	_fx.confetti(c, 60, -PI, 0.0, 300.0, 800.0)
	_fx.ring(c, Color(1, 1, 1), 200.0)
	for i in 14:
		_fx.sparkle(c + Vector2(randf_range(-90, 90), randf_range(-80, 60)), Color(1.0, 0.85, 0.4))


func _wear() -> void:
	Meta.equip(item_id)
	Sfx.play("ui_select", -4.0)
	close()


func _process(dt: float) -> void:
	super._process(dt)
	if _art != null:
		_art.queue_redraw()


func _draw_art() -> void:
	var s := _art.size
	var c := Vector2(s.x * 0.5, s.y * 0.52)
	for i in 12:
		var a := t * 0.5 + float(i) * TAU / 12.0
		_art.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - 0.12), sin(a - 0.12)) * 420.0,
			c + Vector2(cos(a + 0.12), sin(a + 0.12)) * 420.0]), Color(UI.PURPLE, 0.13))
	_art.draw_circle(c, 110.0 + sin(t * 3.0) * 6.0, Color(1.0, 0.95, 0.7, 0.55))
	var hop := absf(sin(t * 3.0)) * 18.0
	match _cat:
		"skin":
			Cosmetics.draw_blip(_art, c + Vector2(0, 95 - hop), item_id, Meta.equipped("hat"), "front", 1.5, 1.0, t)
		"hat":
			Cosmetics.draw_blip(_art, c + Vector2(0, 95 - hop), Meta.equipped("skin"), item_id, "front", 1.5, 1.0, t)
		_:
			Cosmetics.draw_icon(_art, item_id, c - Vector2(0, hop * 0.5), 150.0, t)
