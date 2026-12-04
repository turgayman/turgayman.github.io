extends Node2D
## Short story cards: world cleared, and the ending with credits.

const UI = preload("res://scripts/ui.gd")
const Levels = preload("res://scripts/levels.gd")
const BackgroundScript = preload("res://scripts/background.gd")

var kind := "world_clear"
var world := 0
var _bg
var _t := 0.0
var _art: Control
var _btn: Button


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
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.anchor_top = 0.42
	ui.add_child(center)
	var pnl := UI.panel()
	center.add_child(pnl)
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
		_art.draw_circle(p, 56.0, Color(gw["gem_color"], 0.25))
		_art.draw_texture_rect(Game.tex("tiles/" + String(gw["gem"])), Rect2(p - Vector2(48, 48), Vector2(96, 96)), false)
	var bp := c + Vector2(0, 120.0 + absf(sin(_t * 4.0)) * -30.0)
	_art.draw_set_transform(bp, sin(_t * 4.0) * 0.1, Vector2(0.8, 0.8))
	_art.draw_texture(Game.tex("chars/character_green_jump" if sin(_t * 4.0) > 0.0 else "chars/character_green_front"), Vector2(-64, -126))
	_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
