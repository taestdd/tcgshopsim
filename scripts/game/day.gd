class_name Day
extends RefCounted
## 하루 영업 한 판의 상태와 규칙 (요청서 "게임 흐름과 규칙 수식"). 화면과 독립적이라 헤드리스로 시험할 수 있다.
## 수치는 모두 rules.json, customers.json, lines_ko.json 에서 읽는다.
##
## 난수는 용도별로 네 줄기를 쓴다 (모두 같은 시드에서 갈라져 나옴):
##   flow   : 구매/판매 손님 갈림, 다음 손님까지 간격
##   seller : 판매 손님 유형·카드 (플레이어 선택과 무관하게 같은 순서)
##   buyer  : 구매 손님 유형·고를 카드·제시가
##   roll   : 흥정 결과 (수락, 정가 구매, 가품 들킴)
## 그래서 같은 시드면 플레이어가 어떻게 흥정하든 판매 손님과 카드가 같은 순서로 나온다.

signal changed                              ## 현금·평판·시각·재고가 바뀜
signal phase_changed(phase: String)         ## start, prep, open, closed
signal customer_arrived(c: Dictionary)
signal customer_updated(c: Dictionary)      ## 역제안, 표정, 인내심
signal customer_ending(c: Dictionary)       ## 결과가 정해짐 (잠시 후 떠남)
signal customer_left(c: Dictionary)
signal logged(entry: Dictionary)            ## {time, text, kind}
signal settled(summary: Dictionary)


var seed_value: int
var phase := "start"
var cash := 0
var rep := 0
var minute := 0
var next_at := 0
var inv: Array[CardInstance] = []
var cust: Dictionary = {}       ## 비어 있으면 손님 없음
var tag := ""                   ## 지금 매입 손님 카드에 내가 고른 등급
var logs: Array[Dictionary] = []
var st := {}
var start_snapshot := {}
var bought_cards: Array[CardInstance] = []
var summary := {}

## 테스트용: 비어 있지 않으면 roll 난수 대신 앞에서부터 꺼내 쓴다
var forced_rolls: Array[float] = []

var rng_flow := RandomNumberGenerator.new()
var rng_seller := RandomNumberGenerator.new()
var rng_buyer := RandomNumberGenerator.new()
var rng_roll := RandomNumberGenerator.new()
var factory_seller: CardFactory
var factory_stock: CardFactory

var _tick_acc := 0.0
var _ending_left := -1.0
var _settle_left := -1.0
var _uid := 0

var R: Dictionary:
	get: return GameData.rules
var C: Dictionary:
	get: return GameData.customers


func _init(s: int) -> void:
	seed_value = s
	rng_flow.seed = hash([s, "flow"])
	rng_seller.seed = hash([s, "seller"])
	rng_buyer.seed = hash([s, "buyer"])
	rng_roll.seed = hash([s, "roll"])
	var rng_stock := RandomNumberGenerator.new()
	rng_stock.seed = hash([s, "stock"])
	factory_seller = CardFactory.new(rng_seller)
	factory_stock = CardFactory.new(rng_stock)
	var d: Dictionary = R.day
	cash = int(d.start_cash)
	rep = int(d.start_rep)
	minute = int(d.open_minute)
	st = {"served": 0, "bought": 0, "spent": 0, "sold": 0, "rev": 0, "fake_bought": 0, "fake_spent": 0, "fake_sold": 0, "caught": 0}


# =====================================================================
# 하루 진행
# =====================================================================

## 시작 화면 -> 준비: 정품 재고를 시세 가격으로 진열해 둔다
func open_shop() -> void:
	var si: Dictionary = R.day.start_inventory
	for i in int(si.count):
		var c := factory_stock.make_card(false, si.rarity_weights)
		c.id = _next_id()
		c.tag = c.grade
		c.buy = GameData.round_price(c.value() * float(si.buy_ratio))
		c.price = GameData.round_price(c.value())
		c.shelf = true
		inv.append(c)
	start_snapshot = {"cash": cash, "rep": rep, "inv": inventory_value()}
	_set_phase("prep")
	log_line("가게 문을 열 준비를 해요.")


func start_business() -> void:
	if phase != "prep":
		return
	next_at = minute + int(R.day.first_customer_delay)
	_set_phase("open")
	log_line("영업 시작!", "good")


## 실제 경과 시간(초)만큼 진행한다. GameState가 매 프레임 부르고, 테스트는 직접 부른다.
func step(delta: float) -> void:
	if _ending_left >= 0.0:
		_ending_left -= delta
		if _ending_left < 0.0:
			_finish_customer()
	if _settle_left >= 0.0:
		_settle_left -= delta
		if _settle_left < 0.0:
			_settle()
	if phase != "open":
		return
	_tick_acc += delta
	var spm := float(R.day.seconds_per_minute)
	while _tick_acc >= spm and phase == "open":
		_tick_acc -= spm
		_tick()


