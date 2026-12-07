extends Control
## 검증용 카드 시뮬레이터 (요청서 "검증용 카드 시뮬레이터 씬").
## 게임과 같은 CardView / Card3D를 그대로 쓰고, 결함과 가품 오류를 하나씩 켜고 끄며 보이는 모습을 확인한다.
##   godot --path . res://scenes/card_simulator.tscn
## 스크린샷 모드 (자동 확인): ... -- --shots=/절대/경로/폴더

const SIDES := ["위", "오른쪽", "아래", "왼쪽"]
const ERRS := [["num", "번호 오류"], ["sym", "세트 심볼"], ["font", "서체"], ["rar", "희귀도 표시"], ["holo", "엉뚱한 홀로"], ["uv", "UV 인장 없음"]]
const MAX_WEAR := 4                 ## 셰이더가 면마다 받는 까짐 수
const PANEL_W := 500.0
const ACCENT := Color("#ff6b4a")

var card: CardInstance
var view: CardView

var _results: GridContainer
var _grade_label: Label
var _grade_sub: Label
var _readout: Label
var _status: Label
var _set_opt: OptionButton
var _no_opt: OptionButton
var _center_opt: OptionButton
var _crease_check: CheckBox
var _crease_box: VBoxContainer
var _face_box := {}                 ## "front"/"back" -> VBoxContainer
var _err_checks := {}               ## err -> CheckBox
var _view_btn := {}                 ## 이름 -> Button
var _syncing := false               ## 코드에서 값을 넣는 중에는 변경 콜백을 무시


func _ready() -> void:
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = Color("#c8915f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.add_child(_build_stage())
	root.add_child(_build_side())

	card = demo_card()
	_sync_all()
	view.set_card(card)

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots(arg.trim_prefix("--shots="))


## 웹 시뮬레이터의 기본 카드: 1탄 26번, 앞면 스크래치, 구김 -28°, 앞면 까짐 2개
static func demo_card() -> CardInstance:
	return CardInstance.from_dict({
		"set": 1, "no": 26,
		"front": {"wear": [{"side": 0, "t": 1.0, "len": 14, "depth": 4}, {"side": 3, "t": 0.55, "len": 18, "depth": 3}],
			"scratch": {"x": 60, "y": 120, "angle": -20, "phi": 0.0, "seed": 1234}},
		"back": {"wear": [], "scratch": null},
		"crease": {"angle": -28, "offset": 20}, "center": 0})


# =====================================================================
# 화면 구성
# =====================================================================

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = GameFonts.sans(500)
	t.default_font_size = 17
	return t


func _build_stage() -> Control:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var title := Label.new()
	title.text = "카드 감정 시뮬레이터"
	title.add_theme_font_override("font", GameFonts.sans(800))
	title.add_theme_font_size_override("font_size", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	for b in [["flip", "뒤집기", false], ["front", "정면", false], ["loupe", "루페", true], ["uv", "UV", true],
			["debug", "결함 위치 표시", true], ["hover", "호버 기울기", true]]:
		var btn := Button.new()
		btn.text = b[1]
		btn.toggle_mode = b[2]
		btn.focus_mode = Control.FOCUS_NONE
		top.add_child(btn)
		_view_btn[b[0]] = btn
	_view_btn.flip.pressed.connect(func() -> void: view.flip())
	_view_btn.front.pressed.connect(func() -> void: view.reset_view())
	_view_btn.loupe.toggled.connect(func(on: bool) -> void: view.set_loupe(on))
	_view_btn.uv.toggled.connect(func(on: bool) -> void: view.set_uv(on))
	_view_btn.debug.toggled.connect(func(on: bool) -> void: view.set_debug(on))
	_view_btn.hover.toggled.connect(func(on: bool) -> void: view.hover_tilt = on)

	view = preload("res://scenes/card_view.tscn").instantiate()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.tilt_changed.connect(_on_tilt)
	v.add_child(view)

	_readout = Label.new()
	_readout.add_theme_font_size_override("font_size", 18)
	_readout.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_readout)
	var hint := Label.new()
	hint.text = "왼쪽 드래그로 돌리기 · 휠로 확대/축소 · 까짐은 루페 안에서만 보여요"
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	hint.add_theme_font_size_override("font_size", 15)
	v.add_child(hint)
	return m


func _build_side() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_W
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#262f33")
	panel.add_theme_stylebox_override("panel", sb)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)

	v.add_child(_build_results())

	var row := HBoxContainer.new()
	v.add_child(row)
	_button(row, "무작위 정품", func() -> void: _randomize(false), true)
	_button(row, "무작위 가품", func() -> void: _randomize(true), true)
	_button(row, "결함 지우기", _clear_defects)
	var row2 := HBoxContainer.new()
	v.add_child(row2)
	_button(row2, "JSON 복사", copy_json)
	_button(row2, "JSON 붙여넣기", func() -> void: paste_json(DisplayServer.clipboard_get()))
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 14)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)

	v.add_child(_build_card_section())
	_face_box["front"] = _section(v, "앞면 결함")
	_face_box["back"] = _section(v, "뒷면 결함")
	v.add_child(_build_err_section())
	return panel


