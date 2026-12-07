extends CanvasLayer
## Level clear card: time against par with a rank, deaths, the bonus star, records, and
## Next / Retry / Levels buttons. The replay of all attempts plays behind it.

const UI = preload("res://scripts/ui.gd")
const UnlockScript = preload("res://scripts/unlock.gd")

var level
var info: Dictionary
var _t := 0.0
var _card: Control
var _rank_lbl: Label
var _next_btn: Button
var _deco: Control


func _ready() -> void:
	layer = 20
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(UI.INK, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var pnl := UI.panel()
	center.add_child(pnl)
	_card = pnl
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	pnl.add_child(v)

	var title := UI.label("KRİSTAL ALINDI!", 54, UI.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UI.label("%s  ·  %s" % [level.level_id, String(level.data.get("name", ""))], 28, UI.INK, true, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 4)
	row.add_child(stats)
	var t: float = info["time"]
	var par: float = info["par"]
	var res: Dictionary = info["res"]
	_stat(stats, "Süre", Game.fmt_time(t), "  YENİ REKOR!" if res.get("best_time", false) and not res.get("first", false) else "")
	_stat(stats, "En iyi", Game.fmt_time(float(info["best"])), "")
	_stat(stats, "Hedef (S)", Game.fmt_time(par), "")
	_stat(stats, "Ölüm", str(info["deaths"]), "")
	if info["has_star"]:
		_stat(stats, "Yıldız", "ALINDI!" if info["star"] else "—", "")

	var rk := Game.rank(t, par)
	var rank_box := PanelContainer.new()
	var rcol: Color = {"S": UI.YELLOW, "A": UI.GREEN, "B": UI.BLUE, "C": UI.GREY}[rk]
	var sb := UI.box(rcol, 90, 6, 8)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 4
	sb.content_margin_bottom = 8
	rank_box.add_theme_stylebox_override("panel", sb)
	rank_box.custom_minimum_size = Vector2(150, 150)
	_rank_lbl = UI.label(rk, 110, Color.WHITE)
	_rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank_box.add_child(_rank_lbl)
	var rv := VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_child(rank_box)
	var rl := UI.label("DERECE", 24, UI.INK, true, 0)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rl)
	row.add_child(rv)
	rank_box.pivot_offset = Vector2(75, 75)
	rank_box.scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(rank_box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Sfx.play("star" if rk == "S" else "tick", -4.0, 0.8 if rk != "S" else 1.0))

	# gold: the breakdown, then the total counting up with a coin jingle
	var gd: Dictionary = res.get("gold", {})
	if int(gd.get("total", 0)) > 0:
		var parts := PackedStringArray()
		for l in gd["lines"]:
			parts.append("%s +%d" % [String(l[0]), int(l[1])])
		var gl := UI.label("  ·  ".join(parts), 20, Color(UI.INK, 0.7), false, 0)
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(gl)
		var gh := HBoxContainer.new()
		gh.alignment = BoxContainer.ALIGNMENT_CENTER
		gh.add_theme_constant_override("separation", 10)
		var gi := TextureRect.new()
		gi.texture = Game.tex("tiles/hud_coin")
		gi.custom_minimum_size = Vector2(48, 48)
		gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gh.add_child(gi)
		var gv := UI.label("+0", 40, UI.YELLOW)
		gh.add_child(gv)
		var gt := UI.label("   Toplam: %d" % (Game.gold() - int(gd["total"])), 24, Color(UI.INK, 0.75), true, 0)
		gh.add_child(gt)
		v.add_child(gh)
		var total := int(gd["total"])
		var before := Game.gold() - total
		var tw4 := create_tween()
		tw4.tween_interval(0.6)
		tw4.tween_method(func(x: float):
			var n := int(round(x))
			if n != int(gv.get_meta("n", -1)):
				gv.set_meta("n", n)
				gv.text = "+%d" % n
				gt.text = "   Toplam: %d" % (before + n)
				if n % 3 == 0:
					Sfx.play("tick", -12.0, 1.4 + 0.4 * x / maxf(1.0, float(total))), 0.0, float(total), clampf(float(total) * 0.025, 0.6, 1.6))

	var unl: Array = res.get("unlocks", [])
	if not unl.is_empty():
		var ul := UI.label("YENİ: %s!  (Ana menü › Mağaza)" % ", ".join(PackedStringArray(unl)), 24, UI.PURPLE, true, 0)
		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ul)
		var tw3 := create_tween()
		tw3.tween_interval(0.8)
		tw3.tween_callback(func(): Sfx.play("unlock", -3.0))
		# then a big "new costume" card for each one
		var ids: Array = res.get("unlock_ids", [])
		if not ids.is_empty():
			tw3.tween_interval(1.4)
			tw3.tween_callback(func(): _show_unlock(ids, 0))
	if bool(res.get("chest", false)):
		var cl := UI.label("HAZİNE SANDIĞI KAZANDIN!  (Ana menü › Sandık)", 24, UI.PURPLE, true, 0)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cl)
		cl.pivot_offset = Vector2(300, 14)
		cl.scale = Vector2(0.01, 0.01)
		var tw5 := create_tween()
		tw5.tween_interval(1.2)
		tw5.tween_callback(func(): Sfx.play("unlock", -2.0, 0.9))
		tw5.tween_property(cl, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var att := UI.label("Tüm %d deneme aynı anda oynatılıyor" % int(info["attempts"]), 20, Color(UI.INK, 0.65), false, 0)
	att.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(att)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(btns)
	var menu_b := UI.button("Bölümler", UI.BLUE, 30, 190)
	var retry_b := UI.button("Tekrar", UI.YELLOW, 30, 170)
	var nxt: Vector2i = level.next_level()
	_next_btn = UI.button("Devam »" if nxt.x >= 0 else "Final!", UI.GREEN, 34, 210)
	btns.add_child(menu_b)
	btns.add_child(retry_b)
	btns.add_child(_next_btn)
	menu_b.pressed.connect(func(): Game.main.show_select(level.world_index))
	retry_b.pressed.connect(func(): Game.main.play_level(level.world_index, level.level_index))
	_next_btn.pressed.connect(_next)
	_next_btn.call_deferred("grab_focus")

	pnl.pivot_offset = Vector2(300, 250)
	pnl.modulate.a = 0.0
	pnl.position.y += 40
	var tw2 := create_tween()
	tw2.tween_property(pnl, "modulate:a", 1.0, 0.25)


func _stat(parent: Control, k: String, val: String, extra: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var a := UI.label(k, 26, Color(UI.INK, 0.7), false, 0)
	a.custom_minimum_size.x = 140
	h.add_child(a)
	var b := UI.label(val, 32, UI.INK, true, 0)
	h.add_child(b)
	if extra != "":
		var c := UI.label(extra, 22, UI.RED, true, 0)
		h.add_child(c)
	parent.add_child(h)


func _show_unlock(ids: Array, i: int) -> void:
	if i >= ids.size() or not is_inside_tree():
		_next_btn.call_deferred("grab_focus")
		return
	var u = UnlockScript.new()
	u.item_id = String(ids[i])
	u.closed.connect(func(): _show_unlock(ids, i + 1))
	add_child(u)


func _next() -> void:
	var nxt: Vector2i = level.next_level()
	if nxt.x < 0:
		Game.main.show_ending()
	elif nxt.x != level.world_index:
		Game.main.show_world_clear(level.world_index)
	else:
		Game.main.play_level(nxt.x, nxt.y)


func _process(dt: float) -> void:
	_t += dt
	if Input.is_action_just_pressed("restart"):
		Game.main.play_level(level.world_index, level.level_index)