func _tick() -> void:
	var close := int(R.day.close_minute)
	if minute < close:
		minute += 1
		changed.emit()
	if cust.is_empty() and minute < close and minute >= next_at:
		spawn()
	_check_end()


func _check_end() -> void:
	if phase == "open" and minute >= int(R.day.close_minute) and cust.is_empty():
		_set_phase("closed")
		_settle_left = float(R.day.settle_delay)


func _set_phase(p: String) -> void:
	phase = p
	phase_changed.emit(p)
	changed.emit()


# =====================================================================
# 손님
# =====================================================================

func spawn() -> void:
	# 갈림 난수는 진열대가 비어 있어도 항상 뽑는다 (난수 줄기가 어긋나지 않게)
	var want_buyer := rng_flow.randf() < float(R.sell_negotiation.buyer_chance)
	var shelf := shelf_cards()
	if want_buyer and not shelf.is_empty():
		var pick: CardInstance = shelf[rng_buyer.randi_range(0, shelf.size() - 1)]
		begin_buyer(_pick_weighted(rng_buyer, C.buyers), pick)
	else:
		var type := _pick_weighted(rng_seller, C.sellers)
		var fake := rng_seller.randf() < float(C.sellers[type].fake_chance)
		var card := factory_seller.make_card(fake)
		card.id = _next_id()
		begin_seller(type, card)


## 판매(매입) 손님을 세운다. 테스트에서는 직접 부른다.
func begin_seller(type: String, card: CardInstance) -> void:
	var t: Dictionary = C.sellers[type]
	var basis := float(card.base()) if t.basis == "base" else card.value()
	var ask_r: Array = t.ask
	var ask := GameData.round_price(basis * rng_seller.randf_range(float(ask_r[0]), float(ask_r[1])))
	var lines: Dictionary = GameData.lines.seller[type]
	cust = {
		"kind": "seller", "type": type, "card": card,
		"face": rng_seller.randi(), "mood": "smile",
		"ask": ask, "min": GameData.round_price(basis * float(t.min)),
		"pat": int(t.patience), "max": int(t.patience),
		"state": "active", "result": "",
	}
	var open_lines: Array = lines.open
	cust.line = "%s %s" % [open_lines[rng_seller.randi_range(0, open_lines.size() - 1)], (lines.ask as String).replace("{p}", UiStyle.won(ask))]
	tag = ""
	customer_arrived.emit(cust)


## 구매 손님을 세운다.
func begin_buyer(type: String, card: CardInstance) -> void:
	var t: Dictionary = C.buyers[type]
	var grade := card.tag if card.fake or t.grade_basis == "tag" else card.grade
	var v := card.base() * GameData.grade_multiplier(grade)
	var sn: Dictionary = R.sell_negotiation
	cust = {"kind": "buyer", "type": type, "card": card, "v": v, "face": rng_buyer.randi(), "mood": "smile", "state": "active", "result": "", "pat": 0, "max": 0}
	if card.price > v * float(sn.too_expensive_ratio):
		cust.mood = "annoyed"
		cust.line = GameData.line("buyer.too_expensive", {"name": card.definition().name, "p": UiStyle.won(card.price)})
		cust.offer = 0
		customer_arrived.emit(cust)
		log_line("%s 너무 비싸서 손님이 떠남" % card.definition().name, "bad")
		_end("가격이 비싸서 손님이 그냥 갔어요.")
		return
	var offer: int
	match String(t.offer):
		"list":
			offer = card.price
		"ratio":
			var r: Array = sn.normal_offer_ratio
			offer = GameData.round_price(card.price * rng_buyer.randf_range(float(r[0]), float(r[1])))
		_:
			offer = GameData.round_price(minf(card.price * float(sn.pro_offer_price_ratio), v * float(sn.pro_offer_value_ratio)))
	cust.offer = offer
	var nm: String = card.definition().name
	if offer == card.price:
		cust.line = GameData.line("buyer.full_price", {"name": nm})
	else:
		cust.line = GameData.line("buyer.haggle", {"name": nm, "list": UiStyle.won(card.price), "p": UiStyle.won(offer)})
	customer_arrived.emit(cust)


# =====================================================================
# 매입 흥정 (플레이어 행동)
# =====================================================================

func select_grade(g: String) -> void:
	tag = g


