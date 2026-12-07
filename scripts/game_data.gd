extends Node
## 게임 데이터(data/*.json)를 읽어 두는 autoload. 이름: GameData
## 규칙 수치는 코드에 두지 말고 여기서 꺼내 쓴다.

const DATA_DIR := "res://data/"

var cards_doc: Dictionary = {}
var rarity_doc: Dictionary = {}
var rules: Dictionary = {}
var customers: Dictionary = {}
var lines: Dictionary = {}

## 세트 목록 (cards.json의 sets 그대로, id 순)
var sets: Array = []
## "세트id:번호" -> 카드 정의 Dictionary {set, no, emoji, name, rarity, base}
var _card_by_key: Dictionary = {}
## 희귀도 -> 카드 정의 배열
var _cards_by_rarity: Dictionary = {}


func _init() -> void:
	reload()


## JSON을 다시 읽는다. 밸런싱 중 게임을 재시작하지 않고 값을 바꿔 볼 때도 쓴다.
func reload() -> void:
	cards_doc = _load_json("cards.json")
	rarity_doc = _load_json("rarity.json")
	rules = _load_json("rules.json")
	customers = _load_json("customers.json")
	lines = _load_json("lines_ko.json")
	_index_cards()
	for msg in validate():
		push_warning("[GameData] " + msg)


func _load_json(file: String) -> Dictionary:
	var path := DATA_DIR + file
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("[GameData] %s 를 읽지 못했어요 (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		push_error("[GameData] %s %d번째 줄: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data


func _index_cards() -> void:
	sets = cards_doc.get("sets", [])
	_card_by_key.clear()
	_cards_by_rarity.clear()
	for s: Dictionary in sets:
		var sid := int(s.id)
		for c: Dictionary in s.cards:
			var def := {
				"set": sid,
				"no": int(c.no),
				"emoji": c.emoji,
				"name": c.name,
				"rarity": c.rarity,
				"base": int(c.base),
			}
			_card_by_key["%d:%d" % [sid, def.no]] = def
			if not _cards_by_rarity.has(def.rarity):
				_cards_by_rarity[def.rarity] = []
			_cards_by_rarity[def.rarity].append(def)


# ---- 조회 ----

func get_set(set_id: int) -> Dictionary:
	for s: Dictionary in sets:
		if int(s.id) == set_id:
			return s
	return {}


func get_card(set_id: int, no: int) -> Dictionary:
	return _card_by_key.get("%d:%d" % [set_id, no], {})


func cards_of_rarity(rarity: String) -> Array:
	return _cards_by_rarity.get(rarity, [])


func all_cards() -> Array:
	return _card_by_key.values()


func rarity_info(rarity: String) -> Dictionary:
	return rarity_doc.get("rarities", {}).get(rarity, {})


func rarity_order() -> Array:
	return rarity_doc.get("order", [])


func cards_per_set() -> int:
	return int(cards_doc.get("cards_per_set", 30))


# ---- 등급과 가격 ----

func grade_order() -> Array:
	return rules.grades.order


func grade_multiplier(grade: String) -> float:
	return float(rules.grades.multiplier.get(grade, 0.0))


## 결함 수 -> 등급. 마지막 등급(D)에서 멈춘다.
func grade_for_defects(n: int) -> String:
	var order: Array = grade_order()
	return order[mini(n, order.size() - 1)]


## 금액을 round_to(100원) 단위로 반올림. 최소 한 단위. JS Math.round와 같게 .5는 올림.
func round_price(x: float) -> int:
	var unit := int(rules.pricing.round_to)
	return maxi(unit, int(floor(x / unit + 0.5)) * unit)


## 판매 시세 = S등급 시세 x 등급 배율
func sell_price(base: int, grade: String) -> float:
	return base * grade_multiplier(grade)


## 매입 권장가 = 판매 시세 x buy_ratio
func buy_price(base: int, grade: String) -> float:
	return sell_price(base, grade) * float(rules.pricing.buy_ratio)


# ---- 대사 ----

func line(path: String, vars: Dictionary = {}) -> String:
	var node: Variant = lines
	for key in path.split("."):
		if node is Dictionary and node.has(key):
			node = node[key]
		else:
			return path
	var text: String = node if node is String else str(node)
	for k in vars:
		text = text.replace("{%s}" % k, str(vars[k]))
	return text


# ---- 검증 ----

## 데이터끼리 어긋난 곳을 찾아 메시지로 돌려준다. 비어 있으면 정상.
func validate() -> Array[String]:
	var out: Array[String] = []
	var per_set := cards_per_set()
	var rars: Dictionary = rarity_doc.get("rarities", {})
	for s: Dictionary in sets:
		if s.cards.size() != per_set:
			out.append("세트 %s 카드 수 %d (기대 %d)" % [s.id, s.cards.size(), per_set])
		for c: Dictionary in s.cards:
			var r: Dictionary = rars.get(c.rarity, {})
			if r.is_empty():
				out.append("세트 %s %s번: 모르는 희귀도 %s" % [s.id, c.no, c.rarity])
			elif int(c.no) < int(r.no_from) or int(c.no) > int(r.no_to):
				out.append("세트 %s %s번: 희귀도 %s 번호 범위 밖" % [s.id, c.no, c.rarity])
	for key in ["grades", "pricing", "day", "inspection", "card_gen", "fake", "buy_negotiation", "sell_negotiation"]:
		if not rules.has(key):
			out.append("rules.json에 %s 가 없어요" % key)
	return out
