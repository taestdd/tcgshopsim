class_name Card3D
extends Node3D
## 3D 카드 한 장. 메시, 면 텍스처(앞·뒤·UV 인장), 셰이더 파라미터, 회전 자세를 맡는다.
## 카메라·조명·입력은 CardView가 맡는다.

signal faces_ready

const FACE_SHADER := preload("res://shaders/card_face.gdshader")

var card: CardInstance
var uv_on := false
var debug_on := false

## 드래그로 정한 자세 (월드 기준). 호버 기울기는 그 위에 얹는다.
var pose := Quaternion.IDENTITY
var hover := Quaternion.IDENTITY

var _pivot: Node3D
var _mesh: MeshInstance3D
var _mat_front: ShaderMaterial
var _mat_back: ShaderMaterial
var _drawers: Array[CardFaceDrawer] = []
var _viewports: Array[SubViewport] = []
var _render_token := 0
var _tween: Tween


func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Card"
	_mesh.mesh = CardMesh.build()
	_mesh.layers = 1
	_pivot.add_child(_mesh)

	_mat_front = ShaderMaterial.new()
	_mat_front.shader = FACE_SHADER
	_mat_back = ShaderMaterial.new()
	_mat_back.shader = FACE_SHADER
	_mat_back.set_shader_parameter("is_back", true)
	apply_rules()
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color("#ece7dc")
	edge.roughness = 0.6
	edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.set_surface_override_material(CardMesh.SURF_FRONT, _mat_front)
	_mesh.set_surface_override_material(CardMesh.SURF_BACK, _mat_back)
	_mesh.set_surface_override_material(CardMesh.SURF_EDGE, edge)

	# 면 그림을 그릴 SubViewport 3개 (앞, 뒤, 인장)
	for m in [CardFaceDrawer.Mode.FRONT, CardFaceDrawer.Mode.BACK, CardFaceDrawer.Mode.SEAL]:
		var vp := SubViewport.new()
		vp.size = CardLayout.TEX_SIZE
		vp.transparent_bg = (m == CardFaceDrawer.Mode.SEAL)
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.msaa_2d = Viewport.MSAA_4X
		add_child(vp)
		var d := CardFaceDrawer.new()
		d.mode = m
		vp.add_child(d)
		_viewports.append(vp)
		_drawers.append(d)
	if card:
		set_card(card)


func _process(_delta: float) -> void:
	_pivot.quaternion = (hover * pose).normalized()


## rules.json inspection 값을 셰이더에 넣는다 (GameData.reload() 후 다시 부르면 바로 반영)
func apply_rules() -> void:
	var r: Dictionary = GameData.rules.inspection
	for m in [_mat_front, _mat_back]:
		m.set_shader_parameter("tilt_full_deg", float(r.tilt_full_deg))
		m.set_shader_parameter("scratch_rule", Vector4(float(r.scratch_start), float(r.scratch_range), float(r.scratch_power), float(r.scratch_light_gain)))


# ---- 카드 ----

func set_card(c: CardInstance) -> void:
	card = c
	if not is_inside_tree() or c == null:
		return
	_apply_defects()
	_render_faces()


func _apply_defects() -> void:
	var c := card
	var art := CardLayout.art_rect(c.center)
	_mat_front.set_shader_parameter("art_rect", Vector4(art.position.x, art.position.y, art.end.x, art.end.y))
	_mat_front.set_shader_parameter("holo_on", c.is_holo())
	_mat_back.set_shader_parameter("holo_on", false)
	for pair in [[_mat_front, c.front_wear, c.front_scratch], [_mat_back, c.back_wear, c.back_scratch]]:
		var mat: ShaderMaterial = pair[0]
		var wear: Array = pair[1]
		var sc: Dictionary = pair[2]
		var arr: Array[Vector4] = []
		for w: Dictionary in wear.slice(0, 4):
			arr.append(Vector4(w.side, w.t, w.len, w.depth))
		while arr.size() < 4:
			arr.append(Vector4.ZERO)
		mat.set_shader_parameter("wear", arr)
		mat.set_shader_parameter("wear_count", mini(wear.size(), 4))
		mat.set_shader_parameter("scratch_on", not sc.is_empty())
		if not sc.is_empty():
			mat.set_shader_parameter("scratch", Vector4(sc.x, sc.y, deg_to_rad(sc.angle), sc.phi))
			mat.set_shader_parameter("scratch_tex", ScratchTexture.get_texture(int(sc.seed)))
		mat.set_shader_parameter("crease_on", not c.crease.is_empty())
		if not c.crease.is_empty():
			mat.set_shader_parameter("crease", Vector2(deg_to_rad(c.crease.angle), c.crease.offset))


