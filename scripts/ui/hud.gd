class_name Hud
extends PanelContainer
## 상단 바: 게임 이름, 시각, 현금, 평판(숫자+막대), 진열대·재고, 시세표, 감정 규칙, (준비 단계) 영업 시작.

signal shelf_pressed
signal book_pressed
signal rules_pressed
signal start_pressed

var _clock: Label
var _cash: Label
var _rep: Label
var _rep_bar: Control
var _rep_value := 50
var _shelf_btn: Button
var _start_btn: Button


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiStyle.WALL_TRIM
	sb.border_color = UiStyle.INK
	sb.border_width_bottom = 4
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	add_child(h)

	var brand := UiStyle.label("카드샵 첫날", 32, 800, UiStyle.INK)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(brand)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)

	_clock = _chip(h, "clock", "10:00")
	_cash = _chip(h, "coin", "0원")
	_rep = _chip(h, "heart", "50")
	_rep_bar = Control.new()
	_rep_bar.custom_minimum_size = Vector2(110, 16)
	_rep_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rep_bar.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, _rep_bar.size)
		_rep_bar.draw_style_box(UiStyle.inset(Color(1, 1, 1, 0.18), 8, 0), r)
		var f := Rect2(Vector2.ZERO, Vector2(r.size.x * _rep_value / 100.0, r.size.y))
		if f.size.x > 0:
			_rep_bar.draw_style_box(UiStyle.inset(UiStyle.ACCENT, 8, 0), f))
	_rep.get_parent().add_child(_rep_bar)

	var gap := Control.new()
	gap.custom_minimum_size.x = 10
	h.add_child(gap)
	_shelf_btn = _button(h, "진열대·재고", shelf_pressed)
	UiStyle.key_badge(_shelf_btn, Shortcuts.badge("sc_shelf"))
	UiStyle.key_badge(_button(h, "시세표", book_pressed), Shortcuts.badge("sc_book"))
	UiStyle.key_badge(_button(h, "감정 규칙", rules_pressed), Shortcuts.badge("sc_rules"))
	_start_btn = _button(h, "영업 시작", start_pressed)
	UiStyle.primary(_start_btn, 22)
	UiStyle.key_badge(_start_btn, Shortcuts.badge("sc_confirm"))
	_start_btn.visible = false


func _chip(parent: Control, icon: String, text: String) -> Label:
	var pc := PanelContainer.new()
	var sb := UiStyle.panel(UiStyle.CHIP, 24, 3, 4, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pc.add_child(h)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(40, 40)
	ic.draw.connect(_draw_icon.bind(ic, icon))
	h.add_child(ic)
	var l := UiStyle.label(text, 26, 800, UiStyle.CHIP_TEXT)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return l


func _draw_icon(ic: Control, kind: String) -> void:
	var c := Vector2(20, 20)
	match kind:
		"clock":
			ic.draw_circle(c, 16, Color("#fff1dc"))
			ic.draw_arc(c, 16, 0, TAU, 32, UiStyle.INK, 3, true)
			ic.draw_line(c, c + Vector2(0, -10), UiStyle.INK, 3, true)
			ic.draw_line(c, c + Vector2(7, 3), UiStyle.INK, 3, true)
		"coin":
			ic.draw_circle(c, 16, Color("#f6c945"))
			ic.draw_arc(c, 16, 0, TAU, 32, UiStyle.INK, 3, true)
			ic.draw_arc(c, 10, 0, TAU, 24, Color("#d9a521"), 3, true)
		"heart":
			var pts := PackedVector2Array()
			for i in 40:
				var t := TAU * i / 40.0
				pts.append(c + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) * 0.95)
			ic.draw_colored_polygon(pts, UiStyle.ACCENT)
			pts.append(pts[0])
			ic.draw_polyline(pts, UiStyle.INK, 3, true)


func _button(parent: Control, text: String, sig: Signal) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	UiStyle.style_button(b, UiStyle.CREAM, UiStyle.INK, 22, 700)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: sig.emit())
	parent.add_child(b)
	return b


# ---- API ----

func set_clock(minute: int) -> void:
	_clock.text = UiStyle.hhmm(minute)


func set_cash(v: int) -> void:
	_cash.text = UiStyle.won(v)


func set_rep(v: int) -> void:
	_rep_value = v
	_rep.text = str(v)
	_rep_bar.queue_redraw()


func set_shelf_count(n: int, max_n: int) -> void:
	_shelf_btn.text = "진열대·재고 %d/%d" % [n, max_n]


func set_start_visible(on: bool) -> void:
	_start_btn.visible = on
