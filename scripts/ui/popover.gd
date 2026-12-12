class_name Popover
extends PanelContainer
## 화면 위에 떠 있는 창 (시세표 책자, 감정 규칙서).
## 제목줄을 잡고 끌어서 이동, 오른쪽 아래 손잡이로 크기 조절, 화면 밖으로 못 나감,
## 클릭한 창이 맨 앞. 열어 둔 채로 다른 조작을 할 수 있다 (모달이 아님).

signal closed

## 최소 크기: 요청서 260x180 (웹 1200px 무대 기준)을 1920 기준으로 1.6배
const MIN_SIZE := Vector2(260, 180) * 1.6
const HEADER_H := 58.0

var body: VBoxContainer          ## 내용을 넣는 곳
var _header: PanelContainer
var _title: Label
var _scroll: ScrollContainer
var _grip: Control
var _drag_from := Vector2.ZERO
var _dragging := false
var _resizing := false


func _init(title := "", color := UiStyle.BOOK_BLUE, initial_size := Vector2(720, 760)) -> void:
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 18, 4, 8, 0))
	size = initial_size
	custom_minimum_size = MIN_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)

	_header = PanelContainer.new()
	var hb := StyleBoxFlat.new()
	hb.bg_color = color
	hb.corner_radius_top_left = 14
	hb.corner_radius_top_right = 14
	hb.content_margin_left = 20
	hb.content_margin_right = 10
	hb.content_margin_top = 6
	hb.content_margin_bottom = 6
	_header.add_theme_stylebox_override("panel", hb)
	_header.custom_minimum_size.y = HEADER_H
	_header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_header.gui_input.connect(_on_header_input)
	v.add_child(_header)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_header.add_child(h)
	_title = UiStyle.label(title, 24, 800, Color.WHITE)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_title)
	var hint := UiStyle.label("끌어서 옮기기", 15, 500, Color(1, 1, 1, 0.7))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(hint)
	var x := Button.new()
	x.text = "닫기"
	x.focus_mode = Control.FOCUS_NONE
	UiStyle.style_button(x, color.lightened(0.25), Color.WHITE, 18, 700)
	x.pressed.connect(close)
	h.add_child(x)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	m.add_theme_constant_override("margin_bottom", 30)
	_scroll.add_child(m)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	m.add_child(body)

	_grip = Control.new()
	_grip.custom_minimum_size = Vector2(30, 30)
	_grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	_grip.draw.connect(_draw_grip)
	_grip.gui_input.connect(_on_grip_input)
	_grip.tooltip_text = "크기 조절"


func _ready() -> void:
	# 손잡이는 컨테이너 배치 밖에서 오른쪽 아래 모서리에 붙인다
	get_parent().add_child.call_deferred(_grip)
	resized.connect(_place_grip)
	item_rect_changed.connect(_place_grip)
	visibility_changed.connect(func() -> void: _grip.visible = visible)
	_place_grip.call_deferred()


func set_body(content: Control) -> void:
	for c in body.get_children():
		c.queue_free()
	body.add_child(content)


## 본문 안의 control이 보이도록 스크롤한다 (배치가 끝난 뒤)
func scroll_to(c: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(c):
		# 그 줄이 창 높이의 1/3쯤에 오도록
		var content := _scroll.get_child(0) as Control
		var y := c.global_position.y - content.global_position.y
		_scroll.scroll_vertical = maxi(0, int(y - _scroll.size.y * 0.33))


func open_at(pos: Vector2) -> void:
	position = pos
	_clamp()
	visible = true
	bring_to_front()


func close() -> void:
	visible = false
	closed.emit()


func bring_to_front() -> void:
	move_to_front()
	_grip.move_to_front()


func _place_grip() -> void:
	if _grip.get_parent():
		_grip.position = position + size - _grip.custom_minimum_size - Vector2(4, 4)
		_grip.size = _grip.custom_minimum_size


func _draw_grip() -> void:
	var s := _grip.custom_minimum_size
	for i in 3:
		var o := 8.0 + i * 7.0
		_grip.draw_line(Vector2(s.x - 4, s.y - o), Vector2(s.x - o, s.y - 4), Color(UiStyle.INK, 0.5), 2.5, true)


# ---- 맨 앞으로: 겹친 창 중 클릭 지점에서 가장 위에 있는 창만 ----

func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouseButton) or not event.pressed:
		return
	var p: Vector2 = event.position
	if not get_global_rect().has_point(p):
		return
	var parent := get_parent()
	for i in range(parent.get_child_count() - 1, -1, -1):
		var c := parent.get_child(i)
		if c is Popover and c.visible and c.get_global_rect().has_point(p):
			if c == self:
				bring_to_front()
			return


# ---- 이동 ----

func _on_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_drag_from = event.global_position - global_position
		_header.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		global_position = event.global_position - _drag_from
		_clamp()
		_header.accept_event()


# ---- 크기 조절 ----

func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_resizing = event.pressed
		bring_to_front()
		_grip.accept_event()
	elif event is InputEventMouseMotion and _resizing:
		var bounds := _bounds()
		var want: Vector2 = event.global_position - global_position + Vector2(10, 10)
		var max_size := bounds.end - global_position
		size = Vector2(clampf(want.x, MIN_SIZE.x, max_size.x), clampf(want.y, MIN_SIZE.y, max_size.y))
		_grip.accept_event()


## 부모(팝오버 층) 영역 안에 머문다. 제목줄은 항상 화면 안.
func _clamp() -> void:
	var b := _bounds()
	size = size.min(b.size)
	var gp := global_position
	gp.x = clampf(gp.x, b.position.x, b.end.x - size.x)
	gp.y = clampf(gp.y, b.position.y, b.end.y - HEADER_H)
	global_position = gp


func _bounds() -> Rect2:
	var p := get_parent() as Control
	return p.get_global_rect() if p else get_viewport_rect()
