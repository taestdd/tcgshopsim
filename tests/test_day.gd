extends Node
## 5단계 검증: 흥정·평판·판매 규칙이 요청서 수식과 같은지, 같은 시드면 같은 손님이 나오는지, 하루가 끝까지 돌아가는지.
## 실행: godot --headless --path . res://tests/test_day.tscn

var _fails := 0
var _checks := 0


func _ready() -> void:
	test_buy_rules()
	test_counter_and_anger()
	test_accept_probability()
	test_fake_call_and_invalid()
	test_sell_rules()
	test_leave_timing()
	test_full_day()
	test_seed_reproducible()
	test_json_driven()
	print("\n%d개 확인, 실패 %d개" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		printerr("  실패: " + what)


func fresh() -> Day:
	var d := Day.new(1)
	d.open_shop()
	d.start_business()
	return d


## 결함 없는 정품 (가치 = S등급 시세)
func genuine(no := 21) -> CardInstance:
	return CardInstance.from_dict({"set": 1, "no": no})


func seller(d: Day, type: String, c: CardInstance, ask: int, mn: int) -> void:
	d.begin_seller(type, c)
	d.cust.ask = ask
	d.cust.min = mn
	d.select_grade("S")


# ---- 매입 ----

func test_buy_rules() -> void:
	print("[매입·평판]")
	var c := genuine()
	var v := c.value()
	var d := fresh()
	var cash0 := d.cash
	var p := GameData.round_price(v * 0.6)
	seller(d, "novice", c, p, GameData.round_price(v * 0.2))
	check(d.offer(p) == "deal", "희망가 그대로면 즉시 수락")
	check(d.rep == 51, "공정한 매입(비율 1.0) 평판 +1 (%d)" % d.rep)
	check(d.cash == cash0 - p, "현금 차감")
	check(d.inv.has(c) and c.tag == "S" and c.buy == p and c.price == c.base() and not c.shelf, "재고: 판정·매입가·판매가(시세)·미진열")

	d = fresh()
	var low := GameData.round_price(v * 0.25)
	seller(d, "novice", genuine(), low, GameData.round_price(v * 0.2))
	d.offer(low)
	check(d.rep == 47, "초보에게 비율 0.5 미만 매입은 평판 -3 (%d)" % d.rep)

	d = fresh()
	seller(d, "urgent", genuine(), low, GameData.round_price(v * 0.2))
	d.offer(low)
	check(d.rep == 47, "급전 손님 후려치기도 -3")

	d = fresh()
	seller(d, "pro", genuine(), low, GameData.round_price(v * 0.2))
	d.offer(low)
	check(d.rep == 50, "고수에게 싸게 산 건 후려치기 아님 (%d)" % d.rep)

	d = fresh()
	seller(d, "pro", genuine(), p, GameData.round_price(v * 0.58))
	d.offer(p)
	check(d.rep == 52, "고수와 공정 거래: +1 +1 (%d)" % d.rep)

	d = fresh()
	var fk := genuine()
	fk.fake = true
	fk.errs = ["uv"]
	seller(d, "scam", fk, 1000, 500)
	d.offer(1000)
	check(d.rep == 50 and d.st.fake_bought == 1 and d.st.fake_spent == 1000, "가품 매입은 평판 변화 없음, 가품 손실 기록")


func test_counter_and_anger() -> void:
	print("[역제안·화남]")
	var d := fresh()
	seller(d, "novice", genuine(), 10000, 2000)
	check(d.offer(1000) == "counter", "최저가 미만이면 역제안")
	check(d.cust.pat == 2 and d.cust.ask == 5500 and d.cust.mood == "neutral", "인내심 -1, ask=(10000+1000)/2=5500 (%s)" % [d.cust.ask])
	d.offer(1000)
	check(d.cust.pat == 1 and d.cust.ask == 3300 and d.cust.mood == "angry", "ask=max(min,(5500+1000)/2)=3300, 인내심 1이면 화난 표정")
	check(d.offer(1000) == "angry" and d.rep == 49 and d.cust.state == "ending", "인내심 0: 떠나고 평판 -1")

	d = fresh()
	var fk := genuine()
	fk.fake = true
	fk.errs = ["uv"]
	seller(d, "scam", fk, 10000, 3000)
	for i in 3:
		d.offer(100)
	check(d.cust.state == "ending" and d.rep == 50, "사기꾼은 화나서 떠나도 평판 변화 없음")


func test_accept_probability() -> void:
	print("[수락 확률]")
	# p = 0.35 + 0.65 * (6000-2000)/(10000-2000) = 0.675
	var d := fresh()
	seller(d, "novice", genuine(), 10000, 2000)
	d.forced_rolls = [0.67]
	check(d.offer(6000) == "deal", "roll 0.67 < p 0.675 이면 수락")
	d = fresh()
	seller(d, "novice", genuine(), 10000, 2000)
	d.forced_rolls = [0.68]
	check(d.offer(6000) == "counter", "roll 0.68 >= p 이면 역제안")
	d = fresh()
	seller(d, "novice", genuine(), 10000, 2000)
	check(d.offer(9800) == "deal", "희망가의 98% 이상은 확률 없이 수락")


func test_fake_call_and_invalid() -> void:
	print("[가품 지적·잘못된 제시]")
	var d := fresh()
	seller(d, "novice", genuine(), 5000, 1000)
	d.call_fake()
	check(d.rep == 47 and d.cust.state == "ending", "정품을 가품 취급: -3, 손님 떠남")
	d = fresh()
	var fk := genuine()
	fk.fake = true
	fk.errs = ["sym"]
	seller(d, "scam", fk, 5000, 1000)
	d.call_fake()
	check(d.rep == 52 and d.st.caught == 1, "가품 적발: +2")
	d = fresh()
	d.begin_seller("novice", genuine())
	check(d.offer(1000) == "invalid", "등급을 안 고르면 제시 불가")
	d.select_grade("A")
	check(d.offer(d.cash + 100) == "invalid", "현금보다 큰 금액 제시 불가")
	d.reject()
	check(d.cust.result == "돌려보냈어요." and d.rep == 50, "돌려보내기: 변화 없음")


# ---- 판매 ----

func shelf_card(d: Day, price_ratio: float, fake := false, tag := "S") -> CardInstance:
	var c := genuine(22)
	c.fake = fake
	if fake:
		c.errs = ["uv"]
	c.tag = tag
	c.price = GameData.round_price(c.base() * GameData.grade_multiplier(tag) * price_ratio)
	c.shelf = true
	d.inv.append(c)
	return c


func test_sell_rules() -> void:
	print("[판매]")
	var d := fresh()
	var c := shelf_card(d, 1.7)
	d.begin_buyer("normal", c)
	check(d.cust.state == "ending" and d.cust.result.begins_with("가격이 비싸서"), "붙인 가격 > v x 1.6 이면 바로 떠남")

	d = fresh()
	c = shelf_card(d, 1.0)
	d.begin_buyer("novice", c)
	check(d.cust.offer == c.price, "초보 구매 손님은 붙인 가격 그대로")
	var cash0 := d.cash
	d.sell_accept()
	check(d.cash == cash0 + c.price and not d.inv.has(c) and d.st.sold == 1, "판매: 현금 증가, 재고에서 빠짐")

	d = fresh()
	c = shelf_card(d, 1.0)
	d.begin_buyer("normal", c)
	var o: int = d.cust.offer
	check(o >= GameData.round_price(c.price * 0.8) and o <= GameData.round_price(c.price * 0.9), "일반 손님 제시가 0.8~0.9배 (%d / %d)" % [o, c.price])

	d = fresh()
	c = shelf_card(d, 1.0)
	d.begin_buyer("pro", c)
	var v: float = d.cust.v
	check(d.cust.offer == GameData.round_price(minf(c.price * 0.9, v * 0.95)), "고수 제시가 = min(가격x0.9, vx0.95)")

	# 고수는 실제 등급 기준: 결함 2개(B)인데 S로 판정해 붙였으면 v가 낮다
	d = fresh()
	c = CardInstance.from_dict({"set": 1, "no": 22, "center": 1, "crease": {"angle": 10, "offset": 0}})
	c.tag = "S"
	c.price = c.base()
	c.shelf = true
	d.inv.append(c)
	d.begin_buyer("pro", c)
	check(is_equal_approx(float(d.cust.v), c.base() * 0.6), "고수는 실제 등급(B) 기준으로 평가")

	# 정가 지키기
	d = fresh()
	c = shelf_card(d, 1.0)
	d.begin_buyer("normal", c)
	d.forced_rolls = [0.74]
	cash0 = d.cash
	d.sell_hold()
	check(d.cash == cash0 + c.price, "가격 <= v 이면 0.75 확률: roll 0.74면 정가에 팔림")
	d = fresh()
	c = shelf_card(d, 1.1)
	d.begin_buyer("normal", c)
	d.forced_rolls = [0.46]
	d.sell_hold()
	check(d.cust.result == "손님이 정가에는 안 산대요.", "v < 가격 <= v x 1.2 이면 0.45: roll 0.46이면 안 삼")
	d = fresh()
	c = shelf_card(d, 1.1)
	d.begin_buyer("pro", c)
	d.forced_rolls = [0.11]
	d.sell_hold()
	check(d.cust.result == "손님이 정가에는 안 산대요.", "고수이고 가격 > v 이면 0.1")

	# 가품 판매
	d = fresh()
	c = shelf_card(d, 1.0, true)
	d.begin_buyer("normal", c)
	d.forced_rolls = [0.39]
	cash0 = d.cash
	d.sell_accept()
	check(d.rep == 42 and d.cash == cash0 and not d.inv.has(c), "가품 들킴(일반 0.4): 평판 -8, 압수, 수입 없음")
	d = fresh()
	c = shelf_card(d, 1.0, true)
	d.begin_buyer("normal", c)
	d.forced_rolls = [0.41]
	d.sell_accept()
	check(d.st.fake_sold == 1 and d.rep == 50, "가품 안 들킴: 판매 기록")
	d = fresh()
	c = shelf_card(d, 1.0, true)
	d.begin_buyer("pro", c)
	d.forced_rolls = [0.89]
	d.sell_accept()
	check(d.rep == 42, "고수는 0.9 확률로 가품을 알아챔")


func test_leave_timing() -> void:
	print("[손님 교대]")
	var d := fresh()
	d.begin_seller("novice", genuine())
	d.reject()
	var m := d.minute
	d.step(float(GameData.rules.day.ending_seconds) - 0.1)
	check(not d.cust.is_empty(), "결과를 잠시 보여 주는 동안은 손님이 남아 있음")
	d.step(0.2)
	check(d.cust.is_empty() and d.next_at >= m + 2 and d.next_at <= m + 5 + 1, "떠나면 2~5분 뒤 다음 손님 (%d -> %d)" % [m, d.next_at])


# ---- 하루 전체 ----

## 봇: "honest" 정품은 희망가로 사고 가품은 지적, 판매는 수락. "pass" 다 돌려보냄
func run_day(s: int, bot: String) -> Dictionary:
	var d := Day.new(s)
	var sellers: Array = []
	d.customer_arrived.connect(func(c: Dictionary) -> void:
		if c.kind == "seller":
			var card: CardInstance = c.card
			sellers.append([c.type, card.set_id, card.no, card.fake, card.errs.duplicate(), card.defect_count(), c.ask]))
	d.open_shop()
	d.start_business()
	var guard := 0
	var min_cash := d.cash
	var rep_ok := true
	while d.summary.is_empty() and guard < 20000:
		guard += 1
		d.step(0.8)
		min_cash = mini(min_cash, d.cash)
		rep_ok = rep_ok and d.rep >= 0 and d.rep <= 100
		if d.cust.is_empty() or d.cust.state != "active":
			continue
		if d.cust.kind == "seller":
			var card: CardInstance = d.cust.card
			if bot == "pass":
				d.reject()
			elif card.fake:
				d.call_fake()
			else:
				d.select_grade(card.grade)
				if d.offer(int(d.cust.ask)) == "invalid":
					d.reject()
		else:
			if bot == "pass":
				d.sell_refuse()
			else:
				d.sell_accept()
	return {"day": d, "sellers": sellers, "min_cash": min_cash, "rep_ok": rep_ok, "guard": guard}


func test_full_day() -> void:
	print("[하루 전체]")
	var r := run_day(2026, "honest")
	var d: Day = r.day
	var s := d.summary
	check(not s.is_empty(), "정산까지 도달 (%d스텝)" % r.guard)
	check(d.minute == int(GameData.rules.day.close_minute) and d.phase == "closed", "18:00에 마감")
	check(r.min_cash >= 0 and r.rep_ok, "현금은 음수가 안 되고 평판은 0~100")
	check(s.served > 10, "손님 여러 명 (%d명)" % s.served)
	var expect_net := int(round(d.cash + d.inventory_value() - (float(d.start_snapshot.cash) + float(d.start_snapshot.inv))))
	check(s.net == expect_net, "총자산 변화 = 현금 + 재고 시세 - 시작값")
	check(s.cash_to == 200000 - s.spent + s.rev, "현금 = 시작 - 매입 지출 + 판매 수입")
	check(s.fake_bought == 0, "정직한 봇은 가품을 안 삼")
	check(String(s.accuracy).contains("정확"), "판정 정확도 문구: %s" % String(s.accuracy).substr(0, 40))
	print("  손님 %d, 매입 %d, 판매 %d, 적발 %d, 순이익 %s, 평판 %d" % [s.served, s.bought, s.sold, s.caught, UiStyle.won(s.net), d.rep])


func test_seed_reproducible() -> void:
	print("[시드 재현]")
	var a := run_day(42, "honest")
	var b := run_day(42, "honest")
	var c := run_day(42, "pass")
	var e := run_day(43, "honest")
	check(a.sellers == b.sellers and (a.day as Day).logs == (b.day as Day).logs, "같은 시드 + 같은 플레이 = 완전히 같은 하루")
	var n := mini(a.sellers.size(), c.sellers.size())
	check(n >= 8 and a.sellers.slice(0, n) == c.sellers.slice(0, n), "같은 시드면 흥정을 다르게 해도 판매 손님·카드 순서가 같음 (%d명 비교)" % n)
	check(a.sellers != e.sellers, "다른 시드면 다른 손님")


## 완료 기준: "JSON 값을 바꾸면 게임에 반영된다". 메모리의 규칙 값을 바꿔 보고, 파일을 다시 읽으면 원래대로 돌아오는지 본다.
func test_json_driven() -> void:
	print("[JSON 반영]")
	var r: Dictionary = GameData.rules
	r.day.start_cash = 12345
	r.day.start_inventory.count = 2
	r.buy_negotiation.rep_fair = 7
	r.grades.multiplier.S = 0.5
	GameData.customers.sellers.novice.patience = 9
	var d := Day.new(3)
	d.open_shop()
	d.start_business()
	check(d.cash == 12345 and d.inv.size() == 2, "시작 현금·재고 수가 JSON 값을 따름")
	var c := genuine()
	check(is_equal_approx(c.value(), c.base() * 0.5), "등급 배율이 JSON 값을 따름")
	d.begin_seller("novice", c)
	check(d.cust.pat == 9, "손님 인내심이 customers.json 값을 따름")
	var p := GameData.round_price(c.value() * 0.6)
	d.cust.ask = p
	d.select_grade("S")
	d.offer(p)
	check(d.rep == 57, "평판 보상이 JSON 값을 따름 (%d)" % d.rep)
	GameData.reload()
	check(int(GameData.rules.day.start_cash) == 200000 and GameData.validate().is_empty(), "GameData.reload()로 파일 값 복원, 검증 통과")
