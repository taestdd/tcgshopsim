class_name CardFactory
extends RefCounted
## 카드 인스턴스 생성기. 확률과 범위는 모두 rules.json의 card_gen, fake 에서 읽는다.
## 난수는 넘겨받은 RandomNumberGenerator 하나만 쓴다 (같은 시드 = 같은 카드).

var rng: RandomNumberGenerator
var _next_id: int = 0


func _init(random: RandomNumberGenerator) -> void:
	rng = random


## 카드 한 장을 만든다.
## rarity_weights 를 비우면 rules.card_gen.rarity_weights 를 쓴다.
func make_card(is_fake: bool = false, rarity_weights: Dictionary = {}) -> CardInstance:
	var gen: Dictionary = GameData.rules.card_gen
	var weights: Dictionary = rarity_weights if not rarity_weights.is_empty() else gen.rarity_weights
	var rar := pick_weighted(weights)
	var def: Dictionary = pick(GameData.cards_of_rarity(rar))

	var c := CardInstance.new()
	_next_id += 1
	c.id = _next_id
	c.set_id = def.set
	c.no = def.no
	c.fake = is_fake

	_add_defects(c, gen)
	c.compute_grade()
	if is_fake:
		_add_fake_errors(c)
	return c


func _add_defects(c: CardInstance, gen: Dictionary) -> void:
	var n := int(pick_weighted(gen.defect_count_weights))
	var slots: Array = gen.slots.duplicate()
	shuffle(slots)
	for slot: String in slots.slice(0, n):
		match slot:
			"wear_f": c.front_wear.append(make_wear())
			"wear_b": c.back_wear.append(make_wear())
			"scratch_f": c.front_scratch = make_scratch()
			"scratch_b": c.back_scratch = make_scratch()
			"crease": c.crease = make_crease()
			"center": c.center = -1 if rng.randf() < float(gen.center_off) else 1


func _add_fake_errors(c: CardInstance) -> void:
	var fk: Dictionary = GameData.rules.fake
	if rng.randf() < float(fk.uv_only_chance):
		c.errs = ["uv"]
	else:
		var pool: Array = fk.visible_errs.duplicate()
		if fk.holo_rarities.has(c.rarity()):
			for i in int(fk.holo_weight_low_rarity):
				pool.append("holo")
		c.errs = [pick(pool)]
		if rng.randf() < float(fk.extra_uv_chance):
			c.errs.append("uv")

	var per_set := GameData.cards_per_set()
	if c.has_err("num"):
		if rng.randf() < float(fk.num_out_of_range_chance):
			var r: Array = fk.num_out_of_range
			c.fake_no = "%03d/%03d" % [rng.randi_range(int(r[0]), int(r[1])), per_set]
		else:
			c.fake_no = "%03d/%03d" % [c.no, per_set + 1]
	if c.has_err("rar"):
		var others := GameData.rarity_order().filter(func(k: String) -> bool: return k != c.rarity())
		c.fake_rarity = pick(others)


# ---- 결함 하나씩 (시뮬레이터에서도 쓴다) ----

func make_wear() -> Dictionary:
	var w: Dictionary = GameData.rules.card_gen.wear
	var t: float
	if rng.randf() < float(w.corner_chance):
		t = float(pick(w.corner_t))
	else:
		t = snappedf(rng.randf_range(float(w.edge_t[0]), float(w.edge_t[1])), 0.01)
	return {
		"side": rng.randi_range(0, 3),
		"t": t,
		"len": float(rand_int(w.len)),
		"depth": float(rand_int(w.depth)),
	}


func make_scratch() -> Dictionary:
	var s: Dictionary = GameData.rules.card_gen.scratch
	return {
		"x": float(rand_int(s.x)),
		"y": float(rand_int(s.y)),
		"angle": float(rand_int(s.angle)),
		"phi": snappedf(rng.randf_range(-PI, PI), 0.001),
		"seed": rng.randi_range(1, 2147483646),
	}


func make_crease() -> Dictionary:
	var k: Dictionary = GameData.rules.card_gen.crease
	var j := int(k.angle_jitter)
	return {
		"angle": float(int(pick(k.angles)) + rng.randi_range(-j, j)),
		"offset": float(rand_int(k.offset)),
	}


# ---- 난수 도우미 ----

## {키: 가중치} 에서 하나를 고른다. 가중치 0인 키는 나오지 않는다.
func pick_weighted(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r < 0.0:
			return str(k)
	for k in weights:   # 부동소수 오차 대비: 가중치가 있는 마지막 키
		if float(weights[k]) > 0.0:
			return str(k)
	return str(weights.keys()[0])


func pick(a: Array) -> Variant:
	return a[rng.randi_range(0, a.size() - 1)]


## [하한, 상한] 정수 범위 (양끝 포함)
func rand_int(range_pair: Array) -> int:
	return rng.randi_range(int(range_pair[0]), int(range_pair[1]))


## [하한, 상한] 실수 범위
func rand_float(range_pair: Array) -> float:
	return rng.randf_range(float(range_pair[0]), float(range_pair[1]))


## Fisher–Yates. Array.shuffle()은 전역 난수를 써서 시드 재현이 깨지므로 쓰지 않는다.
func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp
