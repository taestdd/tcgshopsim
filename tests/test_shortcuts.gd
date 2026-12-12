extends Control
## 단축키 검증 (창이 잠깐 뜸): 실제 키 입력을 엔진 입력 경로로 넣어 게임 화면이 반응하는지 본다.
## 키 이벤트에는 물리 키만 넣는다 (한글 입력 상태처럼 글자 키코드가 없어도 동작하는지).
##   godot --path . --resolution 1600x900 res://tests/test_shortcuts.tscn

var game: Control
var day: Day
var _fails := 0
var _checks := 0


func _ready() -> void:
	game = preload("res://scenes/game.tscn").instantiate()
	add_child(game)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	_checks += 1
	print(("  OK   " if ok else "  실패 ") + what)
	if not ok:
		_fails += 1


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _key(k: Key, pressed: bool, unicode := 0) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = pressed
	e.unicode = unicode
	Input.parse_input_event(e)


func press(k: Key, unicode := 0) -> void:
	_key(k, true, unicode)
	await _frames(2)
	_key(k, false)
	await _frames(2)


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func card(extra := {}) -> CardInstance:
	var d := {"set": 1, "no": 5, "front": {"scratch": {"x": 60, "y": 120, "angle": -20, "phi": 0.0, "seed": 7}}}
	d.merge(extra, true)
	return CardInstance.from_dict(d)


## 손님을 내보낸다 (시계는 멈춰 두고 결과 표시 시간만 흘려보냄)
func finish_customer() -> void:
	day.step(float(GameData.rules.day.ending_seconds) + 0.1)
	await _frames(3)


