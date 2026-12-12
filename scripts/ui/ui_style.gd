class_name UiStyle
extends RefCounted
## 게임 화면의 공통 스타일. 동네 카드샵 계산대의 따뜻한 플랫 일러스트 톤.
## 원칙: 두꺼운 진갈색 외곽선, 둥근 모서리, 아래로 깔린 단색 그림자(입체감), 크림색 패널,
##       민트 벽 + 나무 책상 + 코랄 강조(요청서). 그라데이션 없이 단색 면으로만 그린다.

# ---- 팔레트 ----
const INK := Color("#3b2a25")          ## 외곽선·본문 글자 (진갈색)
const INK_SOFT := Color("#7a6259")     ## 보조 글자
const CREAM := Color("#fff7ea")        ## 패널 바탕
const CREAM_DARK := Color("#f3e6d0")   ## 패널 안쪽 칸, 비활성
const PAPER := Color("#fffdf9")
const WALL := Color("#bfe3dc")
const WALL_DARK := Color("#a7d6cd")
const WALL_TRIM := Color("#8fc4ba")
const WOOD := Color("#c8915f")
const WOOD_DARK := Color("#b47c4b")
const WOOD_DEEP := Color("#8f5d36")
const ACCENT := Color("#ff6b4a")       ## 코랄: 주요 버튼, 강조
const GOOD := Color("#4fa868")         ## 수락·판매
const BAD := Color("#d64545")
const CHIP := Color("#4a302b")         ## HUD 칩 바탕
const CHIP_TEXT := Color("#fff1dc")
const BOOK_BLUE := Color("#2f6f8f")
const BOOK_PURPLE := Color("#7a4a8c")
const SHADOW := Color(0.23, 0.16, 0.14, 0.28)

const OUTLINE := 4                      ## 기본 외곽선 두께(px, 1920 기준)
const RADIUS := 18


# ---- 폰트 ----

static func font(weight := 500) -> Font:
	return GameFonts.sans(weight)


# ---- 스타일박스 ----

## 외곽선 + 아래 그림자가 있는 둥근 판
static func panel(bg := CREAM, radius := RADIUS, outline := OUTLINE, shadow := 6, pad := 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = INK
	sb.set_border_width_all(outline)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = SHADOW
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0, shadow)
	if shadow > 0:
		sb.shadow_size = 1
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


## 외곽선 없는 안쪽 칸
static func inset(bg := CREAM_DARK, radius := 12, pad := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


## 버튼 상태별 스타일. 누르면 그림자만큼 내려앉는다.
static func button_boxes(bg: Color, radius := 14, depth := 5) -> Dictionary:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = INK
	normal.set_border_width_all(3)
	normal.border_width_bottom = 3 + depth
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8 + depth
	normal.anti_aliasing = true
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.08)
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.06)
	pressed.border_width_bottom = 3
	pressed.border_width_top = 3 + depth
	pressed.content_margin_top = 8 + depth
	pressed.content_margin_bottom = 8
	var disabled := normal.duplicate()
	disabled.bg_color = bg.lerp(CREAM_DARK, 0.65)
	disabled.border_color = INK.lerp(CREAM_DARK, 0.5)
	return {"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled, "hover_pressed": pressed}


static func style_button(b: BaseButton, bg: Color, text_col := INK, size := 22, weight := 700) -> void:
	var boxes := button_boxes(bg)
	for k in boxes:
		b.add_theme_stylebox_override(k, boxes[k])
	var focus := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_font_override("font", font(weight))
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, text_col)
	b.add_theme_color_override("font_disabled_color", text_col.lerp(CREAM_DARK, 0.55))


## 코랄 주요 버튼
static func primary(b: BaseButton, size := 24) -> void:
	style_button(b, ACCENT, Color.WHITE, size, 800)


static func good(b: BaseButton, size := 24) -> void:
	style_button(b, GOOD, Color.WHITE, size, 800)


## 선택 상태가 있는 토글(등급 버튼, 도구 버튼): 켜지면 진갈색
static func toggle(b: BaseButton, size := 22) -> void:
	style_button(b, PAPER, INK, size, 800)
	var on := button_boxes(INK)
	b.add_theme_stylebox_override("pressed", on.normal)
	b.add_theme_stylebox_override("hover_pressed", on.normal)
	b.add_theme_color_override("font_pressed_color", CREAM)
	b.add_theme_color_override("font_hover_pressed_color", CREAM)


# ---- 테마 ----

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(500)
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	var boxes := button_boxes(PAPER)
	for k in boxes:
		t.set_stylebox(k, "Button", boxes[k])
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", INK)
	t.set_font("font", "Button", font(700))

	var le := StyleBoxFlat.new()
	le.bg_color = Color.WHITE
	le.border_color = INK
	le.set_border_width_all(3)
	le.set_corner_radius_all(12)
	le.content_margin_left = 14
	le.content_margin_right = 14
	le.content_margin_top = 8
	le.content_margin_bottom = 8
	t.set_stylebox("normal", "LineEdit", le)
	var lef := le.duplicate()
	lef.border_color = ACCENT
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_font("font", "LineEdit", font(700))
	t.set_font_size("font_size", "LineEdit", 24)
	for type in ["SpinBox"]:
		t.set_font_size("font_size", type, 22)

	var tip := panel(INK, 10, 0, 0, 10)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", CREAM)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.35)
	sb.set_corner_radius_all(6)
	t.set_stylebox("grabber", "VScrollBar", sb)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb)
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color(INK, 0.06)
	empty.set_corner_radius_all(6)
	empty.content_margin_left = 6
	empty.content_margin_right = 6
	t.set_stylebox("scroll", "VScrollBar", empty)
	return t


# ---- 단축키 배지 ----

## 버튼 오른쪽 위 모서리에 작은 키캡을 붙인다 (예: 루페 [Q])
static func key_badge(target: Control, text: String) -> void:
	if text.is_empty():
		return
	var old := target.get_node_or_null("KeyBadge")
	if old:
		old.queue_free()
	var l := Label.new()
	l.name = "KeyBadge"
	l.text = text
	l.add_theme_font_override("font", font(700))
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", CREAM)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.88)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	l.add_theme_stylebox_override("normal", sb)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_child(l)
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	# 버튼 안쪽 오른쪽 위에 걸친다 (패널 가장자리 버튼에서도 잘리지 않게)
	l.offset_right = -8
	l.offset_left = -8
	l.offset_top = -10
	l.offset_bottom = -10


# ---- 글자 도우미 ----

static func label(text: String, size := 20, weight := 500, col := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func won(v: float) -> String:
	var n := int(round(v))
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-" if n < 0 else "") + out + "원"


static func hhmm(minute: int) -> String:
	return "%02d:%02d" % [minute / 60, minute % 60]
