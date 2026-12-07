extends Control
## 2단계 확인용: 3D 카드를 직접 돌려 보는 화면.
##   godot --path . res://tests/card_view_test.tscn
## 키: R 새 정품, F 새 가품, D 기본 예시 카드, L 루페, U UV, Space 뒤집기, 0 정면, G 결함 위치 표시, H 호버 기울기
##
## 스크린샷 모드 (자동 확인용, 상태별로 PNG를 저장하고 끝남):
##   godot --path . res://tests/card_view_test.tscn -- --shots=/절대/경로/폴더

var view: CardView
var info: Label
var help: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#c8915f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	view = preload("res://scenes/card_view.tscn").instantiate()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_left = 360
	view.offset_right = -360
	view.offset_top = 90
	view.offset_bottom = -90
	add_child(view)

	var bar := HBoxContainer.new()
	bar.position = Vector2(24, 20)
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	for b in [["새 정품 R", func() -> void: _new_card(false)], ["새 가품 F", func() -> void: _new_card(true)], ["예시 D", _demo],
			["루페 L", func() -> void: view.set_loupe(not view.loupe_on)], ["UV U", func() -> void: view.set_uv(not view.uv_on)],
			["뒤집기 Space", view.flip], ["정면 0", view.reset_view], ["결함 위치 G", func() -> void: view.set_debug(not view.debug_on)],
			["호버 기울기 H", func() -> void: view.hover_tilt = not view.hover_tilt]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(b[1])
		bar.add_child(btn)

	info = Label.new()
	info.position = Vector2(24, 1000)
	info.add_theme_font_size_override("font_size", 22)
	add_child(info)
	help = Label.new()
	help.position = Vector2(24, 80)
	help.size = Vector2(320, 700)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 18)
	add_child(help)
	view.tilt_changed.connect(_on_tilt)

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots(arg.trim_prefix("--shots="))
			return
	_demo()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_R: _new_card(false)
		KEY_F: _new_card(true)
		KEY_D: _demo()
		KEY_L: view.set_loupe(not view.loupe_on)
		KEY_U: view.set_uv(not view.uv_on)
		KEY_SPACE: view.flip()
		KEY_0: view.reset_view()
		KEY_G: view.set_debug(not view.debug_on)
		KEY_H: view.hover_tilt = not view.hover_tilt


func _on_tilt(t: Dictionary) -> void:
	var sc := "없음"
	if t.scratch != null:
		var d: float = t.scratch.dark
		var l: float = t.scratch.light
		sc = "안 보임" if maxf(d, l) < 0.01 else ("어둡게 %d%%" % int(d * 100) if d >= l else "밝게 %d%%" % int(l * 100))
	info.text = "%s · 기울기 방향 %s · 강도 %d%% · 스크래치 %s" % ["앞면" if t.face == "front" else "뒷면", _dir_text(t), int(t.strength * 100), sc]


func _show(c: CardInstance) -> void:
	view.set_card(c)
	var lines := PackedStringArray()
	var def := c.definition()
	lines.append("%s %s  %s" % [def.emoji, def.name, c.shown_number()])
	lines.append("실제 등급 %s (결함 %d개)%s" % [c.grade, c.defect_count(), "  · 가품 " + ", ".join(c.errs) if c.fake else ""])
	lines.append("앞 까짐 %d, 뒤 까짐 %d" % [c.front_wear.size(), c.back_wear.size()])
	if not c.front_scratch.is_empty():
		lines.append("앞 스크래치 phi %d°" % int(rad_to_deg(c.front_scratch.phi)))
	if not c.back_scratch.is_empty():
		lines.append("뒤 스크래치 phi %d°" % int(rad_to_deg(c.back_scratch.phi)))
	if not c.crease.is_empty():
		lines.append("구김 %d°" % int(c.crease.angle))
	if c.center != 0:
		lines.append("센터링 %s 쏠림" % ("왼쪽" if c.center < 0 else "오른쪽"))
	help.text = "\n".join(lines) + "\n\n왼쪽 드래그로 돌리기\n휠로 확대/축소"


