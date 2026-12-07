class_name CardMesh
extends RefCounted
## 모서리가 둥근 얇은 카드 메시. 표면 3개: 0 앞면, 1 뒷면, 2 옆면.
## 앞면은 +Z, 뒷면은 -Z를 바라본다. UV는 각 면을 그 면 쪽에서 봤을 때 바로 보이게 잡는다
## (뒷면 u는 좌우 반전). 셰이더의 "면 좌표"(카드 단위, 왼쪽 위 원점)는 UV * (200, 280).

const SURF_FRONT := 0
const SURF_BACK := 1
const SURF_EDGE := 2


static func build(w := CardLayout.MESH_W, h := CardLayout.MESH_H, thick := CardLayout.MESH_THICK, radius := CardLayout.MESH_RADIUS, seg := 10) -> ArrayMesh:
	var outline := _rounded_rect(w, h, radius, seg)   # 반시계 (위에서 +Z를 내려다볼 때)
	var z := thick * 0.5
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _face(outline, w, h, z, false))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _face(outline, w, h, -z, true))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _edge(outline, z))
	return mesh


static func _rounded_rect(w: float, h: float, r: float, seg: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var hw := w * 0.5 - r
	var hh := h * 0.5 - r
	var centers := [Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh), Vector2(-hw, -hh)]
	var starts := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for k in 4:
		for i in seg + 1:
			var a: float = starts[k] + PI * 0.5 * i / seg
			pts.append(centers[k] + Vector2(cos(a), sin(a)) * r)
	return pts


static func _face(outline: PackedVector2Array, w: float, h: float, z: float, back: bool) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var n := Vector3(0, 0, -1 if back else 1)
	var uv_of := func(p: Vector2) -> Vector2:
		var u := (p.x + w * 0.5) / w
		return Vector2(1.0 - u if back else u, (h * 0.5 - p.y) / h)
	verts.append(Vector3(0, 0, z)); normals.append(n); uvs.append(uv_of.call(Vector2.ZERO))
	for p in outline:
		verts.append(Vector3(p.x, p.y, z)); normals.append(n); uvs.append(uv_of.call(p))
	var m := outline.size()
	for i in m:
		var a := 1 + i
		var b := 1 + (i + 1) % m
		# Godot 앞면은 시계 방향. +Z에서 보면 outline이 반시계이므로 앞면은 (0, b, a), 뒷면은 (0, a, b)
		if back:
			idx.append_array(PackedInt32Array([0, a, b]))
		else:
			idx.append_array(PackedInt32Array([0, b, a]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


static func _edge(outline: PackedVector2Array, z: float) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var m := outline.size()
	for i in m:
		var p := outline[i]
		var nn := Vector3(p.x, p.y, 0).normalized()
		verts.append(Vector3(p.x, p.y, z)); normals.append(nn)
		verts.append(Vector3(p.x, p.y, -z)); normals.append(nn)
	for i in m:
		var a := i * 2
		var b := ((i + 1) % m) * 2
		idx.append_array(PackedInt32Array([a, a + 1, b, b, a + 1, b + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = idx
	return arr
