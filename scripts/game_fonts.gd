class_name GameFonts
extends RefCounted
## 게임에서 쓰는 폰트. 본문은 프로젝트에 넣은 Pretendard(가변 폰트, SIL OFL)이고,
## Pretendard에 없는 기호(✓ ★ ✦ 등)는 시스템 폰트로 넘어간다.
## 가품 서체 오류용 세리프는 나눔명조(SIL OFL)에 기울임을 준 것이다.

const SANS_PATH := "res://fonts/pretendard/PretendardVariable.ttf"
const SERIF_PATH := "res://fonts/nanum_myeongjo/NanumMyeongjo-Regular.ttf"

static var _sans_cache: Dictionary = {}
static var _serif: Font
static var _symbol_fallback: SystemFont


## weight: 100~900 (Pretendard 가변 축 wght)
static func sans(weight := 400) -> Font:
	if _sans_cache.has(weight):
		return _sans_cache[weight]
	var f := FontVariation.new()
	f.base_font = _base_sans()
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	_sans_cache[weight] = f
	return f


static func serif_italic() -> Font:
	if _serif == null:
		var serif: FontFile = load(SERIF_PATH)
		var slanted := FontVariation.new()
		slanted.base_font = serif
		slanted.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
		_serif = slanted
	return _serif


static func _base_sans() -> Font:
	var base: FontFile = load(SANS_PATH)
	if _symbol_fallback == null:
		_symbol_fallback = SystemFont.new()
		_symbol_fallback.font_names = PackedStringArray(["Apple SD Gothic Neo", "Apple Symbols", "Noto Sans Symbols 2", "Segoe UI Symbol", "sans-serif"])
		if not base.fallbacks.has(_symbol_fallback):
			base.fallbacks = [_symbol_fallback]
	return base
