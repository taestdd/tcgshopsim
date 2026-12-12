class_name CardView
extends Control
## 감정 책상 가운데의 3D 카드 영역. 2D 화면에 SubViewport로 끼워 넣는다.
## 조작: 왼쪽 드래그 = 회전(손 떼면 그 자세 유지), 휠 = 확대/축소,
##       루페 = 커서를 따라다니는 원형 확대창(까짐은 여기서만 보임), UV = 보라 조명 + 정품 인장.

signal tilt_changed(info: Dictionary)

const CARD_3D_SCENE := preload("res://scenes/card_3d.tscn")
const LOUPE_SHADER := preload("res://shaders/loupe_mask.gdshader")
const LOUPE_LAYER := 2          ## 루페 카메라에만 켜는 렌더 레이어 번호 (셰이더 LOUPE_LAYER_BIT = 1 << (2-1))

@export var hover_tilt := false        ## 마우스를 올리면 살짝 기울어지는 웹 방식 (요청서 열린 질문, 기본 꺼짐)
@export var hover_tilt_deg := 16.0
@export var drag_speed := 0.008        ## 픽셀당 라디안
@export var loupe_size := -1.0         ## 확대창 지름 (기준 해상도 픽셀). -1 = rules.json inspection.loupe_size
@export var loupe_zoom := -1.0         ## -1 = rules.json inspection.loupe_zoom
@export var desk_color := Color("#c8915f")
@export var zoom_range := Vector2(1.7, 3.2)   ## 카메라 거리
@export var fov := 30.0

var card3d: Card3D
var loupe_on := false
var uv_on := false
var debug_on := false

var _container: SubViewportContainer
var _vp: SubViewport
var _cam: Camera3D
var _light: DirectionalLight3D
var _env: Environment
var _loupe_vp: SubViewport
var _loupe_cam: Camera3D
var _loupe_rect: TextureRect
var _dragging := false
var _mouse_in := false
var _mouse_pos := Vector2.ZERO
var _dist := 2.35
var _dist_target := 2.35
var _forced_loupe_point: Variant = null   ## 테스트용: 커서 대신 이 위치에 루페
## 단축키: 누르고 있는 방향키 (x 오른쪽, y 아래). 0이 아니면 그쪽 가장자리가 멀어지도록 깊게 기울인다.
var key_tilt := Vector2.ZERO
## 단축키: Space를 누르는 동안 켜지는 루페 (loupe_on과 따로)
var loupe_hold := false:
	set(v):
		loupe_hold = v
		_update_cursor()


func _ready() -> void:
	if loupe_size < 0.0:
		loupe_size = float(GameData.rules.inspection.loupe_size)
	if loupe_zoom < 0.0:
		loupe_zoom = float(GameData.rules.inspection.loupe_zoom)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_container)

	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_container.add_child(_vp)

	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)

	_light = DirectionalLight3D.new()
	_vp.add_child(_light)
	_light.position = Vector3(0, 2.0, 3.0)     # 화면 위쪽 앞에서
	_light.look_at(Vector3.ZERO, Vector3.UP)

	_cam = Camera3D.new()
	_cam.fov = fov
	_cam.cull_mask = 1
	_cam.position = Vector3(0, 0, _dist)
	_cam.current = true
	_vp.add_child(_cam)

	card3d = CARD_3D_SCENE.instantiate()
	_vp.add_child(card3d)

	# 루페: 같은 월드를 보는 두 번째 카메라. 이 카메라만 LOUPE_LAYER를 켜 둔다.
	_loupe_vp = SubViewport.new()
	_loupe_vp.size = Vector2i(int(loupe_size), int(loupe_size))
	_loupe_vp.transparent_bg = true
	_loupe_vp.msaa_3d = Viewport.MSAA_4X
	_loupe_vp.world_3d = _vp.find_world_3d()
	_loupe_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_loupe_vp)
	_loupe_cam = Camera3D.new()
	_loupe_cam.cull_mask = 1 | (1 << (LOUPE_LAYER - 1))
	_loupe_cam.current = true
	_loupe_vp.add_child(_loupe_cam)

	_loupe_rect = TextureRect.new()
	_loupe_rect.texture = _loupe_vp.get_texture()
	_loupe_rect.size = Vector2(loupe_size, loupe_size)
	_loupe_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loupe_rect.z_index = 5
	var mm := ShaderMaterial.new()
	mm.shader = LOUPE_SHADER
	mm.set_shader_parameter("size_px", loupe_size)
	mm.set_shader_parameter("bg", desk_color)
	_loupe_rect.material = mm
	_loupe_rect.visible = false
	add_child(_loupe_rect)

	mouse_entered.connect(func() -> void: _mouse_in = true)
	mouse_exited.connect(func() -> void:
		_mouse_in = false
		_dragging = false)
	_apply_lighting()


# ---- 공개 API ----

## 새 카드를 정면으로 올려놓는다
func set_card(c: CardInstance) -> void:
	card3d.set_card(c)
	card3d.set_pose_immediate(Quaternion.IDENTITY)