## 매입가 제시. 돌려주는 값: "deal", "counter", "angry", "invalid"
func offer(price: int) -> String:
	if not _active("seller") or tag.is_empty() or price <= 0 or price > cash:
		return "invalid"
	var bn: Dictionary = R.buy_negotiation
	var ask: int = cust.ask
	var mn: int = cust.min
	if price >= ask * float(bn.instant_accept_ratio):
		_deal(price)
		return "deal"
	if price >= mn:
		var p := float(bn.accept_base) + float(bn.accept_slope) * float(price - mn) / maxf(1.0, float(ask - mn))
		if _roll() < p:
			_deal(price)
			return "deal"
	cust.pat -= 1
	var type: String = cust.type
	if cust.pat <= 0:
		cust.mood = "angry"
		cust.line = GameData.line("seller_react.angry_urgent" if type == "urgent" else "seller_react.angry")
		if bool(C.sellers[type].angry_rep):
			change_rep(int(bn.rep_angry_leave), "흥정 중 손님이 화나서 떠남")
		_end("손님이 화가 나서 떠났어요.")
		return "angry"
	cust.ask = GameData.round_price(maxf(mn, (ask + price) / 2.0))
	cust.mood = "angry" if cust.pat == 1 else "neutral"
	cust.line = (GameData.lines.seller[type].counter as String).replace("{p}", UiStyle.won(cust.ask))
	customer_updated.emit(cust)
	return "counter"


func _deal(price: int) -> void:
	var card: CardInstance = cust.card
	var bn: Dictionary = R.buy_negotiation
	cash -= price
	card.tag = tag
	card.buy = price
	card.price = GameData.round_price(card.base() * GameData.grade_multiplier(tag))
	card.shelf = false
	inv.append(card)
	bought_cards.append(card)
	st.bought += 1
	st.spent += price
	if card.fake:
		st.fake_bought += 1
		st.fake_spent += price
	log_line("%s %s에 매입" % [card.definition().name, UiStyle.won(price)])
	if not card.fake:
		var ratio := price / (card.value() * float(R.pricing.buy_ratio))
		var fair: Array = bn.fair_ratio
		if (bn.lowball_types as Array).has(cust.type) and ratio < float(bn.lowball_ratio):
			change_rep(int(bn.rep_lowball), "후려치기 매입")
		elif ratio >= float(fair[0]) and ratio <= float(fair[1]):
			change_rep(int(bn.rep_fair), "공정한 매입가")
		if cust.type == "pro" and ratio >= float(bn.pro_bonus_ratio):
			change_rep(int(bn.rep_pro_bonus), "고수와 거래 성사")
	cust.mood = "happy"
	cust.line = GameData.line("seller_react.deal_scam" if cust.type == "scam" else "seller_react.deal")
	_end("%s에 매입했어요. 재고에 들어갔어요." % UiStyle.won(price))


func call_fake() -> void:
	if not _active("seller"):
		return
	var bn: Dictionary = R.buy_negotiation
	if (cust.card as CardInstance).fake:
		st.caught += 1
		cust.mood = "annoyed"
		cust.line = GameData.line("seller_react.fake_caught")
		change_rep(int(bn.rep_fake_caught), "가품 적발")
		_end("가품을 적발했어요!")
	else:
		cust.mood = "angry"
		cust.line = GameData.line("seller_react.false_accuse")
		change_rep(int(bn.rep_false_accuse), "정품을 가품 취급")
		_end("정품을 가품으로 몰았어요.")


func reject() -> void:
	if not _active("seller"):
		return
	cust.mood = "annoyed"
	cust.line = GameData.line("seller_react.reject")
	_end("돌려보냈어요.")


# =====================================================================
# 판매 흥정 (플레이어 행동)
# =====================================================================

func sell_accept() -> void:
	if _active("buyer"):
		_sell(int(cust.offer))


func sell_hold() -> void:
	if not _active("buyer"):
		return
	var card: CardInstance = cust.card
	var v: float = cust.v
	var sn: Dictionary = R.sell_negotiation
	var p := 0.0
	for h: Dictionary in sn.hold_accept:
		if h.max_ratio == null or card.price <= v * float(h.max_ratio):
			p = float(h.chance)
			break
	if cust.type == "pro" and card.price > v:
		p = float(sn.hold_pro_overprice_chance)
	if _roll() < p:
		cust.line = GameData.line("buyer.hold_yes")
		_sell(card.price)
	else:
		cust.mood = "annoyed"
		cust.line = GameData.line("buyer.hold_no")
		_end("손님이 정가에는 안 산대요.")


func sell_refuse() -> void:
	if not _active("buyer"):
		return
	cust.mood = "annoyed"
	cust.line = GameData.line("buyer.refuse")
	_end("판매를 거절했어요.")


func _sell(price: int) -> void:
	var card: CardInstance = cust.card
	var sn: Dictionary = R.sell_negotiation
	var detect: Dictionary = sn.fake_detect_chance
	if card.fake and _roll() < float(detect.get(cust.type, detect.default)):
		inv.erase(card)
		cust.mood = "angry"
		cust.line = GameData.line("buyer.fake_found")
		change_rep(int(sn.rep_fake_sold_caught), "가품 판매 적발")
		_end("가품이 들통났어요. 카드는 압수됐어요.")
		return
	cash += price
	inv.erase(card)
	st.sold += 1
	st.rev += price
	if card.fake:
		st.fake_sold += 1
	log_line("%s %s에 판매" % [card.definition().name, UiStyle.won(price)], "good")
	cust.mood = "happy"
	cust.line = GameData.line("buyer.thanks")
	_end("%s에 팔았어요." % UiStyle.won(price))


# =====================================================================
# 손님 마무리
# =====================================================================

func _end(result: String) -> void:
	cust.state = "ending"
	cust.result = result
	cust.pat = 0
	cust.max = 0
	st.served += 1
	_ending_left = float(R.day.ending_seconds)   # 결과를 보여 주고 떠나기까지 (실제 초)
	customer_ending.emit(cust)
	changed.emit()


func _finish_customer() -> void:
	var c := cust
	cust = {}
	tag = ""
	var gap: Array = R.day.next_customer_gap
	next_at = minute + rng_flow.randi_range(int(gap[0]), int(gap[1]))
	customer_left.emit(c)
	_check_end()


func _active(kind: String) -> bool:
	return not cust.is_empty() and cust.kind == kind and cust.state == "active"


# =====================================================================
# 재고·평판·기록
# =====================================================================

func shelf_cards() -> Array[CardInstance]:
	var out: Array[CardInstance] = []
	for c in inv:
		if c.shelf:
			out.append(c)
	return out


func set_shelf(c: CardInstance, on: bool) -> bool:
	if on and not c.shelf and shelf_cards().size() >= int(R.day.shelf_max):
		return false
	c.shelf = on
	changed.emit()
	return true


func set_price(c: CardInstance, price: int) -> void:
	c.price = GameData.round_price(price)
	changed.emit()


## 재고 시세 가치 (가품은 0)
func inventory_value() -> float:
	var t := 0.0
	for c in inv:
		t += c.value()
	return t


func change_rep(d: int, why: String) -> void:
	rep = clampi(rep + d, int(R.day.rep_min), int(R.day.rep_max))
	log_line("평판 %s%d · %s" % ["+" if d > 0 else "", d, why], "good" if d > 0 else "bad")
	changed.emit()


func log_line(text: String, kind := "") -> void:
	var e := {"time": UiStyle.hhmm(minute), "text": text, "kind": kind}
	logs.append(e)
	logged.emit(e)


# =====================================================================
# 정산
# =====================================================================

func _settle() -> void:
	var inv_v := inventory_value()
	var fake_left := 0
	for c in inv:
		if c.fake:
			fake_left += 1
	summary = {
		"served": st.served, "bought": st.bought, "sold": st.sold,
		"net": int(round(cash + inv_v - (float(start_snapshot.cash) + float(start_snapshot.inv)))),
		"rep_from": start_snapshot.rep, "rep_to": rep,
		"cash_from": start_snapshot.cash, "cash_to": cash,
		"inv_from": start_snapshot.inv, "inv_to": inv_v,
		"spent": st.spent, "rev": st.rev,
		"fake_bought": st.fake_bought, "fake_spent": st.fake_spent, "fake_left": fake_left,
		"fake_sold": st.fake_sold, "caught": st.caught,
		"accuracy": accuracy_text(),
		"grading": grading_rows(),
	}
	settled.emit(summary)


func accuracy_text() -> String:
	var genuine := bought_cards.filter(func(c: CardInstance) -> bool: return not c.fake)
	if genuine.is_empty():
		return "매입한 정품 없음"
	var ok := genuine.filter(func(c: CardInstance) -> bool: return c.tag == c.grade).size()
	return "%d장 중 %d장 정확" % [genuine.size(), ok]


## 매입한 정품마다 판정 등급과 실제 등급 (정산 화면의 표)
func grading_rows() -> Array:
	var out := []
	for c in bought_cards:
		if not c.fake:
			out.append({"emoji": c.definition().emoji, "name": c.definition().name, "no": c.shown_number(), "tag": c.tag, "grade": c.grade})
	return out


# ---- 도우미 ----

func _roll() -> float:
	if not forced_rolls.is_empty():
		return forced_rolls.pop_front()
	return rng_roll.randf()


func _pick_weighted(r: RandomNumberGenerator, table: Dictionary) -> String:
	var total := 0.0
	for k in table:
		if table[k] is Dictionary:
			total += float(table[k].weight)
	var x := r.randf() * total
	for k in table:
		if table[k] is Dictionary:
			x -= float(table[k].weight)
			if x < 0.0:
				return k
	for k in table:
		if table[k] is Dictionary:
			return k
	return ""


func _next_id() -> int:
	_uid += 1
	return _uid
