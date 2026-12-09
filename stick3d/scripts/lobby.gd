extends Node
## Two-player lobby: fight the computer, open a room on this Wi-Fi, or find (or type in) a room
## another phone opened. Once both phones are linked the host picks the game: a duel (START),
## or side by side through a chapter or the endless waves (COOP). The guest follows.

const MenuScript = preload("res://scripts/ui_menu.gd")
const StageData = preload("res://scripts/stage_data.gd")

var _menu
var _state := "menu"  # menu, hosting, searching, typing, joining, pick, chapter, online, quick, code_host, code_typing
var _code := ""
var _coop_mode := "story"
var _chapters: Array = []  # stage indices offered in the chapter list
var _t := 0.0
var _status := ""
var _ip_edit: LineEdit
var _room_ips: Array = []
var _bg: ColorRect
var _root: Control


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_root.draw.connect(_draw_ui)
	_bg = ColorRect.new()
	_bg.color = Color(0.05, 0.06, 0.08)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_root)
	_menu = MenuScript.new()
	_root.add_child(_menu)
	_menu.anchor_left = 0.5
	_menu.anchor_right = 0.5
	_menu.anchor_top = 0.45
	_menu.anchor_bottom = 0.45
	_menu.chosen.connect(_on_pick)
	_menu.back.connect(_back)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "192.168.1.20"
	_ip_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ip_edit.add_theme_font_override("font", Game.font_ui)
	_ip_edit.add_theme_font_size_override("font_size", 34)
	_ip_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	_ip_edit.visible = false
	_root.add_child(_ip_edit)
	_ip_edit.text_submitted.connect(func(_s: String) -> void:
		if _state == "code_typing":
			_join_code(_ip_edit.text)
		else:
			_join(_ip_edit.text.strip_edges()))
	Net.joined.connect(_on_joined)
	Net.left.connect(_on_left)
	Net.got.connect(_on_msg)
	Net.room_code.connect(_on_room_code)
	Sfx.music("forest")
	_show_menu()


func _exit_tree() -> void:
	Net.joined.disconnect(_on_joined)
	Net.left.disconnect(_on_left)
	Net.got.disconnect(_on_msg)
	Net.room_code.disconnect(_on_room_code)


func _show_menu() -> void:
	_state = "menu"
	_status = ""
	_ip_edit.visible = false
	_menu.set_items(["BİLGİSAYARA KARŞI", "ODA KUR (Wi-Fi)", "ODAYA KATIL (Wi-Fi)", "ÇEVRİMİÇİ", "GERİ"], 0)


func _on_pick(i: int) -> void:
	var items: Array = _menu.items
	var it := String(items[i])
	match _state:
		"menu":
			match i:
				0:
					Game.main.start_duel({"mode": "bot", "arena": randi() % 2, "seed": randi()})
				1:
					_host()
				2:
					_search()
				3:
					_show_online()
				4:
					_back()
		"online":
			match i:
				0:
					_online_go(Net.online_quick(), "quick")
				1:
					_online_go(Net.online_host(), "code_host")
				2:
					_state = "code_typing"
					_ip_edit.text = ""
					_ip_edit.placeholder_text = "ABCD"
					_ip_edit.max_length = 4
					_ip_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
					_ip_edit.visible = true
					_ip_edit.grab_focus()
					_menu.set_items(["BAĞLAN", "VAZGEÇ"], 0)
				_:
					_show_menu()
		"quick", "code_host":
			_cancel()
		"code_typing":
			if i == 0:
				_join_code(_ip_edit.text)
			else:
				_ip_edit.visible = false
				_show_online()
		"hosting", "joining":
			_cancel()
		"pick":
			match i:
				0:
					_start_duel()
				1, 2:
					_coop_mode = "story" if i == 1 else "survival"
					_show_chapters()
				_:
					Net.send([Net.BYE])
					_cancel()
		"chapter":
			if i < _chapters.size():
				_start_coop(int(_chapters[i]))
			else:
				_show_pick()
		"searching":
			if i < _room_ips.size():
				_join(String(_room_ips[i]))
			elif it == "IP YAZ":
				_state = "typing"
				_ip_edit.placeholder_text = "192.168.1.20"
				_ip_edit.max_length = 0
				_ip_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
				_ip_edit.visible = true
				_ip_edit.grab_focus()
				_menu.set_items(["BAĞLAN", "VAZGEÇ"], 0)
			else:
				_cancel()
		"typing":
			if i == 0:
				_join(_ip_edit.text.strip_edges())
			else:
				_ip_edit.visible = false
				_search()