## 같은 카드를 고친 뒤 자세는 그대로 두고 다시 보여 준다 (시뮬레이터).
## reprint: 인쇄 상태(세트·번호·센터링·가품 표시)가 바뀌어 면 그림을 다시 그려야 하면 true
func update_card(c: CardInstance, reprint: bool) -> void:
	if reprint or card3d.card != c:
		card3d.set_card(c)
	else:
		card3d.refresh_defects()


func set_loupe(on: bool) -> void:
	loupe_on = on
	_update_cursor()


func loupe_active() -> bool:
	return loupe_on or loupe_hold


func _update_cursor() -> void:
	mouse_default_cursor_shape = Control.CURSOR_CROSS if loupe_active() else Control.CURSOR_POINTING_HAND


func set_uv(on: bool) -> void:
	uv_on = on
	card3d.set_uv(on)
	_apply_lighting()


func set_debug(on: bool) -> void:
	debug_on = on
	card3d.set_debug(on)


func flip() -> void:
	card3d.flip()


func reset_view() -> void:
	card3d.reset_view()


## 테스트용: 커서 없이 루페를 이 위치(이 컨트롤 좌표)에 띄운다. null이면 해제.
func force_loupe_point(p: Variant) -> void:
	_forced_loupe_point = p


func camera_position() -> Vector3:
	return _cam.global_position


## 면 좌표(카드 단위, 그 면을 볼 때 왼쪽 위 원점)를 이 컨트롤의 화면 좌표로
func card_point_to_screen(p: Vector2, back := false) -> Vector2:
	var u := p.x / CardLayout.W
	var x := (u - 0.5) * CardLayout.MESH_W * (-1.0 if back else 1.0)
	var y := (0.5 - p.y / CardLayout.H) * CardLayout.MESH_H
	var z := CardLayout.MESH_THICK * 0.5 * (-1.0 if back else 1.0)
	var mesh_xf: Transform3D = card3d.get_node("Pivot").global_transform
	return _cam.unproject_position(mesh_xf * Vector3(x, y, z)) * size / Vector2(_vp.size)


# ---- 조명 ----

func _apply_lighting() -> void:
	if uv_on:
		_light.light_color = Color(0.55, 0.42, 1.0)
		_light.light_energy = 0.35
		_env.ambient_light_color = Color(0.32, 0.24, 0.62)
		_env.ambient_light_energy = 0.35
	else:
		_light.light_color = Color(1.0, 0.98, 0.94)
		_light.light_energy = 0.78
		_env.ambient_light_color = Color(1.0, 0.97, 0.92)
		_env.ambient_light_energy = 0.38


# ---- 입력 ----

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = mb.pressed
				accept_event()
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_dist_target = clampf(_dist_target - 0.12, zoom_range.x, zoom_range.y)
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_dist_target = clampf(_dist_target + 0.12, zoom_range.x, zoom_range.y)
				accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse_pos = mm.position
		_mouse_in = true
		if _dragging:
			card3d.rotate_by(mm.relative.x * drag_speed, mm.relative.y * drag_speed)
			accept_event()


func _process(delta: float) -> void:
	_dist = lerpf(_dist, _dist_target, 1.0 - exp(-delta * 12.0))
	_cam.position = Vector3(0, 0, _dist)
	_update_hover(delta)
	_update_loupe()
	tilt_changed.emit(card3d.tilt_info(_cam.global_position))


func _update_hover(delta: float) -> void:
	var target := Quaternion.IDENTITY
	if key_tilt != Vector2.ZERO:
		var th := key_tilt.angle()
		target = Quaternion(Vector3(sin(th), cos(th), 0).normalized(), deg_to_rad(float(GameData.rules.inspection.key_tilt_deg)))
	elif hover_tilt and _mouse_in and not _dragging and not loupe_active():
		var half := size * 0.5
		var d := ((_mouse_pos - half) / (half * 0.6)).clamp(Vector2(-1, -1), Vector2(1, 1))
		var a := deg_to_rad(hover_tilt_deg)
		target = Quaternion(Vector3.UP, d.x * a) * Quaternion(Vector3.RIGHT, d.y * a)
	card3d.hover = card3d.hover.slerp(target, 1.0 - exp(-delta * 14.0))


func _update_loupe() -> void:
	var p: Variant = _forced_loupe_point if _forced_loupe_point != null else (_mouse_pos if _mouse_in else null)
	var show := loupe_active() and p != null
	_loupe_rect.visible = show
	_loupe_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show else SubViewport.UPDATE_DISABLED
	if not show:
		return
	var pos: Vector2 = p
	_loupe_rect.position = pos - Vector2(loupe_size, loupe_size) * 0.5
	# 메인 카메라에서 커서를 지나는 광선 방향으로 좁은 화각의 카메라를 겨눈다
	var vp_pos := pos * Vector2(_vp.size) / size
	var dir := _cam.project_ray_normal(vp_pos)
	_loupe_cam.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), _cam.global_position)
	var view_h := float(_vp.size.y)
	var half := atan(tan(deg_to_rad(_cam.fov) * 0.5) * (loupe_size / loupe_zoom) / view_h)
	_loupe_cam.fov = rad_to_deg(half * 2.0)