func _build_results() -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1a2124")
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	_grade_label = Label.new()
	_grade_label.add_theme_font_override("font", GameFonts.sans(800))
	_grade_label.add_theme_font_size_override("font_size", 36)
	h.add_child(_grade_label)
	_grade_sub = Label.new()
	_grade_sub.size_flags_vertical = Control.SIZE_SHRINK_END
	_grade_sub.add_theme_color_override("font_color", Color("#b8c4c6"))
	h.add_child(_grade_sub)
	_results = GridContainer.new()
	_results.columns = 2
	_results.add_theme_constant_override("h_separation", 20)
	_results.add_theme_constant_override("v_separation", 8)
	v.add_child(_results)
	return pc


func _build_card_section() -> Control:
	var wrap := VBoxContainer.new()
	var box := _section(wrap, "카드")
	var g := HBoxContainer.new()
	box.add_child(g)
	_set_opt = OptionButton.new()
	for s: Dictionary in GameData.sets:
		_set_opt.add_item("%s %d탄 %s" % [s.symbol, s.id, s.name], int(s.id))
	_set_opt.item_selected.connect(func(_i: int) -> void:
		if _syncing: return
		card.set_id = _set_opt.get_selected_id()
		card.no = 1
		_refresh_err_details(true)
		_fill_numbers()
		_changed(true))
	g.add_child(_set_opt)
	_no_opt = OptionButton.new()
	_no_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_no_opt.item_selected.connect(func(_i: int) -> void:
		if _syncing: return
		card.no = _no_opt.get_selected_id()
		_refresh_err_details(true)
		_changed(true))
	g.add_child(_no_opt)

	var crow := HBoxContainer.new()
	box.add_child(crow)
	crow.add_child(_label("센터링", 90))
	_center_opt = OptionButton.new()
	_center_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_opt.add_item("정상", 0)
	_center_opt.add_item("왼쪽으로 쏠림", 1)
	_center_opt.add_item("오른쪽으로 쏠림", 2)
	_center_opt.item_selected.connect(func(i: int) -> void:
		if _syncing: return
		card.center = [0, -1, 1][i]
		_changed(true))
	crow.add_child(_center_opt)

	_crease_check = CheckBox.new()
	_crease_check.text = "구김 (앞뒤 관통)"
	_crease_check.toggled.connect(func(on: bool) -> void:
		if _syncing: return
		card.crease = {"angle": -45.0, "offset": 0.0} if on else {}
		_build_crease()
		_changed(false))
	box.add_child(_crease_check)
	_crease_box = VBoxContainer.new()
	box.add_child(_crease_box)
	return wrap


func _build_err_section() -> Control:
	var wrap := VBoxContainer.new()
	var box := _section(wrap, "가품 오류")
	var g := GridContainer.new()
	g.columns = 2
	box.add_child(g)
	for e in ERRS:
		var cb := CheckBox.new()
		cb.text = e[1]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = e[0]
		cb.toggled.connect(func(on: bool) -> void:
			if _syncing: return
			set_err(key, on))
		g.add_child(cb)
		_err_checks[key] = cb
	box.add_child(_note("하나라도 켜면 가품으로 계산해요. 번호 오류는 /031로, 희귀도 오류는 다음 단계 희귀도 표시로 찍혀요. 무작위 가품은 생성기 규칙대로 찍힌 값을 그대로 둬요."))
	return wrap


# ---- 작은 위젯 도우미 ----

