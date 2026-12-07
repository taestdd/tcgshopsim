class_name CounterView
extends Control
## 계산대 위쪽: 민트 벽과 진열 선반, 손님, 말풍선, 인내심 점.
## 손님이 떠날 때 옆으로 밀려나며 사라진다.

signal customer_left

var _cust: Control
var _portrait: CustomerPortrait
var _badge: MoodBadge
var _bubble: PanelContainer
var _line: Label
var _dots: HBoxContainer
var _empty: Label
var _tween: Tween
var _tail: Control


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_empty = UiStyle.label("", 30, 700, Color("#2f5b55"))
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_empty)

	_cust = Control.new()
	_cust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cust)
	_portrait = CustomerPortrait.new()
	_portrait.custom_minimum_size = Vector2(300, 330)
	_portrait.size = Vector2(345, 380)
	_cust.add_child(_portrait)
	_badge = MoodBadge.new()
	_badge.position = Vector2(270, 40)
	_cust.add_child(_badge)

	_bubble = PanelContainer.new()
	var sb := UiStyle.panel(Color.WHITE, 26, 4, 6, 0)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	_bubble.add_theme_stylebox_override("panel", sb)
	_bubble.position = Vector2(400, 40)
	_cust.add_child(_bubble)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 12)
	_bubble.add_child(bv)
	_line = UiStyle.label("", 27, 600)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size.x = 560
	bv.add_child(_line)
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 8)
	bv.add_child(_dots)
	var tail := Control.new()
	tail.draw.connect(func() -> void:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(-26, 14), Vector2(0, 30)])
		tail.draw_colored_polygon(pts, Color.WHITE)
		tail.draw_polyline(pts, UiStyle.INK, 4, true))
	_tail = tail
	_cust.add_child(tail)   # 말풍선(컨테이너) 밖에 두고 위치만 맞춘다
	_cust.visible = false
	resized.connect(_layout)


func _layout() -> void:
	var bottom := size.y - 30.0          # 계산대 나무 띠 위
	_portrait.position = Vector2(150, bottom - _portrait.size.y + 30)
	_badge.position = _portrait.position + Vector2(262, 30)
	_bubble.position = Vector2(_portrait.position.x + 380, maxf(26, bottom - 330))
	_tail.position = _bubble.position + Vector2(4, 70)
	_tail.move_to_front()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), UiStyle.WALL)
	# 벽 아래 판넬
	draw_rect(Rect2(0, h * 0.74, w, h * 0.26), UiStyle.WALL_DARK)
	draw_line(Vector2(0, h * 0.74), Vector2(w, h * 0.74), UiStyle.WALL_TRIM, 6)
	# 선반 두 칸 (오른쪽 벽) - 카드 상자와 슬리브 묶음
	for row in 2:
		var y := 178.0 + row * 118.0
		var x0 := w - 520.0
		for i in 7:
			var bw := 46.0 + (i * 13 % 3) * 10.0
			var bh := 64.0 + (i * 7 % 3) * 12.0
			var col: Color = [Color("#ff8a65"), Color("#6aa8d8"), Color("#f2c14e"), Color("#7cc39a"), Color("#b38bd9"), Color("#fffdf7"), Color("#e9677b")][(i + row * 3) % 7]
			var r := Rect2(x0 + i * 66.0, y - bh, bw, bh)
			draw_rect(r, col)
			draw_rect(r, UiStyle.INK, false, 3)
			draw_rect(Rect2(r.position + Vector2(6, 10), Vector2(bw - 12, 8)), Color(1, 1, 1, 0.55))
		var shelf := Rect2(x0 - 16, y, 500, 16)
		draw_rect(shelf, UiStyle.WOOD)
		draw_rect(shelf, UiStyle.INK, false, 3)
	# 가게 간판
	var sign := Rect2(w - 300, 22, 250, 64)   # 오른쪽 위 (손님 머리와 겹치지 않게)
	draw_rect(Rect2(sign.position + Vector2(0, 6), sign.size), Color(UiStyle.INK, 0.25))
	draw_style_box(UiStyle.panel(UiStyle.ACCENT, 14, 4, 0, 0), sign)
	draw_string(UiStyle.font(800), sign.position + Vector2(0, 44), "동네 카드샵", HORIZONTAL_ALIGNMENT_CENTER, sign.size.x, 30, Color.WHITE)
	# 계산대 나무 띠
	draw_rect(Rect2(0, h - 30, w, 30), UiStyle.WOOD_DARK)
	draw_line(Vector2(0, h - 30), Vector2(w, h - 30), UiStyle.INK, 4)


# ---- API ----

func set_empty_text(text: String) -> void:
	_empty.text = text


func show_customer(seed_value: int, mood: String, line: String, patience := 0, max_patience := 0) -> void:
	_portrait.set_seed(seed_value)
	set_mood(mood)
	set_line(line)
	set_patience(patience, max_patience)
	_empty.visible = false
	_cust.visible = true
	_kill()
	_cust.modulate.a = 0.0
	_cust.position = Vector2(70, 0)
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_cust, "position", Vector2.ZERO, 0.35)
	_tween.tween_property(_cust, "modulate:a", 1.0, 0.25)


func set_mood(mood: String) -> void:
	_portrait.mood = mood
	_badge.mood = mood


func set_line(text: String) -> void:
	_line.text = text


func set_patience(p: int, max_p: int) -> void:
	for c in _dots.get_children():
		c.queue_free()
	_dots.visible = max_p > 0
	for i in max_p:
		var d := Control.new()
		d.custom_minimum_size = Vector2(22, 22)
		var on := i < p
		d.draw.connect(func() -> void:
			d.draw_circle(Vector2(11, 11), 10, UiStyle.ACCENT if on else UiStyle.CREAM_DARK)
			d.draw_arc(Vector2(11, 11), 10, 0, TAU, 24, UiStyle.INK, 3, true))
		_dots.add_child(d)


func leave() -> void:
	_kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(_cust, "position", Vector2(-90, 0), 0.35)
	_tween.tween_property(_cust, "modulate:a", 0.0, 0.35)
	_tween.chain().tween_callback(func() -> void:
		_cust.visible = false
		_empty.visible = true
		customer_left.emit())


## 애니메이션 없이 바로 비운다 (새 판 시작, 정산)
func clear_customer() -> void:
	_kill()
	_cust.visible = false
	_empty.visible = true


func has_customer() -> bool:
	return _cust.visible


func _kill() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


## 표정 배지: 노란 동그라미 얼굴
class MoodBadge extends Control:
	var mood := "smile":
		set(v):
			mood = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(76, 76)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c + Vector2(0, 4), 36, Color(UiStyle.INK, 0.25))
		draw_circle(c, 36, Color.WHITE)
		draw_arc(c, 36, 0, TAU, 48, UiStyle.INK, 4, true)
		draw_circle(c, 27, Color("#ffd34e"))
		draw_arc(c, 27, 0, TAU, 40, UiStyle.INK, 3, true)
		CustomerPortrait.draw_face(self, c + Vector2(0, 2), 27, mood)
