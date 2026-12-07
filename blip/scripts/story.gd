extends Node2D
## Short story cards: world cleared, and the ending with credits.

const UI = preload("res://scripts/ui.gd")
const Levels = preload("res://scripts/levels.gd")
const BackgroundScript = preload("res://scripts/background.gd")
const FxScript = preload("res://scripts/fx.gd")

var kind := "world_clear"
var world := 0
var _bg
var _t := 0.0
var _art: Control
var _btn: Button
var _fx: Node2D
var _panel: Control
var _landed := false
var _rain_t := 0.0
const DROP := 1.0  # the crystal falls in, then the card shows up


func _ready() -> void:
	var wd: Dictionary = Levels.WORLDS[world]
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	_bg = BackgroundScript.new()
	_bg.scene = wd["bg"]
	_bg.ground = wd["ground"]
	_bg.tint = wd["tint"]
	_bg.snow = wd["terrain"] == "snow"
	bl.add_child(_bg)
	var ui := CanvasLayer.new()
	add_child(ui)
	_art = Control.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	ui.add_child(_art)
	_fx = FxScript.new()
	ui.add_child(_fx)
	_fx.z_index = 0  # under the card
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.anchor_top = 0.42
	ui.add_child(center)
	var pnl := UI.panel()
	center.add_child(pnl)
	_panel = center
	center.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(DROP + 0.25)
	tw.tween_property(center, "modulate:a", 1.0, 0.3)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pnl.add_child(v)
	var title: String
	var body: String
	if kind == "ending":
		title = "EVE DÖNÜŞ!"
		body = "Blip bütün kristalleri topladı ve gemisi yeniden çalışıyor.\nToplam ölüm: %d   ·   Yıldız: %d\n\nGrafik: Kenney (kenney.nl) · Müzik ve efektler: Juhani Junkala\nYazı tipleri: Lilita One, Fredoka (OFL)\nTeşekkürler, oynadığın için!" % [Game.total_deaths(), Game.total_stars()]
		Sfx.music("title")
	else:
		title = "%s TAMAMLANDI!" % String(wd["name"])
		var nxt: Dictionary = Levels.WORLDS[mini(world + 1, Levels.WORLDS.size() - 1)]
		body = "Bu dünyanın tüm kristalleri senin.\nYıldız: %d   ·   Toplam ölüm: %d\n\nSıradaki dünya: %s" % [Game.world_stars(world), Game.total_deaths(), String(nxt["name"])]
	Sfx.play("world_clear", -2.0)
	Game.vibrate(200, 0.6)
	var tl := UI.label(title, 50, UI.YELLOW)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var bd := UI.label(body, 26, UI.INK, false, 0)
	bd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(bd)
	_btn = UI.button("Devam »", UI.GREEN, 34, 300)
	_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_btn.pressed.connect(_continue)
	v.add_child(_btn)
	_btn.call_deferred("grab_focus")


func _continue() -> void:
	if kind == "ending":
		Game.main.show_title()
	else:
		Game.main.show_select(mini(world + 1, Levels.WORLDS.size() - 1))


func _process(dt: float) -> void:
	_t += dt
	var vs := _art.size
	var c := Vector2(vs.x * 0.5, vs.y * 0.2)
	if not _landed and _t >= DROP:
		_landed = true
		Sfx.play("crystal", 0.0)
		Sfx.play("star", -6.0, 1.2)
		Game.vibrate(120, 0.8)
		var gc: Color = Levels.WORLDS[world]["gem_color"]
		_fx.ring(c, Color(1, 1, 1), 260.0)
		_fx.ring(c, gc, 180.0)
		_fx.confetti(c, 70, -PI, 0.0, 400.0, 1100.0)
		_fx.confetti(Vector2(0, vs.y), 40, -PI * 0.42, -PI * 0.2, 900.0, 1500.0)
		_fx.confetti(Vector2(vs.x, vs.y), 40, -PI * 0.8, -PI * 0.58, 900.0, 1500.0)
		for i in 20:
			_fx.sparkle(c + Vector2(randf_range(-90, 90), randf_range(-90, 90)), gc)
	if _landed:
		_rain_t -= dt
		if _rain_t <= 0.0:
			_rain_t = 0.12
			var wi := world if kind != "ending" else randi() % Levels.WORLDS.size()
			_fx.crystal(Vector2(randf_range(20.0, vs.x - 20.0), -30.0), Vector2(randf_range(-30, 30), 60), Levels.WORLDS[wi]["gem_color"], 3.0)
	_bg.cam = Vector2(_t * 50.0, 360.0)
	_art.queue_redraw()


func _draw_art() -> void:
	var vs := _art.size
	var c := Vector2(vs.x * 0.5, vs.y * 0.2)
	var wd: Dictionary = Levels.WORLDS[world]
	for i in 8:
		var a := _t * 0.6 + float(i) * TAU / 8.0
		_art.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - 0.1), sin(a - 0.1)) * 400.0,
			c + Vector2(cos(a + 0.1), sin(a + 0.1)) * 400.0]), Color(1, 1, 1, 0.12))
	var n := Levels.WORLDS.size() if kind == "ending" else 1
	for i in n:
		var gw: Dictionary = Levels.WORLDS[i] if kind == "ending" else wd
		var off := (float(i) - float(n - 1) * 0.5) * 110.0
		var p := c + Vector2(off, sin(_t * 2.5 + float(i)) * 10.0)
		if _t < DROP:
			var k := _t / DROP
			p.y = lerpf(-80.0, c.y, k * k)  # falls in, faster and faster
		elif _t < DROP + 0.3:
			p.y = c.y - sin((_t - DROP) / 0.3 * PI) * 30.0  # little bounce
		_art.draw_circle(p, 56.0, Color(gw["gem_color"], 0.25))
		_art.draw_texture_rect(Game.tex("tiles/" + String(gw["gem"])), Rect2(p - Vector2(48, 48), Vector2(96, 96)), false)
	var bp := c + Vector2(0, 120.0 + absf(sin(_t * 4.0)) * -30.0)
	_art.draw_set_transform(bp, sin(_t * 4.0) * 0.1, Vector2(0.8, 0.8))
	_art.draw_texture(Game.tex("chars/character_%s_%s" % [Game.skin(), "jump" if sin(_t * 4.0) > 0.0 else "front"]), Vector2(-64, -126))
	_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
