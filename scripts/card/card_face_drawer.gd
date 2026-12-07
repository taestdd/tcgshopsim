class_name CardFaceDrawer
extends Control
## 카드 한 면의 그림을 그린다. SubViewport 안에 넣어 텍스처로 쓴다.
## 결함(까짐·스크래치·구김)은 여기서 그리지 않는다. 셰이더가 따로 그린다.
## 센터링 쏠림과 가품 오류(번호·심볼·서체·희귀도)는 인쇄된 상태라서 여기서 그린다.
## 좌표는 카드 단위(200 x 280)로 적고 K배 해서 그린다. 글자를 확대하지 않고 큰 크기로 래스터라이즈해야 또렷하다.

enum Mode { FRONT, BACK, SEAL }

const EMOJI_DIR := "res://art/emoji/"
const K := CardLayout.TEX_SCALE
const INK := Color("#1f2a2e")

var mode: Mode = Mode.FRONT
var card: CardInstance

var _art_tex: Texture2D
var _sym_tex: Texture2D
var _font_sans: Font
var _font_light: Font
## 가품 서체 오류: 한글 명조 + 기울임 (한글 이름이라 Times에는 글자가 없음)
var _font_serif: Font


func _init() -> void:
	_font_sans = GameFonts.sans(800)
	_font_light = GameFonts.sans(500)
	_font_serif = GameFonts.serif_italic()


func setup(c: CardInstance, m: Mode) -> void:
	card = c
	mode = m
	size = Vector2(CardLayout.TEX_SIZE)
	# 텍스처는 _draw() 안에서 처음 불러오면 그 한 번의 그리기에서 흰 사각형으로 나온다.
	# 면 뷰포트는 한 번만 그리므로 미리 불러 둔다.
	_art_tex = null
	_sym_tex = null
	if m == Mode.FRONT and c:
		var set_info := GameData.get_set(c.set_id)
		_art_tex = _emoji_texture(c.definition().emoji)
		_sym_tex = _emoji_texture(set_info.fake_symbol if c.has_err("sym") else set_info.symbol)
	queue_redraw()


func _draw() -> void:
	if card == null:
		return
	match mode:
		Mode.FRONT: _draw_front()
		Mode.BACK: _draw_back()
		Mode.SEAL: _draw_seal()


# ---- 카드 단위로 그리는 도우미 ----

func _text(font: Font, base_left: Vector2, text: String, align: HorizontalAlignment, width: float, fs: float, col := INK) -> void:
	draw_string(font, base_left * K, text, align, width * K if width > 0 else -1.0, int(round(fs * K)), col)


func _text_width(font: Font, text: String, fs: float) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(fs * K))).x / K


func _round_rect(r: Rect2, radius: float, col: Color, border := 0.0, border_col := Color.TRANSPARENT) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius * K))
	if border > 0.0:
		sb.border_color = border_col
		sb.set_border_width_all(int(border * K))
	sb.anti_aliasing = true
	draw_style_box(sb, Rect2(r.position * K, r.size * K))


# ---- 앞면 ----

func _draw_front() -> void:
	var set_info := GameData.get_set(card.set_id)
	var def := card.definition()
	draw_rect(Rect2(Vector2.ZERO, Vector2(CardLayout.TEX_SIZE)), Color(set_info.color))

	var inner := CardLayout.inner_rect(card.center)
	_round_rect(inner, 8.0, Color("#fffdf7"))

	var x0 := inner.position.x + CardLayout.PAD_X
	var x1 := inner.end.x - CardLayout.PAD_X

	# 이름줄: 이름(왼쪽) + 세트 심볼(오른쪽)
	var name_base := inner.position.y + CardLayout.PAD_Y + 14.5
	if card.has_err("font"):
		_text(_font_serif, Vector2(x0, name_base), def.name, HORIZONTAL_ALIGNMENT_LEFT, x1 - x0 - 20.0, 15.0)
	else:
		_text(_font_sans, Vector2(x0, name_base), def.name, HORIZONTAL_ALIGNMENT_LEFT, x1 - x0 - 20.0, 14.0)
	var sym: String = set_info.fake_symbol if card.has_err("sym") else set_info.symbol
	var sym_tex := _sym_tex
	if sym_tex:
		var ss := 13.0
		var sr := Rect2(x1 - ss, name_base - ss + 1.5, ss, ss)
		draw_texture_rect(sym_tex, Rect2(sr.position * K, sr.size * K), false)
	else:
		_text(_font_sans, Vector2(x1 - 20.0, name_base), sym, HORIZONTAL_ALIGNMENT_RIGHT, 20.0, 13.0)

	# 아트
	var art := CardLayout.art_rect(card.center)
	_art_background(art)
	var tex := _art_tex
	var s := minf(art.size.x, art.size.y) * 0.62
	if tex:
		var r := Rect2(art.get_center() - Vector2(s, s) * 0.5, Vector2(s, s))
		draw_texture_rect(tex, Rect2(r.position * K, r.size * K), false)
	else:
		var fs := s * 0.92
		var w := _text_width(_font_sans, def.emoji, fs)
		_text(_font_sans, Vector2(art.get_center().x - w * 0.5, art.get_center().y + fs * 0.36), def.emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)

	# 아래줄: 희귀도 표시(왼쪽) + 번호(오른쪽)
	var foot_base := art.end.y + CardLayout.ART_MARGIN + 13.0
	var rar_sym: String = GameData.rarity_info(card.shown_rarity()).get("symbol", "?")
	_text(_font_sans, Vector2(x0, foot_base), rar_sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 13.0)
	_text(_font_sans, Vector2(x0, foot_base), card.shown_number(), HORIZONTAL_ALIGNMENT_RIGHT, x1 - x0, 13.0)

	# 브랜드
	var brand := "%s · %s" % [GameData.cards_doc.get("game_name", ""), set_info.name]
	_text(_font_light, Vector2(x0, foot_base + 12.5), brand, HORIZONTAL_ALIGNMENT_CENTER, x1 - x0, 8.5, Color("#5d6b70"))


