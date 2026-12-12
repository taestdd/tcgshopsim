class_name Shortcuts
extends RefCounted
## 게임 단축키. 동작 이름으로 Godot 입력 맵(InputMap)에 등록한다 (나중에 설정 화면에서 키를 바꿀 수 있게).
## 키는 글자가 아니라 물리 위치(physical_keycode)로 받는다: 한/영 전환 상태와 상관없이 Q·W·E가 그대로 동작한다.
## 오른손은 마우스, 왼손은 키보드 왼쪽만으로 감정부터 흥정까지 끝나게 배치했다.

## [동작, 키 목록, 배지 글자, 설명, 묶음]
const TABLE := [
	["sc_loupe_hold", [KEY_SPACE], "Space", "누르는 동안 루페", "감정"],
	["sc_loupe", [KEY_Q], "Q", "루페 켜고 끄기", "감정"],
	["sc_uv", [KEY_W], "W", "UV 라이트 켜고 끄기", "감정"],
	["sc_flip", [KEY_E], "E", "뒤집기", "감정"],
	["sc_front", [KEY_R], "R", "정면 복귀", "감정"],
	["sc_tilt_up", [KEY_UP], "↑", "위쪽으로 깊게 기울이기 (누르는 동안)", "감정"],
	["sc_tilt_down", [KEY_DOWN], "↓", "아래쪽으로 깊게 기울이기 (누르는 동안)", "감정"],
	["sc_tilt_left", [KEY_LEFT], "←", "왼쪽으로 깊게 기울이기 (누르는 동안)", "감정"],
	["sc_tilt_right", [KEY_RIGHT], "→", "오른쪽으로 깊게 기울이기 (누르는 동안)", "감정"],
	["sc_grade_1", [KEY_1, KEY_KP_1], "1", "등급 S", "매입"],
	["sc_grade_2", [KEY_2, KEY_KP_2], "2", "등급 A", "매입"],
	["sc_grade_3", [KEY_3, KEY_KP_3], "3", "등급 B", "매입"],
	["sc_grade_4", [KEY_4, KEY_KP_4], "4", "등급 C", "매입"],
	["sc_grade_5", [KEY_5, KEY_KP_5], "5", "등급 D", "매입"],
	["sc_quick_1", [KEY_Z], "Z", "희망가 50%", "매입"],
	["sc_quick_2", [KEY_X], "X", "희망가 70%", "매입"],
	["sc_quick_3", [KEY_C], "C", "희망가 90%", "매입"],
	["sc_quick_4", [KEY_V], "V", "희망가 100%", "매입"],
	["sc_focus_offer", [KEY_TAB], "Tab", "매입가 입력칸으로", "매입"],
	["sc_confirm", [KEY_ENTER, KEY_KP_ENTER], "Enter", "제시하기 · 판매하기 · 가게 열기 · 영업 시작 · 다시 하기", "공통"],
	["sc_fake", [KEY_F], "F", "가품이에요", "매입"],
	["sc_reject", [KEY_BACKSPACE], "⌫", "돌려보내기 · 안 팔아요", "공통"],
	["sc_hold", [KEY_H], "H", "정가는 지킬게요", "판매"],
	["sc_book", [KEY_B], "B", "시세표 책자 (지금 카드 번호로 이동)", "창"],
	["sc_rules", [KEY_G], "G", "감정 규칙서", "창"],
	["sc_shelf", [KEY_T], "T", "진열대·재고", "창"],
	["sc_close", [KEY_ESCAPE], "Esc", "닫기: 창 → 맨 앞 팝오버 → 루페", "창"],
	["sc_help", [KEY_F1, KEY_SLASH], "F1", "단축키 도움말", "창"],
]

const GROUPS := ["감정", "매입", "판매", "공통", "창"]


## 입력 맵에 등록한다. 이미 있는 동작은 건드리지 않는다 (사용자가 바꾼 키 보존).
static func install() -> void:
	for row in TABLE:
		var action: String = row[0]
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in row[1]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)


## 버튼 배지에 쓸 글자
static func badge(action: String) -> String:
	for row in TABLE:
		if row[0] == action:
			return row[2]
	return ""
