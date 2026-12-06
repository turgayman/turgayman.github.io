extends "res://scripts/overlay.gd"
## 7-day login calendar. Coming back on consecutive days climbs the week; day 7 adds a chest.

var _cards: Array = []
var _btn: Button
var _today := 1
var _claimed := false


func _ready() -> void:
	frame("GÜNLÜK ÖDÜL", UI.GREEN, Vector2(1100, 470))
	_today = Meta.daily_next_day()
	_claimed = not Meta.daily_ready()
	var sub := UI.label("Her gün gel, ödül büyüsün! Bir gün kaçırırsan 1. güne dönersin.", 22, Color(UI.INK, 0.7), false, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	for d in range(1, 8):
		var c := Control.new()
		c.custom_minimum_size = Vector2(138, 200)
		var day := d
		c.draw.connect(func(): _draw_day(c, day))
		row.add_child(c)
		_cards.append(c)
	_btn = UI.button("AL!" if not _claimed else "Yarın tekrar gel", UI.GREEN if not _claimed else UI.GREY, 36, 420)
	_btn.disabled = _claimed
	_btn.pressed.connect(_claim)
	var bc := CenterContainer.new()
	bc.add_child(_btn)
	body.add_child(bc)
	if not _claimed:
		_btn.call_deferred("grab_focus")


func _claim() -> void:
	var r := Meta.claim_daily()
	if r.is_empty():
		return
	_claimed = true
	Sfx.play("unlock", -2.0)
	Sfx.play("crystal", -6.0, 1.2)
	var card: Control = _cards[int(r["day"]) - 1]
	var at := card.get_global_rect().get_center()
	coin_burst(at, 20)
	float_text(at + Vector2(0, -60), "+%d" % int(r["gold"]))
	if bool(r["chest"]):
		float_text(at + Vector2(0, 20), "+1 SANDIK", UI.PURPLE, 32)
	_btn.text = "Harika!"
	_btn.disabled = false
	_btn.pressed.disconnect(_claim)
	_btn.pressed.connect(close)
	_btn.add_theme_stylebox_override("normal", UI.box(UI.BLUE))
	_btn.grab_focus()


func _process(dt: float) -> void:
	super._process(dt)
	for c in _cards:
		c.queue_redraw()


func _draw_day(c: Control, day: int) -> void:
	var s := c.size
	var done := day < _today or (day == _today and _claimed)
	var cur := day == _today and not _claimed
	var col := UI.CREAM.darkened(0.06)
	if done:
		col = UI.GREEN.lightened(0.45)
	elif cur:
		col = UI.YELLOW.lightened(0.3)
	var r := Rect2(Vector2(4, 4), s - Vector2(8, 14))
	if cur:
		var b := 1.0 + sin(t * 5.0) * 0.03
		r = Rect2(r.get_center() - r.size * 0.5 * b, r.size * b)
	UI.pill(c, r, col, 5.0)
	c.draw_string(Game.font_title, Vector2(0, 40), "%d. GÜN" % day, HORIZONTAL_ALIGNMENT_CENTER, s.x, 24, UI.INK)
	var mid := Vector2(s.x * 0.5, 104)
	if day == 7:
		Cosmetics.draw_chest(c, mid + Vector2(0, 28), 70.0, 0.0, 0.6 if cur else 0.0)
	else:
		var n := 1 + mini(day, 4) / 2
		for i in n:
			var o := Vector2((float(i) - float(n - 1) * 0.5) * 16.0, -float(i % 2) * 8.0)
			c.draw_texture_rect(Game.tex("tiles/hud_coin"), Rect2(mid + o - Vector2(26, 26), Vector2(52, 52)), false)
	var amt := "+%d" % Meta.daily_reward(day)
	c.draw_string(Game.font_title, Vector2(0, s.y - 26), amt, HORIZONTAL_ALIGNMENT_CENTER, s.x, 30, UI.INK)
	if done:
		var ck := Vector2(s.x - 30, 70)
		c.draw_circle(ck, 18.0, UI.INK)
		c.draw_circle(ck, 14.0, UI.GREEN)
		c.draw_polyline(PackedVector2Array([ck + Vector2(-7, 0), ck + Vector2(-2, 6), ck + Vector2(8, -6)]), Color.WHITE, 4.0, true)