## 가운데가 밝은 원형 그라데이션 (프로토타입 radial-gradient 근사)
func _art_background(r: Rect2) -> void:
	_round_rect(r, 8.0, Color("#f1ece2"))
	var c := r.get_center()
	var rad := r.size.length() * 0.5
	var steps := 14
	for i in steps:
		var f := 1.0 - float(i) / steps            # 1 -> 0 (바깥 -> 안)
		var col := Color("#f1ece2").lerp(Color.WHITE, clampf((1.0 - f) / 0.45, 0.0, 1.0))
		_clipped_circle(c, rad * 0.7 * f, col, r.grow(-1.5))


func _clipped_circle(c: Vector2, radius: float, col: Color, clip: Rect2) -> void:
	var pts := PackedVector2Array()
	for i in 64:
		var a := TAU * i / 64.0
		var p := c + Vector2(cos(a), sin(a)) * radius
		p = p.clamp(clip.position, clip.end)
		pts.append(p * K)
	draw_colored_polygon(pts, col)


## art/emoji/<코드포인트 16진수>.png 가 있으면 쓰고, 없으면 null (시스템 이모지 폰트로 그림)
func _emoji_texture(emoji: String) -> Texture2D:
	var codes := PackedStringArray()
	for i in emoji.length():
		var cp := emoji.unicode_at(i)
		if cp != 0xFE0F:
			codes.append("%x" % cp)
	var path := EMOJI_DIR + "-".join(codes) + ".png"
	if ResourceLoader.exists(path):
		return load(path)
	return null


# ---- 뒷면 ----

func _draw_back() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(CardLayout.TEX_SIZE)), Color("#2c2f66"))
	var c := Vector2(CardLayout.W, CardLayout.H) * 0.5
	var ring := Color(1, 1, 1, 0.063)
	var r := 3.0
	while r < 180.0:   # 동심원 무늬: 굵기 6, 간격 14
		draw_arc(c * K, r * K, 0, TAU, 128, ring, 6.0 * K, true)
		r += 14.0
	draw_circle(c * K, 66.0 * K, Color(1, 1, 1, 0.13))
	draw_circle(c * K, 60.0 * K, Color("#f6c945"))
	var ink := Color("#2c2f66")
	_text(_font_sans, Vector2(c.x - 60, c.y - 3), "이모지", HORIZONTAL_ALIGNMENT_CENTER, 120, 15.0, ink)
	_text(_font_sans, Vector2(c.x - 60, c.y + 15), "마스터즈", HORIZONTAL_ALIGNMENT_CENTER, 120, 15.0, ink)


## UV 아래에서만 빛나는 정품 인장. 투명 배경에 인장만 그린다 (uv 오류 가품이면 비움).
func _draw_seal() -> void:
	if card.has_err("uv"):
		return
	var text := "✓ 정품 인증"
	var fs := 12.0
	var w := _text_width(_font_sans, text, fs) + 20.0
	var r := Rect2(CardLayout.W * 0.5 - w * 0.5, CardLayout.H - 24.0 - 24.0, w, 24.0)
	var col := Color("#b9ff4a")
	_round_rect(r, 12.0, Color(col, 0.0), 2.0, col)
	_text(_font_sans, Vector2(r.position.x, r.position.y + 16.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)