func _new_card(fake: bool) -> void:
	_show(GameState.factory.make_card(fake))


## 시뮬레이터 기본 카드와 같은 예시: 1탄 26번, 스크래치(phi 0°), 구김 -28°, 앞면 까짐 2개
func demo_card() -> CardInstance:
	return CardInstance.from_dict({
		"set": 1, "no": 26,
		"front": {"wear": [{"side": 0, "t": 1.0, "len": 14, "depth": 4}, {"side": 3, "t": 0.55, "len": 18, "depth": 3}],
			"scratch": {"x": 60, "y": 120, "angle": -20, "phi": 0.0, "seed": 1234}},
		"back": {"wear": [{"side": 2, "t": 0.3, "len": 16, "depth": 3}], "scratch": null},
		"crease": {"angle": -28, "offset": 20}, "center": -1})


func _demo() -> void:
	_show(demo_card())


# ---- 스크린샷 모드 ----

## 기울기 방향 theta(면 좌표, 0 = 오른쪽 가장자리가 멀어짐)로 deg만큼 기울인 자세
func tilt_pose(theta_deg: float, deg: float, back := false) -> Quaternion:
	var th := deg_to_rad(theta_deg)
	var q := Quaternion(Vector3(sin(th), cos(th), 0).normalized(), deg_to_rad(deg))
	return q * Quaternion(Vector3.UP, PI) if back else q


func _snap(dir: String, name: String, frames := 6) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := dir.path_join(name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("[shot] %s  %s" % [name, info.text])


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var c := demo_card()
	_show(c)
	await view.card3d.faces_ready
	await _snap(dir, "01_front")

	view.card3d.set_pose_immediate(tilt_pose(0, 32))
	await _snap(dir, "02_tilt_phi_dark")
	view.card3d.set_pose_immediate(tilt_pose(180, 32))
	await _snap(dir, "03_tilt_opposite_light")
	view.card3d.set_pose_immediate(tilt_pose(90, 32))
	await _snap(dir, "04_tilt_side_hidden")
	view.card3d.set_pose_immediate(tilt_pose(0, 12))
	await _snap(dir, "05_tilt_shallow_hidden")

	view.card3d.set_pose_immediate(Quaternion.IDENTITY)
	view.set_loupe(true)
	view.force_loupe_point(view.card_point_to_screen(Vector2(190, 4)))
	await _snap(dir, "06_loupe_corner_wear")
	view.force_loupe_point(view.card_point_to_screen(Vector2(80, 120)))
	await _snap(dir, "07_loupe_center")
	view.set_loupe(false)
	view.force_loupe_point(null)

	view.card3d.set_pose_immediate(Quaternion(Vector3.UP, PI))
	await _snap(dir, "08_back")
	view.set_uv(true)
	await _snap(dir, "09_back_uv_genuine")
	view.card3d.set_pose_immediate(Quaternion.IDENTITY)
	await _snap(dir, "10_front_uv")
	view.set_uv(false)

	view.set_debug(true)
	await _snap(dir, "11_debug")
	view.set_debug(false)

	var f := CardInstance.from_dict({"set": 2, "no": 5, "errs": ["num", "sym", "font", "rar", "holo", "uv"],
		"fake_no": "033/030", "fake_rarity": "SR", "center": 1})
	_show(f)
	await view.card3d.faces_ready
	await _snap(dir, "12_fake_front")
	view.card3d.set_pose_immediate(Quaternion(Vector3.UP, PI))
	view.set_uv(true)
	await _snap(dir, "13_fake_back_uv")
	view.set_uv(false)

	view.card3d.set_pose_immediate(Quaternion(Vector3(1, 1, 0).normalized(), deg_to_rad(55)))
	await _snap(dir, "14_edge_angle")
	get_tree().quit()


func _dir_text(t: Dictionary) -> String:
	return "-" if t.strength < 0.01 else "%d°" % int(round(t.theta_deg))
