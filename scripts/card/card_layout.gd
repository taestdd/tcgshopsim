class_name CardLayout
extends RefCounted
## 카드 면 레이아웃 상수. 좌표는 프로토타입과 같은 "카드 단위"(폭 200, 높이 280).
## 면 텍스처를 그리는 쪽(CardFaceDrawer)과 셰이더(홀로 영역)가 같은 값을 쓴다.

const W := 200.0
const H := 280.0
## 텍스처 해상도 배율 (카드 단위 1 = 픽셀 TEX_SCALE). 루페 2.4배에서도 또렷하게.
const TEX_SCALE := 3.0
const TEX_SIZE := Vector2i(600, 840)

## 실제 카드 크기 (미터). 63 x 88 mm, 두께 0.3 mm
const MESH_W := 0.063 * 10.0   ## 화면에서 다루기 쉽게 10배 (0.63 x 0.88 단위)
const MESH_H := 0.088 * 10.0
const MESH_THICK := 0.0003 * 10.0
const MESH_RADIUS := MESH_W * (12.0 / W)

const INNER_TOP := 10.0
const INNER_BOTTOM := 10.0
const PAD_X := 10.0
const PAD_Y := 8.0
const NAME_H := 20.0
const ART_MARGIN := 6.0
const FOOT_H := 18.0
const BRAND_H := 13.0


## 센터링에 따른 안쪽 프레임 좌우 여백 (정상 10/10, 쏠림 4/18)
static func side_margins(center: int) -> Vector2:
	match center:
		-1: return Vector2(4, 18)
		1: return Vector2(18, 4)
	return Vector2(10, 10)


static func inner_rect(center: int) -> Rect2:
	var m := side_margins(center)
	return Rect2(m.x, INNER_TOP, W - m.x - m.y, H - INNER_TOP - INNER_BOTTOM)


static func art_rect(center: int) -> Rect2:
	var r := inner_rect(center)
	var top := r.position.y + PAD_Y + NAME_H + ART_MARGIN
	var bottom := r.end.y - PAD_Y - BRAND_H - FOOT_H - ART_MARGIN
	return Rect2(r.position.x + PAD_X, top, r.size.x - PAD_X * 2.0, bottom - top)
