class_name ScratchTexture
extends RefCounted
## 스크래치 모양 마스크를 seed로 만든다. 프로토타입 scSVG()의 모양 규칙을 옮겼다.
## 상자 크기는 카드 단위 104 x 40. 스크래치 기준점(x, y)은 상자의 왼쪽 가운데.
## 채널: R = 선 본체 불투명도, G = 선 테두리(0.3, 0.9 비켜 찍은 그림자/하이라이트).

const BOX := Vector2(104, 40)
const PX := 4.0                       ## 카드 단위 1 = 4픽셀
const SIZE := Vector2i(416, 160)

static var _cache: Dictionary = {}


static func get_texture(seed_value: int) -> ImageTexture:
	if _cache.has(seed_value):
		return _cache[seed_value]
	var tex := ImageTexture.create_from_image(build_image(seed_value))
	if _cache.size() > 64:
		_cache.clear()
	_cache[seed_value] = tex
	return tex


static func build_image(seed_value: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var r := func() -> float: return rng.randf()

	var main := PackedFloat32Array()
	var edge := PackedFloat32Array()
	main.resize(SIZE.x * SIZE.y)
	edge.resize(SIZE.x * SIZE.y)

	var n := 2 + (1 if r.call() < 0.5 else 0)
	for k in n:
		var length: float = 52.0 + r.call() * 36.0
		var x0: float = 4.0 + r.call() * (BOX.x - 8.0 - length)
		var y0: float = 20.0 + (k - (n - 1) * 0.5) * (3.0 + r.call() * 3.0)
		var ang: float = deg_to_rad((1.0 if k % 2 == 1 else -1.0) * (5.0 + r.call() * 12.0))
		var width: float = 1.1 if k == 0 else 0.7 + r.call() * 0.3
		var opacity: float = 1.0 if k == 0 else 0.6 + r.call() * 0.3
		var bow: float = (r.call() - 0.5) * 3.0
		# 살짝 휘고 흔들리는 꺾은선
		var pts: Array[Vector2] = [Vector2.ZERO]
		var x := 6.0
		while x <= length:
			pts.append(Vector2(x, sin(x / length * PI) * bow + (r.call() - 0.5) * 1.0))
			x += 5.0 + r.call() * 5.0
		# translate(x0, y0) rotate(ang, 중심 (length/2, 0))
		var pivot := Vector2(length * 0.5, 0.0)
		var to_box := func(p: Vector2) -> Vector2:
			return Vector2(x0, y0) + pivot + (p - pivot).rotated(ang)
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var steps := int(ceil(a.distance_to(b) * PX * 2.0))
			for s in steps + 1:
				var p := a.lerp(b, float(s) / steps)
				var grad := _stroke_gradient(p.x / 90.0)
				var q: Vector2 = to_box.call(p)
				_stamp(edge, q + Vector2(0.3, 0.9), (width + 0.3) * 0.5, opacity)
				_stamp(main, q, width * 0.5, opacity * grad)

	# 작은 점
	var dots := 3 + int(floor(r.call() * 4.0))
	for i in dots:
		var c := Vector2(10.0 + r.call() * (BOX.x - 20.0), 20.0 + (r.call() - 0.5) * 10.0)
		var rad: float = 0.3 + r.call() * 0.5
		var op: float = 0.3 + r.call() * 0.4
		_stamp(main, c, rad, op)

	var bytes := PackedByteArray()
	bytes.resize(SIZE.x * SIZE.y * 2)
	for i in SIZE.x * SIZE.y:
		bytes[i * 2] = int(main[i] * 255.0)
		bytes[i * 2 + 1] = int(edge[i] * 255.0)
	var img := Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RG8, bytes)
	img.generate_mipmaps()
	return img


## 선 본체의 길이 방향 그라데이션: 0 -> .6(25%) -> .85(50%) -> .6(75%) -> 0
static func _stroke_gradient(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	if t < 0.25:
		return lerpf(0.0, 0.6, t / 0.25)
	if t < 0.5:
		return lerpf(0.6, 0.85, (t - 0.25) / 0.25)
	if t < 0.75:
		return lerpf(0.85, 0.6, (t - 0.5) / 0.25)
	return lerpf(0.6, 0.0, (t - 0.75) / 0.25)


## 부드러운 원을 max로 찍는다 (카드 단위 좌표, 반지름)
static func _stamp(buf: PackedFloat32Array, c: Vector2, radius: float, alpha: float) -> void:
	var cx := c.x * PX
	var cy := c.y * PX
	var rr := maxf(radius * PX, 0.75)
	var x0 := maxi(0, int(floor(cx - rr - 1)))
	var x1 := mini(SIZE.x - 1, int(ceil(cx + rr + 1)))
	var y0 := maxi(0, int(floor(cy - rr - 1)))
	var y1 := mini(SIZE.y - 1, int(ceil(cy + rr + 1)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			var a := clampf(rr + 0.5 - d, 0.0, 1.0) * alpha
			var i := y * SIZE.x + x
			if a > buf[i]:
				buf[i] = a