func _back() -> void:
	if _state == "online" or _state == "code_typing":
		_ip_edit.visible = false
		_show_menu()
		return
	if _state == "chapter":
		_show_pick()
		return
	if _state == "pick":
		Net.send([Net.BYE])
	if _state != "menu":
		_cancel()
		return
	Net.stop()
	Game.main.show_title()


func _cancel() -> void:
	Net.stop()
	_show_menu()


func _host() -> void:
	var err := Net.host()
	if err != OK:
		_status = "Oda açılamadı (%d)" % err
		return
	_state = "hosting"
	_menu.set_items(["VAZGEÇ"], 0)


func _search() -> void:
	var err := Net.search()
	_state = "searching"
	if err != OK:
		_status = "Odalar dinlenemiyor; adresi yazarak bağlan"
	_refresh_rooms()


func _refresh_rooms() -> void:
	_room_ips = Net.rooms.keys()
	var l: Array = []
	for ip in _room_ips:
		var r: Dictionary = Net.rooms[ip]
		l.append("%s%s" % [r["name"], "  (dolu)" if bool(r["busy"]) else ""])
	l.append("IP YAZ")
	l.append("VAZGEÇ")
	var keep: int = _menu.sel
	if l.size() != _menu.items.size():
		_menu.set_items(l, mini(keep, l.size() - 1))
	else:
		_menu.items = l


func _join(ip: String) -> void:
	if ip == "" or ip.count(".") != 3:
		_status = "Adres şöyle olmalı: 192.168.1.20"
		return
	var err := Net.join(ip)
	if err != OK:
		_status = "Bağlanılamadı (%d)" % err
		return
	_state = "joining"
	_ip_edit.visible = false
	_status = "%s adresine bağlanılıyor…" % ip
	_menu.set_items(["VAZGEÇ"], 0)


func _on_joined() -> void:
	if Net.role == "host":
		_status = "Rakip bağlandı"
	else:
		_status = "Bağlandı, oda sahibi oyunu seçiyor…"


func _on_left(reason: String) -> void:
	_show_menu()
	match reason:
		"timeout":
			_status = "Bağlantı kurulamadı: aynı Wi-Fi'da mısınız?"
		"server":
			_status = "Sunucuya ulaşılamadı: internet bağlantını kontrol et"
		"err_no_room":
			_status = "Bu kodla açık bir oda yok"
		"err_full":
			_status = "Bu oda dolu"
		"err_version":
			_status = "Oyun sürümün eski: güncelleyip tekrar dene"
		_:
			_status = "Bağlantı koptu"


func _on_msg(msg: Array) -> void:
	match int(msg[0]):
		Net.HELLO:
			if Net.role != "host":
				return
			if int(msg[1]) != Net.VERSION:
				Net.send([Net.REJECT, "version"])
				_status = "Rakibin oyun sürümü farklı"
				return
			Net.remote_look = msg[2]
			_show_pick()
		Net.START:
			if Net.role != "client":
				return
			var hl: Dictionary = msg[5]
			Game.main.start_duel({"mode": "net", "host": false, "seed": int(msg[2]), "delay": int(msg[3]),
				"arena": int(msg[4]), "epoch": int(msg[1]), "look": [hl, Net.remote_look_mine()]})
		Net.COOP:
			if Net.role != "client":
				return
			Game.main.start_coop(Net.coop_opts(msg, false))
		Net.REJECT:
			Net.stop()
			_show_menu()
			_status = "Oyun sürümleri farklı: ikisini de güncelleyin"


## Host: the guest is in, choose what to play.
func _show_pick() -> void:
	_state = "pick"
	_status = "%s bağlandı" % String(Net.remote_look.get("name", "Rakip"))
	_menu.set_items(["DÜELLO", "BİRLİKTE HİKÂYE", "BİRLİKTE HAYATTA KALMA", "ODAYI KAPAT"], 0)


func _show_chapters() -> void:
	_state = "chapter"
	_chapters = []
	var l: Array = []
	for i in StageData.STAGES.size():
		if Game.stage_unlocked(i):
			_chapters.append(i)
			l.append("%s  %s" % [String(StageData.STAGES[i]["num"]), String(StageData.STAGES[i]["name"])])
	l.append("GERİ")
	_menu.set_items(l, maxi(0, _chapters.size() - 1))


func _start_duel() -> void:
	var sd := randi()
	var ar := randi() % 2
	var dl := Net.suggest_delay()
	Net.send([Net.START, 1, sd, dl, ar, Net.remote_look_mine()])
	Game.main.start_duel({"mode": "net", "host": true, "seed": sd, "delay": dl, "arena": ar,
		"epoch": 1, "look": [Net.remote_look_mine(), Net.remote_look]})