## --key-shots=폴더 를 주면 확인용 화면을 저장한다
func _snap(name: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--key-shots="):
			var dir := arg.trim_prefix("--key-shots=")
			DirAccess.make_dir_recursive_absolute(dir)
			await _frames(6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


func _run() -> void:
	await _frames(5)
	GameState.time_scale = 0.0   # 손님은 테스트가 직접 세운다
	day = GameState.day
	var cv: CardView = game.desk.card_view
	var panel: NegotiationPanel = game.panel

	print("[진행]")
	await press(KEY_ENTER)
	check(day.phase == "prep" and game._modal_kind == "shelf", "Enter: 시작 창 '가게 열기' -> 준비, 진열대 창")
	await press(KEY_T)
	check(not game.modal.visible, "T: 진열대 창 닫기")
	await press(KEY_T)
	check(game.modal.visible and game._modal_kind == "shelf", "T: 진열대 창 열기")
	await press(KEY_ENTER)
	check(day.phase == "open" and not game.modal.visible, "Enter: 준비 단계에서 영업 시작")

	print("[감정 도구]")
	var c := card()
	day.begin_seller("novice", c)
	await _frames(4)
	await _snap("badges")
	await press(KEY_Q)
	check(cv.loupe_on, "Q: 루페 켜기")
	await press(KEY_Q)
	check(not cv.loupe_on, "Q: 루페 끄기")
	_key(KEY_SPACE, true)
	await _frames(3)
	check(cv.loupe_hold and cv.loupe_active(), "Space 누르는 동안 루페")
	_key(KEY_SPACE, false)
	await _frames(3)
	check(not cv.loupe_active(), "Space 떼면 루페 꺼짐")
	await press(KEY_W)
	check(cv.uv_on, "W: UV 켜기")
	await press(KEY_W)
	check(not cv.uv_on, "W: UV 끄기")
	await press(KEY_E)
	await wait(0.7)
	check(not cv.card3d.showing_front(), "E: 뒤집기")
	cv.card3d.rotate_by(0.3, 0.2)   # 비스듬하게
	await press(KEY_R)
	await wait(0.6)
	var tr: Dictionary = cv.card3d.tilt_info(cv.camera_position())
	check(tr.strength < 0.03 and not cv.card3d.showing_front(), "R: 지금 보이는 면(뒷면)을 똑바로 (강도 %d%%)" % [tr.strength * 100])
	await press(KEY_E)
	await wait(0.7)
	check(cv.card3d.showing_front(), "E 한 번 더: 앞면")
	_key(KEY_RIGHT, true)
	await wait(0.5)
	var t: Dictionary = cv.card3d.tilt_info(cv.camera_position())
	check(t.strength > 0.85 and absf(t.theta_deg) < 5 and t.scratch.dark > 0.5, "→ 누르는 동안: 오른쪽으로 깊게 기울어 phi 0° 스크래치가 보임 (방향 %d°, 강도 %d%%)" % [t.theta_deg, t.strength * 100])
	_key(KEY_UP, true)
	await wait(0.5)
	t = cv.card3d.tilt_info(cv.camera_position())
	check(absf(t.theta_deg + 45) < 6, "↑ + → 같이: 대각선 (방향 %d°)" % t.theta_deg)
	_key(KEY_UP, false)
	_key(KEY_RIGHT, false)
	await wait(0.6)
	t = cv.card3d.tilt_info(cv.camera_position())
	check(t.strength < 0.1, "방향키 떼면 원래 자세로 (강도 %d%%)" % [t.strength * 100])

	print("[창]")
	await press(KEY_B)
	await _frames(3)
	var hl: Control = game.book_pop.body.get_child(0).get_meta("highlight", null) if game.book_pop.body.get_child_count() > 0 else null
	await _snap("book_jump")
	check(game.book_pop.visible and hl != null and (hl as Label).text.contains("005"), "B: 시세표가 지금 카드 번호(005)를 강조해서 열림")
	await press(KEY_G)
	check(game.rules_pop.visible, "G: 감정 규칙서")
	await press(KEY_ESCAPE)
	check(not game.rules_pop.visible and game.book_pop.visible, "Esc: 맨 앞(규칙서)부터 닫힘")
	await press(KEY_ESCAPE)
	check(not game.book_pop.visible, "Esc: 다음 팝오버(시세표) 닫힘")
	await press(KEY_Q)
	await press(KEY_ESCAPE)
	check(not cv.loupe_on, "Esc: 팝오버가 없으면 고정 루페를 끔")
	await press(KEY_F1)
	check(game.modal.visible and game._modal_kind == "help", "F1: 단축키 도움말")
	await _snap("help")
	await press(KEY_ESCAPE)
	check(not game.modal.visible, "Esc: 도움말 닫기")

	print("[매입]")
	await press(KEY_3)
	check(day.tag == "B", "3: 등급 B")
	await press(KEY_Z)
	check(panel.offer_value() == GameData.round_price(int(day.cust.ask) * 0.5), "Z: 희망가 50%% 넣기 (%d)" % panel.offer_value())
	await press(KEY_TAB)
	check(panel.offer_has_focus(), "Tab: 매입가 입력칸으로")
	await press(KEY_1, "1".unicode_at(0))
	check(day.tag == "B" and panel.offer_value() == 1, "입력칸에서 1은 글자로 들어가고 등급을 바꾸지 않음 (값 %d)" % panel.offer_value())
	await press(KEY_ESCAPE)
	check(not panel.offer_has_focus(), "Esc: 입력칸에서 빠져나옴")
	await press(KEY_V)
	var cash0 := day.cash
	await press(KEY_ENTER)
	check(day.cust.state == "ending" and day.inv.has(c) and day.cash < cash0, "V + Enter: 희망가 100%로 제시 -> 매입")
	await finish_customer()

	day.begin_seller("novice", card())
	await _frames(3)
	await press(KEY_BACKSPACE)
	check(day.cust.result == "돌려보냈어요.", "⌫: 돌려보내기")
	await finish_customer()

	var fk := card({"errs": ["uv"]})
	day.begin_seller("scam", fk)
	await _frames(3)
	await press(KEY_F)
	check(day.st.caught == 1, "F: 가품이에요 (적발)")
	await finish_customer()

	print("[판매]")
	c.shelf = true
	c.price = GameData.round_price(c.value())
	day.begin_buyer("novice", c)
	await _frames(3)
	cash0 = day.cash
	await press(KEY_ENTER)
	check(day.cash == cash0 + c.price and not day.inv.has(c), "Enter: 판매하기")
	await finish_customer()

	var it := card({"no": 6})
	it.tag = "S"
	it.shelf = true
	it.price = GameData.round_price(it.base() * 1.1)
	day.inv.append(it)
	day.begin_buyer("normal", it)
	await _frames(3)
	await press(KEY_H)
	check(day.cust.state == "ending" and (day.cust.result.begins_with("손님이 정가") or day.cust.result.ends_with("팔았어요.")), "H: 정가는 지킬게요 (%s)" % day.cust.result)
	await finish_customer()
	day.begin_buyer("novice", it)
	await _frames(3)
	if day.cust.state == "active":
		await press(KEY_BACKSPACE)
		check(day.cust.result == "판매를 거절했어요.", "⌫: 안 팔아요")
		await finish_customer()

	print("[손님이 없을 때 감정 키]")
	print("  (확인용) 손님=%s 카드 있음=%s 루페=%s" % ["없음" if day.cust.is_empty() else day.cust.state, game.desk.has_card(), cv.loupe_on])
	await press(KEY_Q)
	check(not cv.loupe_on, "카드가 없으면 Q는 아무 일도 안 함")

	print("\n%d개 확인, 실패 %d개" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
