class_name CustomerPortrait
extends Control
## 손님 상반신을 단색 도형으로 그린다 (두꺼운 외곽선의 플랫 일러스트). seed로 생김새가 정해진다.
## 표정(mood)이 요청서의 표정 아이콘 역할을 한다: happy 😄, smile 🙂, neutral 😐, annoyed 😒, angry 😠

const MOODS := ["happy", "smile", "neutral", "annoyed", "angry"]
const SKINS := [Color("#f7d2b6"), Color("#eec09a"), Color("#d9a27a"), Color("#b97a52"), Color("#8d5a3b"), Color("#ffe0c4")]
const HAIRS := [Color("#3b2a25"), Color("#5a3a26"), Color("#8a5a35"), Color("#d8a65a"), Color("#c9c3bb"), Color("#a24a32"), Color("#2c2f66")]
const SHIRTS := [Color("#ff8a65"), Color("#6aa8d8"), Color("#7cc39a"), Color("#f2c14e"), Color("#b38bd9"), Color("#e9677b"), Color("#5f7a8a"), Color("#f4a259")]
const OUT := UiStyle.INK
const W := 4.0                      ## 외곽선 두께

var mood := "smile":
	set(v):
		mood = v
		queue_redraw()
var look := {}


func _init() -> void:
	custom_minimum_size = Vector2(300, 330)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## seed로 생김새를 정한다 (같은 seed = 같은 손님)