func _start_coop(stage: int) -> void:
	var opts := {"mode": _coop_mode, "stage": stage, "seed": randi() % 1000000 + 1, "delay": Net.suggest_delay(), "epoch": 1}
	Net.send(Net.coop_msg(opts))
	opts["host"] = true
	opts["look"] = [Net.remote_look_mine(), Net.remote_look]
	Game.main.start_coop(opts)


func _show_online() -> void:
	_state = "online"
	_ip_edit.visible = false
	_status = "" if Net.online_ready() else "Çevrimiçi sunucu henüz açılmadı: şimdilik Wi-Fi ile oyna"
	_menu.set_items(["HIZLI EŞLEŞME", "ODA KODU AL", "KODLA KATIL", "GERİ"], 0)


func _online_go(err: Error, state: String) -> void:
	if err != OK:
		_status = "Çevrimiçi sunucu henüz açılmadı" if err == ERR_UNCONFIGURED else "Sunucuya bağlanılamadı (%d)" % err
		return
	_state = state
	_code = ""
	_status = ""
	_menu.set_items(["VAZGEÇ"], 0)


func _join_code(code: String) -> void:
	code = code.strip_edges().to_upper()
	if code.length() != 4:
		_status = "Kod 4 harf olmalı"
		return
	_ip_edit.visible = false
	_online_go(Net.online_join(code), "joining")
	if _state == "joining":
		_status = "%s odasına bağlanılıyor…" % code


func _on_room_code(code: String) -> void:
	_code = code


func _process(dt: float) -> void:
	_t += dt
	if _state == "searching":
		_refresh_rooms()
	var vs := _root.size
	_ip_edit.size = Vector2(minf(520.0, vs.x * 0.6), 64.0)
	_ip_edit.position = Vector2(vs.x * 0.5 - _ip_edit.size.x * 0.5, vs.y * 0.22)
	_root.queue_redraw()


func _draw_ui() -> void:
	var vs := _root.size
	var ft: Font = Game.font_title
	var fu: Font = Game.font_ui
	_center(ft, "DÜELLO · BİRLİKTE", Vector2(vs.x * 0.5, vs.y * 0.12), 64, Color(0.95, 0.9, 0.8))
	var sub := ""
	match _state:
		"menu":
			sub = "Aynı Wi-Fi'daki iki telefon: biri oda kurar, diğeri katılır. İnternet gerekmez."
		"pick":
			sub = "Ne oynayalım? Düello, yan yana bir bölüm ya da bitmeyen dalgalar."
		"chapter":
			sub = "Hangi bölüm? (Senin açtığın bölümler)" if _coop_mode == "story" else "Hangi diyarda dövüşelim?"
		"hosting":
			var ips: Array = Net.local_ips()
			sub = "Oda açık. Rakip bekleniyor" + ".".repeat(int(_t * 2.0) % 4)
			if not ips.is_empty():
				_center(fu, "Bu telefonun adresi", Vector2(vs.x * 0.5, vs.y * 0.24), 22, Color(0.75, 0.72, 0.66))
				_center(ft, String(ips[0]), Vector2(vs.x * 0.5, vs.y * 0.31), 48, Color(1.0, 0.85, 0.55))
			else:
				_center(fu, "Wi-Fi bağlantısı bulunamadı. Telefonu Wi-Fi'a bağla.", Vector2(vs.x * 0.5, vs.y * 0.28), 22, Color(1.0, 0.6, 0.5))
		"searching":
			sub = "Odalar aranıyor" + ".".repeat(int(_t * 2.0) % 4) + "  Görünmezse IP YAZ ile adresi gir."
		"typing":
			sub = "Oda kuran telefonda görünen adresi yaz"
		"joining":
			sub = ""
		"online":
			sub = "İnternet üzerinden: rastgele bir rakip bul ya da arkadaşına 4 harflik oda kodu ver."
		"quick":
			sub = "Rakip aranıyor" + ".".repeat(int(_t * 2.0) % 4)
		"code_host":
			if _code == "":
				sub = "Sunucuya bağlanılıyor" + ".".repeat(int(_t * 2.0) % 4)
			else:
				sub = "Arkadaşın ÇEVRİMİÇİ > KODLA KATIL'a bu kodu yazsın"
				_center(ft, _code, Vector2(vs.x * 0.5, vs.y * 0.33), 96, Color(1.0, 0.85, 0.55))
		"code_typing":
			sub = "Arkadaşının ekranındaki 4 harfli kodu yaz"
	_center(fu, sub, Vector2(vs.x * 0.5, vs.y * 0.18), 20, Color(0.8, 0.78, 0.72))
	if _status != "":
		_center(fu, _status, Vector2(vs.x * 0.5, vs.y * 0.92), 22, Color(1.0, 0.75, 0.55))


func _center(f: Font, s: String, p: Vector2, sz: int, c: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_root.draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
