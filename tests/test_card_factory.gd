extends Node
## 1단계 검증: 데이터 로딩, 시세 공식, 카드 생성기 분포, 시드 재현, 직렬화.
## 실행: godot --headless --path . res://tests/test_card_factory.tscn
## 실패가 있으면 종료 코드 1.

var _fails := 0
var _checks := 0


func _ready() -> void:
	test_data()
	test_base_prices()
	test_pricing_helpers()
	test_seed_reproducible()
	test_distribution()
	test_serialization()
	test_zero_weight()
	print_sample()
	print("\n%d개 확인, 실패 %d개" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		printerr("  실패: " + what)


func near(actual: float, expected: float, tol: float, what: String) -> void:
	check(absf(actual - expected) <= tol, "%s: %.4f (기대 %.4f ± %.4f)" % [what, actual, expected, tol])


func test_data() -> void:
	print("[데이터]")
	check(GameData.validate().is_empty(), "validate: %s" % [GameData.validate()])
	check(GameData.sets.size() == 2, "세트 2개")
	check(GameData.all_cards().size() == 60, "카드 60장")
	check(GameData.get_card(1, 26).name == "백호 수호자", "1탄 26번 이름")
	check(GameData.get_card(2, 30).emoji == "🍰", "2탄 30번 이모지")
	check(GameData.line("seller.pro.ask", {"p": "1,000원"}) == "1,000원 아래로는 안 팝니다.", "대사 치환")


## cards.json 의 base 가 요청서 공식과 같은지 전부 다시 계산해 본다
func test_base_prices() -> void:
	print("[S등급 시세 공식]")
	var bad := 0
	for c: Dictionary in GameData.all_cards():
		var r := GameData.rarity_info(c.rarity)
		var f := float((c.no * 37 + c.set * 11) % 17) / 17.0
		var expect := int(floor((float(r.lo) + (float(r.hi) - float(r.lo)) * f) / 100.0 + 0.5)) * 100
		if expect != c.base:
			bad += 1
			printerr("  %d:%d base %d, 공식 %d" % [c.set, c.no, c.base, expect])
	check(bad == 0, "base 공식 불일치 %d장" % bad)


func test_pricing_helpers() -> void:
	print("[가격 도우미]")
	check(GameData.round_price(1250) == 1300, "1250 -> 1300")
	check(GameData.round_price(1249) == 1200, "1249 -> 1200")
	check(GameData.round_price(30) == 100, "최소 100원")
	check(GameData.grade_for_defects(0) == "S" and GameData.grade_for_defects(3) == "C", "결함 수 -> 등급")
	check(GameData.grade_for_defects(9) == "D", "4개 이상은 D")
	near(GameData.buy_price(10000, "B"), 3600.0, 0.001, "B등급 매입 권장가")


func _batch(n: int) -> Array[String]:
	var out: Array[String] = []
	for i in n:
		out.append(GameState.factory.make_card(i % 3 == 0).to_json())
	return out


func test_seed_reproducible() -> void:
	print("[시드 재현]")
	GameState.set_seed(42)
	var a := _batch(300)
	GameState.set_seed(42)
	var b := _batch(300)
	GameState.set_seed(43)
	var c := _batch(300)
	check(a == b, "같은 시드면 같은 카드 300장")
	check(a != c, "다른 시드면 다른 카드")


func test_distribution() -> void:
	print("[분포 20000장]")
	GameState.set_seed(7)
	var f: CardFactory = GameState.factory
	var n := 20000
	var defects := {}
	var rars := {}
	var grade_bad := 0
	for i in n:
		var c := f.make_card(false)
		var d := c.defect_count()
		defects[d] = defects.get(d, 0) + 1
		rars[c.rarity()] = rars.get(c.rarity(), 0) + 1
		if c.grade != GameData.grade_for_defects(d):
			grade_bad += 1
		for w in c.front_wear + c.back_wear:
			if w.t < 0.0 or w.t > 1.0 or w.len < 8 or w.len > 22 or w.depth < 2 or w.depth > 5:
				grade_bad += 1
		if not c.front_scratch.is_empty():
			var s := c.front_scratch
			if s.x < 30 or s.x > 90 or s.y < 60 or s.y > 180 or absf(s.angle) > 40 or absf(s.phi) > PI + 0.001:
				grade_bad += 1
	check(grade_bad == 0, "등급·결함 범위 오류 %d" % grade_bad)
	var dw: Dictionary = GameData.rules.card_gen.defect_count_weights
	for k in dw:
		near(float(defects.get(int(k), 0)) / n, float(dw[k]) / 100.0, 0.015, "결함 %s개 비율" % k)
	var rw: Dictionary = GameData.rules.card_gen.rarity_weights
	for k in rw:
		near(float(rars.get(k, 0)) / n, float(rw[k]) / 100.0, 0.015, "희귀도 %s 비율" % k)

	# 가품 오류
	var uv_only := 0
	var fake_bad := 0
	var kinds := {}
	for i in n:
		var c := f.make_card(true)
		if c.errs == ["uv"]:
			uv_only += 1
		for e in c.errs:
			kinds[e] = kinds.get(e, 0) + 1
			if not CardInstance.ERR_KINDS.has(e):
				fake_bad += 1
		if c.errs.is_empty() or not c.fake or c.value() != 0.0:
			fake_bad += 1
		if c.has_err("holo") and not ["C", "U"].has(c.rarity()):
			fake_bad += 1
		if c.has_err("num") != not c.fake_no.is_empty():
			fake_bad += 1
		if c.has_err("num") and not (c.fake_no.ends_with("/031") or int(c.fake_no.substr(0, 3)) >= 31):
			fake_bad += 1
		if c.has_err("rar") and (c.fake_rarity.is_empty() or c.fake_rarity == c.rarity()):
			fake_bad += 1
	check(fake_bad == 0, "가품 오류 규칙 위반 %d" % fake_bad)
	near(float(uv_only) / n, 0.3, 0.015, "uv 단독 비율")
	print("  가품 오류 빈도: %s" % [kinds])


func test_serialization() -> void:
	print("[직렬화]")
	GameState.set_seed(99)
	var bad := 0
	for i in 500:
		var c := GameState.factory.make_card(i % 2 == 0)
		c.tag = "A" if i % 5 == 0 else ""
		var back := CardInstance.from_json(c.to_json())
		if back == null or back.to_json() != c.to_json():
			bad += 1
	check(bad == 0, "JSON 왕복 불일치 %d장" % bad)
	# 등급은 저장값이 아니라 결함에서 다시 계산
	var tampered := CardInstance.from_dict({"set": 1, "no": 1, "grade": "S", "center": 1, "crease": {"angle": 10, "offset": 0}})
	check(tampered.grade == "B", "from_dict 가 등급을 다시 계산")
	var g := CardInstance.from_dict({"set": 1, "no": 26})
	near(g.value(), float(g.base()), 0.001, "결함 없는 정품 가치 = S등급 시세")


func test_zero_weight() -> void:
	print("[가중치 0]")
	GameState.set_seed(5)
	var w: Dictionary = GameData.rules.day.start_inventory.rarity_weights
	var sec := 0
	for i in 5000:
		if GameState.factory.make_card(false, w).rarity() == "SEC":
			sec += 1
	check(sec == 0, "시작 재고에 SEC 가 나오지 않음")


func print_sample() -> void:
	GameState.set_seed(2026)
	var c := GameState.factory.make_card(true)
	print("\n[샘플: 시드 2026 첫 가품]\n" + c.to_json())