func set_seed(s: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = s
	look = {
		"skin": SKINS[r.randi_range(0, SKINS.size() - 1)],
		"hair": HAIRS[r.randi_range(0, HAIRS.size() - 1)],
		"shirt": SHIRTS[r.randi_range(0, SHIRTS.size() - 1)],
		"style": r.randi_range(0, 4),        # 0 짧은 머리, 1 단발, 2 올림머리, 3 비니, 4 민머리+수염
		"glasses": r.randf() < 0.3,
		"collar": r.randi_range(0, 2),       # 0 라운드, 1 후드, 2 셔츠 깃
	}
	queue_redraw()


func _draw() -> void:
	if look.is_empty():
		set_seed(1)
	var s := size / custom_minimum_size
	draw_set_transform(Vector2.ZERO, 0, Vector2(minf(s.x, s.y), minf(s.x, s.y)))
	var head := Vector2(150, 132)
	var hr := 78.0
	_body()
	_neck(head)
	if look.style == 1:
		_hair_back(head, hr)
	_circle(head + Vector2(-hr + 4, 10), 16, look.skin)   # 귀
	_circle(head + Vector2(hr - 4, 10), 16, look.skin)
	_circle(head, hr, look.skin)
	_hair_front(head, hr)
	draw_face(self, head + Vector2(0, 14), hr, mood, look.glasses)
	if look.style == 4:
		_beard(head, hr)


# ---- 몸 ----

func _body() -> void:
	var c: Color = look.shirt
	var pts := PackedVector2Array([Vector2(22, 330), Vector2(34, 262), Vector2(70, 230), Vector2(150, 218), Vector2(230, 230), Vector2(266, 262), Vector2(278, 330)])
	draw_colored_polygon(pts, c)
	draw_polyline(pts, OUT, W, true)
	match int(look.collar):
		1:   # 후드 끈
			var hood := PackedVector2Array([Vector2(88, 232), Vector2(150, 262), Vector2(212, 232)])
			draw_polyline(hood, OUT, W, true)
			draw_line(Vector2(130, 256), Vector2(126, 296), OUT, 3, true)
			draw_line(Vector2(170, 256), Vector2(174, 296), OUT, 3, true)
		2:   # 셔츠 깃
			draw_colored_polygon(PackedVector2Array([Vector2(116, 222), Vector2(150, 262), Vector2(126, 270)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([Vector2(184, 222), Vector2(150, 262), Vector2(174, 270)]), Color.WHITE)
			draw_polyline(PackedVector2Array([Vector2(116, 222), Vector2(126, 270), Vector2(150, 262), Vector2(174, 270), Vector2(184, 222)]), OUT, 3, true)
		_:
			draw_arc(Vector2(150, 214), 34, deg_to_rad(20), deg_to_rad(160), 24, OUT, W, true)


func _neck(head: Vector2) -> void:
	var r := Rect2(head.x - 24, head.y + 52, 48, 46)
	draw_rect(r, look.skin)
	draw_line(r.position, r.position + Vector2(0, r.size.y), OUT, W, true)
	draw_line(r.position + Vector2(r.size.x, 0), r.end, OUT, W, true)


# ---- 머리카락 ----

func _hair_back(head: Vector2, hr: float) -> void:
	var c: Color = look.hair
	var pts := PackedVector2Array()
	for i in 25:
		var a := PI + PI * i / 24.0
		pts.append(head + Vector2(cos(a), sin(a)) * (hr + 10))
	pts.append(head + Vector2(hr + 10, 70))
	pts.append(head + Vector2(-hr - 10, 70))
	draw_colored_polygon(pts, c)
	pts.append(pts[0])
	draw_polyline(pts, OUT, W, true)


func _hair_front(head: Vector2, hr: float) -> void:
	var c: Color = look.hair
	match int(look.style):
		0, 1:   # 앞머리가 있는 덮개
			var pts := PackedVector2Array()
			for i in 25:
				var a := PI + PI * i / 24.0
				pts.append(head + Vector2(cos(a), sin(a)) * (hr + 4))
			pts.append(head + Vector2(hr + 2, -6))
			pts.append(head + Vector2(30, -28))
			pts.append(head + Vector2(-10, -18))
			pts.append(head + Vector2(-hr - 2, -4))
			draw_colored_polygon(pts, c)
			pts.append(pts[0])
			draw_polyline(pts, OUT, W, true)
		2:   # 올림머리
			_circle(head + Vector2(0, -hr - 18), 30, c)
			var pts2 := PackedVector2Array()
			for i in 25:
				var a := PI + PI * i / 24.0
				pts2.append(head + Vector2(cos(a), sin(a)) * (hr + 3))
			pts2.append(head + Vector2(hr - 6, -22))
			pts2.append(head + Vector2(-hr + 6, -22))
			draw_colored_polygon(pts2, c)
			pts2.append(pts2[0])
			draw_polyline(pts2, OUT, W, true)
		3:   # 비니
			var hat := UiStyle.ACCENT if c == HAIRS[0] else Color("#e85d75")
			var top := PackedVector2Array()
			for i in 25:
				var a := PI + PI * i / 24.0
				top.append(head + Vector2(cos(a), sin(a) * 1.05) * (hr + 6))
			draw_colored_polygon(top, hat)
			top.append(top[0])
			draw_polyline(top, OUT, W, true)
			var band := Rect2(head.x - hr - 8, head.y - 20, (hr + 8) * 2, 26)
			draw_rect(band, hat.darkened(0.15))
			draw_rect(band, OUT, false, W)
			_circle(head + Vector2(0, -hr - 14), 16, Color.WHITE)
		4:   # 민머리: 옆머리만
			_circle(head + Vector2(-hr + 14, -14), 16, c)
			_circle(head + Vector2(hr - 14, -14), 16, c)


func _beard(head: Vector2, hr: float) -> void:
	var c: Color = look.hair
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		pts.append(head + Vector2(cos(a) * (hr - 6), 20 + sin(a) * (hr - 14)))
	pts.append(head + Vector2(-26, 48))
	pts.append(head + Vector2(26, 48))
	# 입 둘레를 비우고 턱수염만
	var beard := PackedVector2Array([head + Vector2(-hr + 8, 26)])
	for i in 17:
		var a := PI - PI * i / 16.0
		beard.append(head + Vector2(cos(a) * (hr - 8), 26 + sin(a) * (hr - 16)))
	beard.append(head + Vector2(hr - 8, 26))
	beard.append(head + Vector2(30, 52))
	beard.append(head + Vector2(-30, 52))
	draw_colored_polygon(beard, c)
	beard.append(beard[0])
	draw_polyline(beard, OUT, W, true)


# ---- 얼굴 (표정 배지에서도 쓴다) ----

## ci 위에 center를 얼굴 중심으로 표정을 그린다. r은 머리 반지름.
static func draw_face(ci: CanvasItem, c: Vector2, r: float, m: String, glasses := false) -> void:
	var k := r / 78.0
	var eye_y := c.y - 8 * k
	var ex := 28 * k
	var lw := 4.0 * k
	# 볼
	if m == "happy" or m == "smile":
		ci.draw_circle(Vector2(c.x - 46 * k, c.y + 14 * k), 12 * k, Color(1, 0.45, 0.45, 0.35))
		ci.draw_circle(Vector2(c.x + 46 * k, c.y + 14 * k), 12 * k, Color(1, 0.45, 0.45, 0.35))
	# 눈
	for sx in [-1.0, 1.0]:
		var e := Vector2(c.x + sx * ex, eye_y)
		match m:
			"happy":
				ci.draw_arc(e + Vector2(0, 5 * k), 10 * k, PI * 1.1, PI * 1.9, 12, OUT, lw, true)
			"annoyed":
				ci.draw_line(e + Vector2(-10 * k, 0), e + Vector2(10 * k, 0), OUT, lw, true)
				ci.draw_circle(e + Vector2(0, 4 * k), 5 * k, OUT)
			_:
				ci.draw_circle(e, 7.5 * k, OUT)
				ci.draw_circle(e + Vector2(-2.5 * k, -2.5 * k), 2.4 * k, Color.WHITE)
		# 눈썹
		var bro := e + Vector2(0, -20 * k)
		match m:
			"angry":
				ci.draw_line(bro + Vector2(-12 * k, -6 * k * sx), bro + Vector2(12 * k, 6 * k * sx), OUT, lw, true)
			"annoyed":
				ci.draw_line(bro + Vector2(-12 * k, 2 * k), bro + Vector2(12 * k, 2 * k), OUT, lw, true)
			"neutral":
				ci.draw_line(bro + Vector2(-11 * k, 0), bro + Vector2(11 * k, 0), OUT, lw * 0.9, true)
			_:
				ci.draw_arc(bro + Vector2(0, 8 * k), 12 * k, PI * 1.2, PI * 1.8, 10, OUT, lw * 0.9, true)
	if glasses:
		for sx in [-1.0, 1.0]:
			ci.draw_arc(Vector2(c.x + sx * ex, eye_y), 17 * k, 0, TAU, 32, OUT, 3.5 * k, true)
		ci.draw_line(Vector2(c.x - ex + 17 * k, eye_y), Vector2(c.x + ex - 17 * k, eye_y), OUT, 3.5 * k, true)
	# 입
	var mo := Vector2(c.x, c.y + 26 * k)
	match m:
		"happy":
			var pts := PackedVector2Array()
			for i in 13:
				var a := PI * i / 12.0
				pts.append(mo + Vector2(cos(a) * 22 * k, -4 * k + sin(a) * 18 * k))
			ci.draw_colored_polygon(pts, Color("#8a2f2f"))
			pts.append(pts[0])
			ci.draw_polyline(pts, OUT, lw, true)
		"smile":
			ci.draw_arc(mo + Vector2(0, -10 * k), 18 * k, PI * 0.2, PI * 0.8, 14, OUT, lw, true)
		"neutral":
			ci.draw_line(mo + Vector2(-14 * k, 0), mo + Vector2(14 * k, 0), OUT, lw, true)
		"annoyed":
			ci.draw_line(mo + Vector2(-14 * k, 2 * k), mo + Vector2(12 * k, -3 * k), OUT, lw, true)
		"angry":
			ci.draw_arc(mo + Vector2(0, 14 * k), 16 * k, PI * 1.2, PI * 1.8, 14, OUT, lw, true)


func _circle(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, col)
	draw_arc(c, r, 0, TAU, 48, OUT, W, true)
