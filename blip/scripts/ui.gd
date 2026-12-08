extends RefCounted
## Shared look for menus and HUD: chunky rounded buttons with a dark outline and drop shadow,
## outlined labels, panels. Matches the outlined cartoon style of the art.

const INK := Color(0.16, 0.16, 0.23)
const CREAM := Color(1.0, 0.98, 0.93)
const GREEN := Color(0.33, 0.82, 0.55)
const YELLOW := Color(1.0, 0.8, 0.26)
const BLUE := Color(0.36, 0.66, 0.96)
const RED := Color(0.95, 0.38, 0.36)
const PURPLE := Color(0.62, 0.48, 0.92)
const ORANGE := Color(1.0, 0.6, 0.25)
const GREY := Color(0.72, 0.74, 0.8)


static func box(col: Color, radius: int = 22, border: int = 5, shadow: int = 7) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = INK
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(INK, 0.9)
	s.shadow_size = 0
	s.shadow_offset = Vector2(0, shadow)
	if shadow > 0:
		s.shadow_size = 1
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 10
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s


static func button(text: String, col: Color = CREAM, size: int = 36, min_w: float = 280.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(min_w, size * 1.9)
	b.add_theme_font_override("font", Game.font_title)
	b.add_theme_font_size_override("font_size", size)
	var light := col.lerp(Color.WHITE, 0.25)
	var dark := col.darkened(0.12)
	b.add_theme_stylebox_override("normal", box(col))
	b.add_theme_stylebox_override("hover", box(light))
	var pressed := box(dark, 22, 5, 2)
	pressed.content_margin_top = 15
	pressed.content_margin_bottom = 7
	b.add_theme_stylebox_override("pressed", pressed)
	var focus := box(light)
	focus.border_color = Color(1, 1, 1)
	focus.set_border_width_all(6)
	focus.shadow_color = INK
	b.add_theme_stylebox_override("focus", focus)
	var dis := box(GREY.darkened(0.2))
	b.add_theme_stylebox_override("disabled", dis)
	var txt := INK if col.get_luminance() > 0.55 else Color.WHITE
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, txt)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.5))
	b.focus_entered.connect(func(): Sfx.play("ui_move", -8.0))
	b.pressed.connect(func(): Sfx.play("ui_select", -4.0))
	b.pivot_offset = b.custom_minimum_size * 0.5
	return b


static func label(text: String, size: int = 32, col: Color = Color.WHITE, title: bool = true, outline: int = -1) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Game.font_title if title else Game.font_ui)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	var o := outline if outline >= 0 else maxi(4, int(size / 5.0))
	if o > 0:
		l.add_theme_constant_override("outline_size", o)
		l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("shadow_offset_y", maxi(2, int(size / 12.0)))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_color_override("font_shadow_color", Color(INK, 0.6) if o > 0 else Color(0, 0, 0, 0))
	return l


static func panel(col: Color = CREAM) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(col, 28, 6, 10)
	s.content_margin_left = 36
	s.content_margin_right = 36
	s.content_margin_top = 26
	s.content_margin_bottom = 30
	p.add_theme_stylebox_override("panel", s)
	return p


## Draws outlined text on any CanvasItem (used by custom-drawn HUD parts).
static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: int = 0, width: float = -1.0, font: Font = null) -> void:
	var f: Font = font if font != null else Game.font_title
	var al: HorizontalAlignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][align]
	ci.draw_string_outline(f, pos + Vector2(0, maxf(2.0, size / 12.0)), s, al, width, size, maxi(4, int(size / 5.0)), Color(INK, 0.6))
	ci.draw_string_outline(f, pos, s, al, width, size, maxi(4, int(size / 5.0)), INK)
	ci.draw_string(f, pos, s, al, width, size, col)


## Rounded capsule with outline drawn on a CanvasItem.
static func pill(ci: CanvasItem, r: Rect2, col: Color, shadow: float = 5.0) -> void:
	var rad := minf(r.size.y * 0.5, 26.0)
	_rrect(ci, Rect2(r.position + Vector2(0, shadow), r.size), rad, Color(INK, 0.9))
	_rrect(ci, r, rad, INK)
	_rrect(ci, r.grow(-4.0), rad - 4.0, col)


static func _rrect(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	rad = clampf(rad, 0.0, minf(r.size.x, r.size.y) * 0.5)
	ci.draw_rect(Rect2(r.position + Vector2(rad, 0), Vector2(r.size.x - rad * 2.0, r.size.y)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, rad), Vector2(r.size.x, r.size.y - rad * 2.0)), col)
	for c in [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad),
			Vector2(r.position.x + rad, r.end.y - rad), r.end - Vector2(rad, rad)]:
		ci.draw_circle(c, rad, col)


## "+120" with a real gold coin in front of it, for rewards.
static func coin_amount(n: int, size: int = 40, plus: bool = true) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", int(size * 0.2))
	var ic := TextureRect.new()
	ic.texture = Game.tex("coin/coin_gold")
	ic.custom_minimum_size = Vector2(size * 1.15, size * 1.15)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(ic)
	h.add_child(label(("+%d" if plus else "%d") % n, size, YELLOW))
	return h
