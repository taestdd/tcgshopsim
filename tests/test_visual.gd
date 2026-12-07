extends Control
## 6단계 검증 (화면 필요): 결함이 정해진 조건에서만 보이는지 픽셀로 비교하고, 조작(드래그·뒤집기·팝오버·시뮬레이터)을 가짜 입력으로 확인한다.
## 실행 (창이 잠깐 뜸): godot --path . --resolution 1600x900 res://tests/test_visual.tscn
## 실패가 있으면 종료 코드 1.

const VIEW := Vector2(640, 640)

var view: CardView
var _fails := 0
var _checks := 0


func _ready() -> void:
	view = preload("res://scenes/card_view.tscn").instantiate()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	view.position = Vector2.ZERO
	view.size = VIEW
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	_checks += 1
	print(("  OK   " if ok else "  실패 ") + what)
	if not ok:
		_fails += 1


func _run() -> void:
	await _frames(5)
	await test_wear_only_in_loupe()
	await test_scratch_angles()
	await test_crease_mirrored()
	await test_uv_seal()
	await test_fake_marks()
	await test_drag_flip_reset()
	await test_popovers()
	await test_simulator()
	print("\n%d개 확인, 실패 %d개" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


# =====================================================================
# 도우미
# =====================================================================

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


## 커먼 카드 (홀로 애니메이션이 없어 시간에 따라 바뀌지 않음)
func card(extra := {}) -> CardInstance:
	var d := {"set": 1, "no": 5}
	d.merge(extra, true)
	return CardInstance.from_dict(d)


func put(c: CardInstance, pose := Quaternion.IDENTITY) -> void:
	view.set_card(c)
	await view.card3d.faces_ready
	view.card3d.set_pose_immediate(pose)
	await _frames(4)


func shot() -> Image:
	return view._vp.get_texture().get_image()


func loupe_shot() -> Image:
	return view._loupe_vp.get_texture().get_image()


func tilt(theta_deg: float, deg: float, back := false) -> Quaternion:
	var th := deg_to_rad(theta_deg)
	var q := Quaternion(Vector3(sin(th), cos(th), 0).normalized(), deg_to_rad(deg))
	return q * Quaternion(Vector3.UP, PI) if back else q


## 두 이미지 차이: n 다른 픽셀 수, dl 밝기 차 평균(b-a), 중심, 주축 각도(도)
func diff(a: Image, b: Image, thr := 0.05) -> Dictionary:
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var da := a.get_data()
	var db := b.get_data()
	var w := a.get_width()
	var n := 0
	var dl := 0.0
	var sx := 0.0
	var sy := 0.0
	var pts: Array[Vector2] = []
	for i in range(0, da.size(), 4):
		var la := (da[i] * 0.3 + da[i + 1] * 0.59 + da[i + 2] * 0.11) / 255.0
		var lb := (db[i] * 0.3 + db[i + 1] * 0.59 + db[i + 2] * 0.11) / 255.0
		var dc := maxf(absf(da[i] - db[i]), maxf(absf(da[i + 1] - db[i + 1]), absf(da[i + 2] - db[i + 2]))) / 255.0
		if dc > thr:
			n += 1
			dl += lb - la
			var p := Vector2((i / 4) % w, (i / 4) / w)
			sx += p.x
			sy += p.y
			pts.append(p)
	var out := {"n": n, "dl": dl / maxf(1, n), "c": Vector2(sx, sy) / maxf(1, n), "angle": 0.0}
	if n > 10:
		var c: Vector2 = out.c
		var xx := 0.0
		var yy := 0.0
		var xy := 0.0
		for p in pts:
			var d := p - c
			xx += d.x * d.x
			yy += d.y * d.y
			xy += d.x * d.y
		out.angle = rad_to_deg(0.5 * atan2(2.0 * xy, xx - yy))
	return out


# =====================================================================
# 결함이 보이는 조건
# =====================================================================

func test_wear_only_in_loupe() -> void:
	print("[까짐: 루페 안에서만]")
	var clean := card()
	var worn := card({"front": {"wear": [{"side": 0, "t": 1.0, "len": 22, "depth": 5}, {"side": 3, "t": 0.5, "len": 22, "depth": 5}]}})
	await put(clean)
	var a := shot()
	await put(worn)
	var b := shot()
	check(diff(a, b).n == 0, "루페 밖(맨눈)에서는 까짐 픽셀이 0개")
	view.set_loupe(true)
	view.force_loupe_point(view.card_point_to_screen(Vector2(196, 3)))
	await put(clean)
	var la := loupe_shot()
	await put(worn)
	var lb := loupe_shot()
	var d := diff(la, lb)
	check(d.n > 150 and d.dl > 0.0, "루페 안에서는 하얀 까짐이 보임 (%d픽셀, 밝기 %+.2f)" % [d.n, d.dl])
	view.set_loupe(false)
	view.force_loupe_point(null)


func test_scratch_angles() -> void:
	print("[스크래치: 정해진 방향으로 깊게 기울일 때만]")
	var clean := card()
	var sc := card({"front": {"scratch": {"x": 60, "y": 120, "angle": -20, "phi": 0.0, "seed": 1234}}})
	var dl_by := {}
	var cases := [["정면", Quaternion.IDENTITY, "none"], ["phi 방향 32°", tilt(0, 32), "dark"], ["반대 방향 32°", tilt(180, 32), "light_on_cream"],
		["옆 방향(90°) 32°", tilt(90, 32), "none"], ["phi 방향 얕게 12°", tilt(0, 12), "none"]]
	for cs in cases:
		await put(clean, cs[1])
		var a := shot()
		await put(sc, cs[1])
		var d := diff(a, shot())
		dl_by[cs[2]] = d.dl
		match cs[2]:
			"none": check(d.n < 5, "%s: 안 보임 (%d픽셀)" % [cs[0], d.n])
			"dark": check(d.n > 80 and d.dl < -0.05, "%s: 어둡게 보임 (%d픽셀, 밝기 %+.2f)" % [cs[0], d.n, d.dl])
			"light_on_cream":   # 밝은 크림색 위의 흰 선이라 평균 밝기 변화는 작다: 보이되 어두워지지는 않는지
				check(d.n > 80 and d.dl > -0.03, "%s: 보이고 어두워지지 않음 (%d픽셀, 밝기 %+.2f)" % [cs[0], d.n, d.dl])
	check(dl_by.light_on_cream - dl_by.dark > 0.08, "앞면: 반대 방향이 phi 방향보다 밝음 (%+.2f vs %+.2f)" % [dl_by.light_on_cream, dl_by.dark])
	# 남색 뒷면: 어두운 스크래치는 흰 테두리 하이라이트가 있어 평균은 비슷하다. 반대 방향이 분명히 더 밝아야 한다.
	var back_sc := card({"back": {"scratch": {"x": 60, "y": 120, "angle": -20, "phi": 0.0, "seed": 1234}}})
	var bd := {}
	for cs in [["뒷면 phi 방향", tilt(0, 32, true), "dark"], ["뒷면 반대 방향", tilt(180, 32, true), "light"], ["뒷면 정면", tilt(0, 0, true), "none"], ["뒷면 옆 방향", tilt(90, 32, true), "none"]]:
		await put(clean, cs[1])
		var a := shot()
		await put(back_sc, cs[1])
		var d := diff(a, shot())
		bd[cs[2]] = d
		if cs[2] == "none":
			check(d.n < 5, "%s: 안 보임 (%d픽셀)" % [cs[0], d.n])
		else:
			check(d.n > 80, "%s: 보임 (%d픽셀, 밝기 %+.2f)" % [cs[0], d.n, d.dl])
	check(bd.light.dl - bd.dark.dl > 0.04, "뒷면: 반대 방향이 phi 방향보다 밝음 (%+.2f vs %+.2f)" % [bd.light.dl, bd.dark.dl])


func test_crease_mirrored() -> void:
	print("[구김: 데이터대로, 뒷면은 좌우 반전]")
	var clean := card()
	var cr := card({"crease": {"angle": -28, "offset": 20}})
	var back := Quaternion(Vector3.UP, PI)
	await put(clean)
	var a := shot()
	await put(cr)
	var df := diff(a, shot(), 0.03)
	await put(clean, back)
	var ab := shot()
	await put(cr, back)
	var db := diff(ab, shot(), 0.03)
	var cx := VIEW.x * 0.5
	check(df.n > 500 and db.n > 500, "앞뒤 모두 맨눈에 은은하게 보임 (앞 %d, 뒤 %d픽셀)" % [df.n, db.n])
	check(absf((df.c.x - cx) + (db.c.x - cx)) < 12.0, "뒷면 위치는 좌우 반전 (앞 중심 %+.0f, 뒤 %+.0f)" % [df.c.x - cx, db.c.x - cx])
	check(absf(df.angle + db.angle) < 8.0 and absf(df.angle) > 10.0, "뒷면 각도는 좌우 반전 (앞 %.0f°, 뒤 %.0f°)" % [df.angle, db.angle])
	# 다른 각도면 다른 띠
	await put(card({"crease": {"angle": 52, "offset": -20}}))
	var d2 := diff(a, shot(), 0.03)
	check(signf(d2.angle) != signf(df.angle), "각도를 바꾸면 띠 방향도 바뀜 (%.0f° vs %.0f°)" % [d2.angle, df.angle])


func _green(img: Image) -> int:
	img.convert(Image.FORMAT_RGBA8)
	var d := img.get_data()
	var n := 0
	for i in range(0, d.size(), 4):
		if d[i + 1] > 200 and d[i] > 140 and d[i] < 235 and d[i + 2] < 140:
			n += 1
	return n


func test_uv_seal() -> void:
	print("[UV: 정품 뒷면에만 인장]")
	var back := Quaternion(Vector3.UP, PI)
	view.set_uv(true)
	await put(card(), back)
	var g := _green(shot())
	await put(card({"errs": ["uv"]}), back)
	var f := _green(shot())
	await put(card(), Quaternion.IDENTITY)
	var front := _green(shot())
	view.set_uv(false)
	await put(card(), back)
	var off := _green(shot())
	check(g > 200, "정품 뒷면 + UV: 인장이 빛남 (%d픽셀)" % g)
	check(f < 5, "uv 오류 가품: 인장 없음 (%d픽셀)" % f)
	check(front < 5 and off < 5, "앞면이거나 UV를 끄면 인장이 안 보임 (%d, %d)" % [front, off])


func test_fake_marks() -> void:
	print("[가품 오류 6종이 카드에 표시]")
	await put(card())
	var a := shot()
	for e in [["num", {"errs": ["num"], "fake_no": "033/030"}], ["sym", {"errs": ["sym"]}], ["font", {"errs": ["font"]}],
			["rar", {"errs": ["rar"], "fake_rarity": "SR"}], ["holo", {"errs": ["holo"]}]]:
		await put(card(e[1]))
		var d := diff(a, shot())
		check(d.n > 30, "%s 오류: 앞면이 정품과 다름 (%d픽셀)" % [e[0], d.n])
	check(view.card3d._mat_front.get_shader_parameter("holo_on") == true, "holo 오류: 커먼인데 홀로 셰이더가 켜짐")
	check(true, "uv 오류: 위 UV 확인에서 인장 없음으로 확인")


# =====================================================================
# 조작
# =====================================================================

func _mouse_button(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	return e


func _mouse_move(pos: Vector2, rel: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	return e


func test_drag_flip_reset() -> void:
	print("[3D 카드 드래그·뒤집기·정면 복귀]")
	await put(card())
	var c := VIEW * 0.5
	view._gui_input(_mouse_button(true, c))
	for i in 10:
		view._gui_input(_mouse_move(c + Vector2(10 * (i + 1), 0), Vector2(10, 0)))
	view._gui_input(_mouse_button(false, c + Vector2(100, 0)))
	var yaw := view.card3d.pose.get_euler().y
	check(absf(yaw - 100 * view.drag_speed) < 0.02, "가로 드래그 100px -> 세로축 회전 %.2f rad" % yaw)
	var pose_after := view.card3d.pose
	await _frames(10)
	check(view.card3d.pose.is_equal_approx(pose_after), "손을 떼면 그 자세로 멈춤")
	view._gui_input(_mouse_button(true, c))
	view._gui_input(_mouse_move(c + Vector2(0, 60), Vector2(0, 60)))
	view._gui_input(_mouse_button(false, c))
	check(absf(view.card3d.pose.get_euler().x) > 0.3, "세로 드래그 -> 가로축 회전")
	view.reset_view()
	await get_tree().create_timer(0.6).timeout
	check(view.card3d.pose.is_equal_approx(Quaternion.IDENTITY) and view.card3d.showing_front(), "정면 복귀")
	view.flip()
	await get_tree().create_timer(0.7).timeout
	check(not view.card3d.showing_front() and absf(absf(view.card3d.pose.get_euler().y) - PI) < 0.05, "뒤집기: 뒷면이 정면을 봄")
	view.flip()
	await get_tree().create_timer(0.7).timeout
	check(view.card3d.showing_front(), "한 번 더 뒤집으면 앞면")
	var d0 := view._dist_target
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	view._gui_input(wheel)
	check(view._dist_target < d0, "휠로 확대")


func test_popovers() -> void:
	print("[팝오버: 동시에 열기·끌기·크기 조절]")
	var layer := Control.new()
	layer.size = Vector2(1920, 1080)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	var a := Popover.new("시세표 책자", UiStyle.BOOK_BLUE, Vector2(720, 800))
	var b := Popover.new("감정 규칙서", UiStyle.BOOK_PURPLE, Vector2(640, 760))
	layer.add_child(a)
	layer.add_child(b)
	a.set_body(Sheets.price_book(1))
	b.set_body(Sheets.rules_book())
	a.open_at(Vector2(40, 110))
	b.open_at(Vector2(800, 140))
	await _frames(3)
	check(a.visible and b.visible, "두 창을 동시에 열 수 있음")
	# 제목줄 끌기
	var start := a.global_position + Vector2(100, 20)
	a._on_header_input(_mouse_button(true, start))
	a._on_header_input(_mouse_move(start + Vector2(150, 60), Vector2(150, 60)))
	a._on_header_input(_mouse_button(false, start + Vector2(150, 60)))
	check(a.position.is_equal_approx(Vector2(190, 170)), "제목줄을 끌면 이동 (%s)" % a.position)
	# 화면 밖으로
	a._on_header_input(_mouse_button(true, a.global_position + Vector2(10, 10)))
	a._on_header_input(_mouse_move(Vector2(5000, 5000), Vector2.ZERO))
	a._on_header_input(_mouse_button(false, Vector2(5000, 5000)))
	check(a.position.x + a.size.x <= 1920.5 and a.position.y <= 1080 - Popover.HEADER_H + 0.5, "화면 밖으로 못 나감 (%s)" % a.position)
	a.open_at(Vector2(40, 110))
	# 크기 조절
	var corner := a.global_position + a.size
	a._on_grip_input(_mouse_button(true, corner))
	a._on_grip_input(_mouse_move(corner + Vector2(-200, -300), Vector2.ZERO))
	a._on_grip_input(_mouse_button(false, corner))
	check(a.size.x < 720 and a.size.y < 800, "손잡이로 크기 줄이기 (%s)" % a.size)
	a._on_grip_input(_mouse_button(true, corner))
	a._on_grip_input(_mouse_move(a.global_position + Vector2(5, 5), Vector2.ZERO))
	a._on_grip_input(_mouse_button(false, corner))
	check(a.size.x >= Popover.MIN_SIZE.x and a.size.y >= Popover.MIN_SIZE.y, "최소 크기 아래로는 안 줄어듦 (%s)" % a.size)
	# 클릭한 창이 맨 앞
	b.open_at(Vector2(60, 130))   # a와 겹치게, b가 위
	await _frames(2)
	var p := a.global_position + Vector2(10, 10)   # a 안이지만 b 밖인 지점 (b는 20px 오른쪽 아래에서 시작)
	a._input(_mouse_button(true, p))
	b._input(_mouse_button(true, p))
	check(a.get_index() > b.get_index(), "클릭한 창이 맨 앞으로")
	layer.queue_free()


func test_simulator() -> void:
	print("[카드 시뮬레이터: 결함·가품 오류 켜고 끄기, 읽기 값]")
	view.visible = false
	var sim: Control = preload("res://scenes/card_simulator.tscn").instantiate()
	sim.size = Vector2(1920, 1080)
	add_child(sim)
	await _frames(6)
	sim._clear_defects()
	await _frames(2)
	var c: CardInstance = sim.card
	check(c.defect_count() == 0 and c.grade == "S", "결함 지우기")
	# 센터링
	sim._center_opt.select(1)
	sim._center_opt.item_selected.emit(1)
	check(c.center == -1 and c.grade == "A", "센터링 쏠림 켜기")
	# 구김
	sim._crease_check.button_pressed = true
	check(not c.crease.is_empty() and c.grade == "B", "구김 켜기")
	# 면마다 까짐 추가·스크래치
	for which in ["front", "back"]:
		var box: VBoxContainer = sim._face_box[which]
		await _frames(1)
		for n in box.get_children():
			if n is Button and n.text.begins_with("+ 까짐"):
				n.pressed.emit()
				break
		await _frames(1)
		box = sim._face_box[which]
		for n in box.get_children():
			if n is CheckBox and n.text == "스크래치":
				n.button_pressed = true
				break
		await _frames(1)
	check(c.front_wear.size() == 1 and c.back_wear.size() == 1 and not c.front_scratch.is_empty() and not c.back_scratch.is_empty(), "앞뒤 까짐 추가, 앞뒤 스크래치 켜기")
	check(c.defect_count() == 6 and c.grade == "D", "결함 6개 -> D등급 (%d, %s)" % [c.defect_count(), c.grade])
	check(sim._grade_label.text == "D등급", "결과 표시 갱신")
	# 가품 오류 6종
	for e in ["num", "sym", "font", "rar", "holo", "uv"]:
		sim._err_checks[e].button_pressed = true
	check(c.errs.size() == 6 and c.fake and sim._grade_label.text == "가품", "가품 오류 6종 켜기")
	for e in ["num", "sym", "font", "rar", "holo", "uv"]:
		sim._err_checks[e].button_pressed = false
	check(c.errs.is_empty() and not c.fake, "가품 오류 끄기")
	# 디버그 표시와 읽기 값
	sim._view_btn.debug.button_pressed = true
	sim.view.card3d.set_pose_immediate(tilt(0, 30))
	await _frames(4)
	check(sim.view.card3d.debug_on, "결함 위치 표시 켜기")
	check(sim._readout.text.contains("기울기 방향") and sim._readout.text.contains("강도") and sim._readout.text.contains("스크래치"), "읽기 값: %s" % sim._readout.text)
	sim.queue_free()
	view.visible = true