## 면 그림은 인쇄 상태가 바뀔 때만 다시 그린다 (결함만 바뀌면 셰이더 값만 바꾸면 된다).
func refresh_defects() -> void:
	if card:
		_apply_defects()


func _render_faces() -> void:
	_render_token += 1
	var token := _render_token
	for i in _drawers.size():
		_drawers[i].setup(card, _drawers[i].mode)
		_viewports[i].render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if token != _render_token or not is_inside_tree():
		return
	# 밉맵이 있는 고정 텍스처로 복사해 둔다 (멀리서 볼 때 깨끗하고 매 프레임 다시 그리지 않음)
	var tex: Array[ImageTexture] = []
	for vp in _viewports:
		var img := vp.get_texture().get_image()
		img.generate_mipmaps()
		tex.append(ImageTexture.create_from_image(img))
	_mat_front.set_shader_parameter("face_tex", tex[0])
	_mat_back.set_shader_parameter("face_tex", tex[1])
	_mat_back.set_shader_parameter("seal_tex", tex[2])
	faces_ready.emit()


func set_uv(on: bool) -> void:
	uv_on = on
	_mat_front.set_shader_parameter("uv_on", on)
	_mat_back.set_shader_parameter("uv_on", on)


func set_debug(on: bool) -> void:
	debug_on = on
	_mat_front.set_shader_parameter("debug_on", on)
	_mat_back.set_shader_parameter("debug_on", on)


# ---- 자세 ----

## 월드 기준 회전 (yaw: 세로축, pitch: 가로축, 라디안)
func rotate_by(yaw: float, pitch: float) -> void:
	_kill_tween()
	pose = (Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch) * pose).normalized()


func flip() -> void:
	_tween_to(Quaternion(Vector3.UP, PI) * pose, 0.45)


## 지금 더 많이 보이는 면을 정면으로
func reset_view() -> void:
	_tween_to(Quaternion.IDENTITY if showing_front() else Quaternion(Vector3.UP, PI), 0.35)


func set_pose_immediate(q: Quaternion) -> void:
	_kill_tween()
	pose = q.normalized()
	_pivot.quaternion = (hover * pose).normalized()


func showing_front() -> bool:
	return (pose * Vector3.BACK).z >= 0.0   # Vector3.BACK = (0, 0, 1) = 앞면 법선


func _tween_to(target: Quaternion, time: float) -> void:
	_kill_tween()
	var from := pose
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(func(k: float) -> void: pose = from.slerp(target, k), 0.0, 1.0, time)


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


# ---- 읽기 값 (시뮬레이터) ----

## 셰이더와 같은 식으로 지금 보이는 면의 기울기와 스크래치 상태를 계산한다.
func tilt_info(camera_pos: Vector3) -> Dictionary:
	var local := _mesh.global_transform.affine_inverse() * camera_pos
	var v := local.normalized()
	var back := v.z < 0.0
	var vf := Vector3(-v.x, -v.y, -v.z) if back else Vector3(v.x, -v.y, v.z)
	var tilt := acos(clampf(vf.z, -1.0, 1.0))
	var r: Dictionary = GameData.rules.inspection
	var t := clampf(tilt / deg_to_rad(float(r.tilt_full_deg)), 0.0, 1.0)
	var theta := atan2(-vf.y, -vf.x)
	var info := {"face": "back" if back else "front", "theta_deg": rad_to_deg(theta), "strength": t, "scratch": null}
	if card:
		var sc: Dictionary = card.back_scratch if back else card.front_scratch
		if not sc.is_empty():
			var s := clampf((t - float(r.scratch_start)) / float(r.scratch_range), 0.0, 1.0)
			var m := cos(theta - float(sc.phi))
			var pw := float(r.scratch_power)
			info.scratch = {"dark": s * pow(maxf(0.0, m), pw), "light": float(r.scratch_light_gain) * s * pow(maxf(0.0, -m), pw)}
	return info