func _section(parent: Control, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color("#46555b")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	parent.add_child(pc)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	pc.add_child(outer)
	var l := Label.new()
	l.text = title
	l.add_theme_font_override("font", GameFonts.sans(800))
	outer.add_child(l)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	outer.add_child(v)
	return v


func _label(text: String, min_w := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = min_w
	l.add_theme_color_override("font_color", Color("#b8c4c6"))
	l.add_theme_font_size_override("font_size", 15)
	return l


func _note(text: String) -> Label:
	var l := _label(text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	return l


func _button(parent: Control, text: String, cb: Callable, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	if accent:
		var sb := StyleBoxFlat.new()
		sb.bg_color = ACCENT
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override("normal", sb)
		var hv := sb.duplicate()
		hv.bg_color = ACCENT.lightened(0.1)
		b.add_theme_stylebox_override("hover", hv)
		b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## 이름 | 슬라이더 | 값. fmt는 값 -> 표시 문자열
func _slider(parent: Control, text: String, lo: float, hi: float, step: float, value: float, fmt: Callable, on_change: Callable) -> HSlider:
	var h := HBoxContainer.new()
	parent.add_child(h)
	h.add_child(_label(text, 96))
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	h.add_child(s)
	var out := Label.new()
	out.custom_minimum_size.x = 64
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	out.text = fmt.call(value)
	h.add_child(out)
	s.value_changed.connect(func(v: float) -> void:
		out.text = fmt.call(v)
		on_change.call(v))
	return s


# =====================================================================
# 상태 -> 화면
# =====================================================================

func _sync_all() -> void:
	_syncing = true
	for i in _set_opt.item_count:
		if _set_opt.get_item_id(i) == card.set_id:
			_set_opt.select(i)
	_fill_numbers()
	_center_opt.select([0, -1, 1].find(card.center))
	_crease_check.button_pressed = not card.crease.is_empty()
	for e in _err_checks:
		_err_checks[e].button_pressed = card.has_err(e)
	_syncing = false
	_build_crease()
	_build_face("front")
	_build_face("back")
	_update_results()


func _fill_numbers() -> void:
	var was := _syncing
	_syncing = true
	_no_opt.clear()
	for i in GameData.cards_per_set():
		var d := GameData.get_card(card.set_id, i + 1)
		_no_opt.add_item("%03d %s %s (%s)" % [d.no, d.emoji, d.name, GameData.rarity_info(d.rarity).symbol], d.no)
	_no_opt.select(card.no - 1)
	_syncing = was


func _build_crease() -> void:
	for c in _crease_box.get_children():
		c.queue_free()
	if card.crease.is_empty():
		return
	var k := card.crease
	var deg := func(v: float) -> String: return "%d°" % int(v)
	var num := func(v: float) -> String: return "%d" % int(v)
	_slider(_crease_box, "각도", -90, 90, 1, k.angle, deg, func(v: float) -> void:
		k.angle = v
		_changed(false))
	_slider(_crease_box, "위치", -60, 60, 1, k.offset, num, func(v: float) -> void:
		k.offset = v
		_changed(false))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 4)
	_crease_box.add_child(presets)
	for a in GameData.rules.card_gen.crease.angles:
		var b := Button.new()
		b.text = "%d°" % int(a)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			k.angle = float(a)
			_build_crease()
			_changed(false))
		presets.add_child(b)
	_button(_crease_box, "무작위 각도와 위치", func() -> void:
		card.crease = GameState.factory.make_crease()
		_build_crease()
		_changed(false))


func _build_face(which: String) -> void:
	var box: VBoxContainer = _face_box[which]
	for c in box.get_children():
		c.queue_free()
	var wear: Array[Dictionary] = card.front_wear if which == "front" else card.back_wear
	box.add_child(_label("가장자리 까짐 %d개 (루페로 보임, 면마다 최대 %d개)" % [wear.size(), MAX_WEAR]))
	var pct := func(v: float) -> String: return "%d%%" % int(round(v * 100))
	var num := func(v: float) -> String: return "%d" % int(v)
	var deg := func(v: float) -> String: return "%d°" % int(v)
	for i in wear.size():
		var w: Dictionary = wear[i]
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#1f272a")
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(8)
		pc.add_theme_stylebox_override("panel", sb)
		box.add_child(pc)
		var v := VBoxContainer.new()
		pc.add_child(v)
		var top := HBoxContainer.new()
		v.add_child(top)
		var side := OptionButton.new()
		for n in SIDES.size():
			side.add_item("%s 테두리" % SIDES[n], n)
		side.select(int(w.side))
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.item_selected.connect(func(n: int) -> void:
			w.side = n
			_changed(false))
		top.add_child(side)
		var del := Button.new()
		del.text = "삭제"
		del.focus_mode = Control.FOCUS_NONE
		del.pressed.connect(func() -> void:
			wear.erase(w)
			_build_face(which)
			_changed(false))
		top.add_child(del)
		_slider(v, "위치", 0, 1, 0.01, w.t, pct, func(x: float) -> void:
			w.t = x
			_changed(false))
		_slider(v, "길이", 6, 30, 1, w.len, num, func(x: float) -> void:
			w.len = x
			_changed(false))
		_slider(v, "깊이", 1, 7, 1, w.depth, num, func(x: float) -> void:
			w.depth = x
			_changed(false))
	var add := _button(box, "+ 까짐 추가", func() -> void:
		wear.append(GameState.factory.make_wear())
		_build_face(which)
		_changed(false))
	add.disabled = wear.size() >= MAX_WEAR

	var sc: Dictionary = card.front_scratch if which == "front" else card.back_scratch
	var cb := CheckBox.new()
	cb.text = "스크래치"
	cb.button_pressed = not sc.is_empty()
	cb.toggled.connect(func(on: bool) -> void:
		var v: Dictionary = {"x": 60.0, "y": 120.0, "angle": -20.0, "phi": 0.0, "seed": GameState.rng.randi_range(1, 2147483646)} if on else {}
		if which == "front":
			card.front_scratch = v
		else:
			card.back_scratch = v
		_build_face(which)
		_changed(false))
	box.add_child(cb)
	if sc.is_empty():
		return
	_slider(box, "가로 위치", 10, 170, 1, sc.x, num, func(x: float) -> void:
		sc.x = x
		_changed(false))
	_slider(box, "세로 위치", 20, 250, 1, sc.y, num, func(x: float) -> void:
		sc.y = x
		_changed(false))
	_slider(box, "선 각도", -90, 90, 1, sc.angle, deg, func(x: float) -> void:
		sc.angle = x
		_changed(false))
	_slider(box, "반짝이는 방향", -180, 180, 5, roundf(rad_to_deg(sc.phi)), deg, func(x: float) -> void:
		sc.phi = deg_to_rad(x)
		_changed(false))
	_button(box, "선 모양 바꾸기 (seed %d)" % int(sc.seed), func() -> void:
		sc.seed = GameState.rng.randi_range(1, 2147483646)
		_build_face(which)
		_changed(false))
	box.add_child(_note("반짝이는 방향: 0° 오른쪽, 90° 아래, -90° 위, ±180° 왼쪽. 그 방향 가장자리가 멀어지도록 깊게 기울이면 어둡게, 정반대로 기울이면 밝게 보여요."))


func _update_results() -> void:
	var def := card.definition()
	var n := card.defect_count()
	_grade_label.text = "가품" if card.fake else "%s등급" % card.grade
	_grade_label.add_theme_color_override("font_color", ACCENT if card.fake else Color.WHITE)
	_grade_sub.text = "결함 %d개 · %s" % [n, "가품 오류 " + ", ".join(card.errs) if card.fake else "정품"]
	for c in _results.get_children():
		c.queue_free()
	var sell := 0.0 if card.fake else GameData.sell_price(card.base(), card.grade)
	var rows := [
		["S등급 시세", _won(card.base())],
		["판매 시세", _won(sell)],
		["매입 권장가 (60%)", _won(sell * float(GameData.rules.pricing.buy_ratio))],
		["희귀도", "%s %s" % [GameData.rarity_info(card.rarity()).symbol, GameData.rarity_info(card.rarity()).name]],
		["카드", "%s %s %s" % [def.emoji, def.name, card.shown_number()]],
		["등급 배율", "%d%%" % int(GameData.grade_multiplier(card.grade) * 100)],
	]
	for r in rows:
		var k := _label(r[0])
		k.add_theme_font_size_override("font_size", 13)
		var val := Label.new()
		val.text = r[1]
		val.add_theme_font_override("font", GameFonts.sans(700))
		val.add_theme_font_size_override("font_size", 19)
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.add_child(k)
		cell.add_child(val)
		_results.add_child(cell)


func _won(v: float) -> String:
	var s := str(int(round(v)))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out + "원"


func _on_tilt(t: Dictionary) -> void:
	var sc := "없음"
	if t.scratch != null:
		var d: float = t.scratch.dark
		var l: float = t.scratch.light
		sc = "안 보임" if maxf(d, l) < 0.01 else ("어둡게 %d%%" % int(d * 100) if d >= l else "밝게 %d%%" % int(l * 100))
	_readout.text = "%s 보는 중 · 기울기 방향 %s · 강도 %d%% · 스크래치 %s" % [
		"앞면" if t.face == "front" else "뒷면", _dir_text(t), int(t.strength * 100), sc]


# =====================================================================
# 편집
# =====================================================================

func _changed(reprint: bool) -> void:
	card.fake = not card.errs.is_empty()
	card.compute_grade()
	view.update_card(card, reprint)
	_update_results()


## 가품 오류 하나를 켜고 끈다
func set_err(key: String, on: bool) -> void:
	var errs: Array[String] = []
	for e in ERRS:   # 순서를 고정해 둔다
		if e[0] == key:
			if on: errs.append(key)
		elif card.has_err(e[0]):
			errs.append(e[0])
	card.errs = errs
	_refresh_err_details(false)
	if _err_checks[key].button_pressed != on:
		_syncing = true
		_err_checks[key].button_pressed = on
		_syncing = false
	_changed(true)


## 번호·희귀도 오류의 찍힌 값. 새로 켤 때와 카드가 바뀔 때 웹 시뮬레이터 규칙으로 채운다.
func _refresh_err_details(card_changed: bool) -> void:
	var per := GameData.cards_per_set()
	if not card.has_err("num"):
		card.fake_no = ""
	elif card.fake_no.is_empty() or card_changed:
		card.fake_no = "%03d/%03d" % [card.no, per + 1]
	if not card.has_err("rar"):
		card.fake_rarity = ""
	elif card.fake_rarity.is_empty() or card_changed:
		var order := GameData.rarity_order()
		card.fake_rarity = order[(order.find(card.rarity()) + 1) % order.size()]


func _randomize(fake: bool) -> void:
	card = GameState.factory.make_card(fake)
	_sync_all()
	view.update_card(card, true)
	_status.text = "무작위 %s: %s" % ["가품" if fake else "정품", card.definition().name]


func _clear_defects() -> void:
	card.front_wear.clear()
	card.back_wear.clear()
	card.front_scratch = {}
	card.back_scratch = {}
	card.crease = {}
	card.center = 0
	card.errs.clear()
	card.fake_no = ""
	card.fake_rarity = ""
	_sync_all()
	_changed(true)
	_status.text = "결함과 가품 오류를 모두 지웠어요."


func copy_json() -> String:
	var text := card.to_json()
	DisplayServer.clipboard_set(text)
	_status.text = "카드 JSON을 클립보드에 복사했어요 (%d자)." % text.length()
	return text


func paste_json(text: String) -> bool:
	var c := CardInstance.from_json(text) if not text.strip_edges().is_empty() else null
	if c == null or GameData.get_card(c.set_id, c.no).is_empty():
		_status.text = "붙여넣기 실패: 카드 JSON이 아니에요."
		_status.add_theme_color_override("font_color", ACCENT)
		return false
	_status.remove_theme_color_override("font_color")
	if c.front_wear.size() > MAX_WEAR or c.back_wear.size() > MAX_WEAR:
		_status.text = "불러왔어요. 다만 까짐이 면마다 %d개를 넘으면 앞의 %d개만 보여요." % [MAX_WEAR, MAX_WEAR]
	else:
		_status.text = "붙여넣은 카드를 불러왔어요: %s" % c.definition().name
	card = c
	_sync_all()
	view.update_card(card, true)
	return true


# =====================================================================
# 스크린샷 모드
# =====================================================================

func _snap(dir: String, name: String) -> void:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("[shot] %s  %s" % [name, _readout.text])


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  실패 ") + what)


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await view.card3d.faces_ready
	await _snap(dir, "s1_default")

	print("[동작 확인]")
	_check(_grade_label.text == "D등급", "기본 카드 결함 4개 = D등급 (%s)" % _grade_label.text)
	set_err("num", true)
	_check(card.fake and card.fake_no == "026/031" and _grade_label.text == "가품", "번호 오류 켜면 026/031 가품")
	set_err("rar", true)
	_check(card.fake_rarity == "SEC", "희귀도 오류는 다음 단계(SR -> SEC)")
	set_err("num", false)
	set_err("rar", false)
	_check(not card.fake and card.fake_no == "" and card.fake_rarity == "", "오류를 끄면 정품으로 돌아감")
	var before := card.to_json()
	var copied := copy_json()
	_check(paste_json(copied) and card.to_json() == before, "JSON 복사 -> 붙여넣기 왕복")
	_check(not paste_json("{not json"), "잘못된 JSON은 거절")
	_clear_defects()
	_check(card.grade == "S" and card.defect_count() == 0, "결함 지우기 -> S등급")

	paste_json(before)
	_view_btn.debug.button_pressed = true
	await view.card3d.faces_ready
	await _snap(dir, "s2_debug")
	_view_btn.debug.button_pressed = false

	GameState.set_seed(77)
	_randomize(true)
	_view_btn.uv.button_pressed = true
	view.card3d.set_pose_immediate(Quaternion(Vector3.UP, PI))
	await view.card3d.faces_ready
	await _snap(dir, "s3_random_fake_back_uv")
	get_tree().quit()


func _dir_text(t: Dictionary) -> String:
	return "-" if t.strength < 0.01 else "%d°" % int(round(t.theta_deg))
