class_name Modal
extends Control
## 화면 가운데 창 (진열대·재고, 시작, 정산). 뒤를 어둡게 덮는다.
## 닫기 버튼은 스크롤해도 항상 위에 보인다. Esc와 바깥 클릭으로 닫힌다 (closable=false면 안 닫힘).

signal closed

var closable := true
var body: VBoxContainer
var _box: PanelContainer
var _title: Label
var _close_btn: Button
var _scroll: ScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.11, 0.08, 0.07, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and closable:
			close())
	add_child(dim)

	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 26, 5, 10, 0))
	add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_box.add_child(v)

	var head := MarginContainer.new()
	for side in ["left", "right", "top"]:
		head.add_theme_constant_override("margin_" + side, 28)
	head.add_theme_constant_override("margin_right", 20)
	head.add_theme_constant_override("margin_top", 20)
	head.add_theme_constant_override("margin_bottom", 8)
	v.add_child(head)
	var h := HBoxContainer.new()
	head.add_child(h)
	_title = UiStyle.label("", 34, 800)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_title)
	_close_btn = Button.new()
	_close_btn.text = "닫기"
	_close_btn.focus_mode = Control.FOCUS_NONE
	UiStyle.style_button(_close_btn, UiStyle.CREAM_DARK, UiStyle.INK, 20, 700)
	_close_btn.pressed.connect(close)
	h.add_child(_close_btn)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# 스크롤바 자리를 늘 비워 둔다: 스크롤바가 생겼다 사라지며 글 폭이 바뀌면
	# 줄바꿈 -> 높이 -> 스크롤바가 계속 뒤집히는 배치 되먹임이 생긴다
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", 28)
	m.add_theme_constant_override("margin_right", 28)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 28)
	_scroll.add_child(m)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	m.add_child(body)
	resized.connect(_request_layout)
	body.minimum_size_changed.connect(_request_layout)


## content를 띄운다. width는 기준 해상도 픽셀.
func open(title: String, content: Control, can_close := true, width := 1000.0) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	body.add_child(content)
	_title.text = title
	closable = can_close
	_close_btn.visible = can_close
	_box.custom_minimum_size.x = width
	visible = true
	move_to_front()
	_scroll.scroll_vertical = 0
	_request_layout()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


var _layout_pending := false


## 배치는 한 프레임에 한 번만 (크기 변경 시그널이 연달아 와도 되먹임이 안 생기게)
func _request_layout() -> void:
	if not _layout_pending:
		_layout_pending = true
		_layout.call_deferred()


func _layout() -> void:
	_layout_pending = false
	# 높이는 내용에 맞추되 화면의 88%를 넘지 않는다 (넘으면 본문만 스크롤)
	var max_h := size.y * 0.88
	var content_h := body.get_combined_minimum_size().y + 36 + 100
	var h := minf(content_h, max_h)
	_box.size = Vector2(_box.custom_minimum_size.x, h)
	_box.position = (size - _box.size) * 0.5


func _unhandled_input(event: InputEvent) -> void:
	if visible and closable and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
