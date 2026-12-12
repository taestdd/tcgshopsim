class_name DeskView
extends Control
## 계산대 아래 책상: 왼쪽 도구(루페·UV·뒤집기·정면 복귀)와 안내, 가운데 3D 카드 매트,
## 오른쪽 시세표 책자·감정 규칙서 아이콘과 영업 기록(최신이 위).

signal book_pressed
signal rules_pressed

const LOG_MAX := 40

var card_view: CardView
var _loupe_btn: Button
var _uv_btn: Button
var _flip_btn: Button
var _front_btn: Button
var _hint: Label
var _log_box: VBoxContainer
var _mat_hint: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	m.add_theme_constant_override("margin_top", 26)
	add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	m.add_child(h)

	# 왼쪽: 도구
	var tools := VBoxContainer.new()
	tools.custom_minimum_size.x = 220
	tools.add_theme_constant_override("separation", 12)
	h.add_child(tools)
	_loupe_btn = _tool(tools, "루페", true, "sc_loupe")
	_uv_btn = _tool(tools, "UV 라이트", true, "sc_uv")
	_flip_btn = _tool(tools, "뒤집기", false, "sc_flip")
	_front_btn = _tool(tools, "정면 복귀", false, "sc_front")
	_hint = UiStyle.label("카드를 끌어서 돌려 보세요. 스크래치는 특정 방향으로 깊게 기울여야 보이고(방향키), 가장자리 까짐은 루페로(Space 누르는 동안), 정품 인장은 뒤집어서 UV로 확인해요. 단축키 전체는 F1.", 17, 500, UiStyle.CREAM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 220
	tools.add_child(_hint)

	# 가운데: 감정 매트 + 3D 카드
	var mat := PanelContainer.new()
	var msb := UiStyle.panel(Color("#2f5a52"), 26, 4, 6, 8)
	mat.add_theme_stylebox_override("panel", msb)
	mat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mat)
	card_view = preload("res://scenes/card_view.tscn").instantiate()
	card_view.desk_color = Color("#2f5a52")
	mat.add_child(card_view)
	_mat_hint = UiStyle.label("손님이 카드를 내밀면 여기서 살펴봐요", 22, 600, Color(1, 1, 1, 0.55))
	_mat_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mat_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mat_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat.add_child(_mat_hint)

	_loupe_btn.toggled.connect(func(on: bool) -> void: card_view.set_loupe(on))
	_uv_btn.toggled.connect(func(on: bool) -> void: card_view.set_uv(on))
	_flip_btn.pressed.connect(func() -> void: card_view.flip())
	_front_btn.pressed.connect(func() -> void: card_view.reset_view())

	# 오른쪽: 책 두 권 + 영업 기록
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 330
	right.add_theme_constant_override("separation", 14)
	h.add_child(right)
	_book(right, "시세표 책자", "카드 번호로 S등급 시세 찾기", UiStyle.BOOK_BLUE, book_pressed, "sc_book")
	_book(right, "감정 규칙서", "등급 판정 · 정품 체크", UiStyle.BOOK_PURPLE, rules_pressed, "sc_rules")
	var log_panel := PanelContainer.new()
	log_panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 16, 4, 6, 14))
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(log_panel)
	var lv := VBoxContainer.new()
	log_panel.add_child(lv)
	lv.add_child(UiStyle.label("영업 기록", 19, 800))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(scroll)
	_log_box = VBoxContainer.new()
	_log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_log_box)
	clear_log()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.WOOD)
	var y := 0.0
	var i := 0
	while y < size.y:   # 나무 판자 결
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0, 0, 0, 0.07), 3)
		var off := 140.0 + (i * 397) % 520
		while off < size.x:
			draw_line(Vector2(off, y), Vector2(off, y + 64), Color(0, 0, 0, 0.05), 3)
			off += 620.0
		y += 64.0
		i += 1


func _tool(parent: Control, text: String, toggle: bool, action := "") -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UiStyle.toggle(b, 23)
	parent.add_child(b)
	UiStyle.key_badge(b, Shortcuts.badge(action))
	return b


func _book(parent: Control, title: String, sub: String, col: Color, sig: Signal, action := "") -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 112
	var boxes := UiStyle.button_boxes(col, 12, 6)
	for k in boxes:
		var s: StyleBoxFlat = boxes[k]
		s.border_width_left = 18          # 책등
		s.corner_radius_top_left = 6
		s.corner_radius_bottom_left = 6
		b.add_theme_stylebox_override(k, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: sig.emit())
	parent.add_child(b)
	UiStyle.key_badge(b, Shortcuts.badge(action))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.offset_left = 18
	v.offset_bottom = -6
	b.add_child(v)
	for t in [[title, 25, 800, 1.0], [sub, 16, 500, 0.82]]:
		var l := UiStyle.label(t[0], t[1], t[2], Color(1, 1, 1, t[3]))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)


# ---- API ----

## 감정 도구 단축키. 카드가 없으면(도구 버튼이 꺼져 있으면) 아무 일도 안 하고 false.
func trigger(action: String) -> bool:
	var b: Button = {"sc_loupe": _loupe_btn, "sc_uv": _uv_btn, "sc_flip": _flip_btn, "sc_front": _front_btn}.get(action)
	if b == null or b.disabled:
		return false
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()
	return true


func has_card() -> bool:
	return not _flip_btn.disabled


## 루페 고정을 끈다 (Esc 순서의 마지막 단계). 꺼진 게 있으면 true
func close_loupe() -> bool:
	if _loupe_btn.button_pressed:
		_loupe_btn.button_pressed = false
		return true
	return false

## 카드를 매트에 올린다 (null이면 비움). 도구 상태는 손님마다 초기화한다.
func show_card(c: CardInstance) -> void:
	_mat_hint.visible = c == null
	card_view.visible = c != null
	_loupe_btn.button_pressed = false
	_uv_btn.button_pressed = false
	if c:
		card_view.set_card(c)
	for b in [_loupe_btn, _uv_btn, _flip_btn, _front_btn]:
		b.disabled = c == null


func add_log(time_text: String, text: String, kind := "") -> void:
	for c in _log_box.get_children():
		if c.has_meta("placeholder"):
			c.free()
	var col := UiStyle.INK
	if kind == "good":
		col = UiStyle.GOOD.darkened(0.15)
	elif kind == "bad":
		col = UiStyle.BAD
	var l := UiStyle.label("%s  %s" % [time_text, text], 16, 600 if kind != "" else 500, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_box.add_child(l)
	_log_box.move_child(l, 0)
	while _log_box.get_child_count() > LOG_MAX:
		_log_box.get_child(_log_box.get_child_count() - 1).free()


func clear_log() -> void:
	for c in _log_box.get_children():
		c.free()
	var l := UiStyle.label("영업 기록이 여기에 쌓여요.", 16, 500, UiStyle.INK_SOFT)
	l.set_meta("placeholder", true)
	_log_box.add_child(l)
