extends Control
## 개발용 메뉴 (메인 씬 아님). 에디터에서 이 씬을 열고 F6으로 실행한다.

func _ready() -> void:
	theme = Theme.new()
	theme.default_font = GameFonts.sans(600)
	theme.default_font_size = 26
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.add_theme_constant_override("separation", 18)
	add_child(v)
	var title := Label.new()
	title.text = "개발용 메뉴"
	title.add_theme_font_override("font", GameFonts.sans(800))
	title.add_theme_font_size_override("font_size", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	for b in [["게임", "res://scenes/game.tscn"], ["카드 감정 시뮬레이터", "res://scenes/card_simulator.tscn"], ["3D 카드 확인 화면", "res://tests/card_view_test.tscn"]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(420, 64)
		var path: String = b[1]
		btn.pressed.connect(func() -> void: get_tree().change_scene_to_file(path))
		v.add_child(btn)
	v.reset_size()
	v.position = (Vector2(1920, 1080) - v.size) * 0.5
