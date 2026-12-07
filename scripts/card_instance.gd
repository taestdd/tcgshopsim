class_name CardInstance
extends RefCounted
## 손님이 가져오는 실물 카드 한 장. 요청서의 "카드 인스턴스" JSON과 1:1로 대응한다.
## 결함 좌표는 프로토타입 기준(카드 폭 200, 높이 280) 단위.

const SIDE_TOP := 0
const SIDE_RIGHT := 1
const SIDE_BOTTOM := 2
const SIDE_LEFT := 3

const ERR_KINDS: Array[String] = ["num", "sym", "font", "rar", "holo", "uv"]

var id: int = 0
var set_id: int = 1
var no: int = 1
var fake: bool = false
## 가품 오류: num, sym, font, rar, holo, uv 의 조합
var errs: Array[String] = []
## num 오류일 때 찍힌 번호 (예: "033/030", "026/031"). 없으면 ""
var fake_no: String = ""
## rar 오류일 때 찍힌 희귀도 키. 없으면 ""
var fake_rarity: String = ""

## 면별 결함. wear: [{side, t, len, depth}], scratch: {x, y, angle, phi, seed} 또는 빈 Dictionary
var front_wear: Array[Dictionary] = []
var front_scratch: Dictionary = {}
var back_wear: Array[Dictionary] = []
var back_scratch: Dictionary = {}
## 구김 {angle, offset}. 없으면 빈 Dictionary
var crease: Dictionary = {}
## 센터링: -1 왼쪽 쏠림, 0 정상, 1 오른쪽 쏠림
var center: int = 0

## 실제 등급 (결함 수로 계산)
var grade: String = "S"

## 재고 관리용
var tag: String = ""      ## 플레이어 판정 등급. 없으면 ""
var shelf: bool = false
var price: int = 0
var buy: int = 0


func definition() -> Dictionary:
	return GameData.get_card(set_id, no)


func base() -> int:
	return int(definition().get("base", 0))


func rarity() -> String:
	return definition().get("rarity", "C")


func defect_count() -> int:
	return front_wear.size() + back_wear.size() \
		+ (0 if front_scratch.is_empty() else 1) \
		+ (0 if back_scratch.is_empty() else 1) \
		+ (0 if crease.is_empty() else 1) \
		+ (0 if center == 0 else 1)


func compute_grade() -> String:
	grade = GameData.grade_for_defects(defect_count())
	return grade


## 실제 가치: 정품이면 S등급 시세 x 실제 등급 배율, 가품이면 0
func value() -> float:
	return 0.0 if fake else GameData.sell_price(base(), grade)


func has_err(kind: String) -> bool:
	return errs.has(kind)


## 카드에 찍혀 보이는 번호 문자열
func shown_number() -> String:
	if not fake_no.is_empty():
		return fake_no
	return "%03d/%03d" % [no, GameData.cards_per_set()]


## 카드에 찍혀 보이는 희귀도 키
func shown_rarity() -> String:
	return fake_rarity if not fake_rarity.is_empty() else rarity()


## 아트에 홀로 반사가 있는지 (SR, SEC, 또는 holo 오류)
func is_holo() -> bool:
	return has_err("holo") or bool(GameData.rarity_info(rarity()).get("holo", false))


# ---- 직렬화 (시뮬레이터 복사/붙여넣기, 버그 재현용) ----

func to_dict() -> Dictionary:
	return {
		"id": id,
		"set": set_id, "no": no, "fake": fake,
		"errs": errs.duplicate(),
		"fake_no": fake_no, "fake_rarity": fake_rarity,
		"front": {"wear": _dup_list(front_wear), "scratch": _or_null(front_scratch)},
		"back": {"wear": _dup_list(back_wear), "scratch": _or_null(back_scratch)},
		"crease": _or_null(crease),
		"center": center,
		"grade": grade,
		"tag": tag if not tag.is_empty() else null,
		"shelf": shelf, "price": price, "buy": buy,
	}


func to_json() -> String:
	return JSON.stringify(to_dict(), "  ", false)


static func from_dict(d: Dictionary) -> CardInstance:
	var c := CardInstance.new()
	c.id = int(d.get("id", 0))
	c.set_id = int(d.get("set", 1))
	c.no = int(d.get("no", 1))
	for e in d.get("errs", []):
		c.errs.append(str(e))
	c.fake = bool(d.get("fake", false)) or not c.errs.is_empty()
	c.fake_no = _str(d.get("fake_no"))
	c.fake_rarity = _str(d.get("fake_rarity"))
	var f: Dictionary = d.get("front", {})
	var b: Dictionary = d.get("back", {})
	c.front_wear = _wear_list(f.get("wear", []))
	c.back_wear = _wear_list(b.get("wear", []))
	c.front_scratch = _scratch(f.get("scratch"))
	c.back_scratch = _scratch(b.get("scratch"))
	var k: Variant = d.get("crease")
	if k is Dictionary and not k.is_empty():
		c.crease = {"angle": float(k.get("angle", 0)), "offset": float(k.get("offset", 0))}
	c.center = clampi(int(d.get("center", 0)), -1, 1)
	c.compute_grade()   # 등급은 저장값을 믿지 않고 결함에서 다시 계산
	c.tag = _str(d.get("tag"))
	c.shelf = bool(d.get("shelf", false))
	c.price = int(d.get("price", 0))
	c.buy = int(d.get("buy", 0))
	return c


## 잘못된 JSON이면 null (엔진 오류를 찍지 않는다)
static func from_json(text: String) -> CardInstance:
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return null
	return from_dict(json.data)


func clone() -> CardInstance:
	return CardInstance.from_dict(to_dict())


static func _str(v: Variant) -> String:
	return "" if v == null else str(v)


static func _or_null(d: Dictionary) -> Variant:
	return null if d.is_empty() else d.duplicate()


static func _dup_list(a: Array[Dictionary]) -> Array:
	var out := []
	for x in a:
		out.append(x.duplicate())
	return out


static func _wear_list(a: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w: Dictionary in a:
		out.append({
			"side": clampi(int(w.get("side", 0)), 0, 3),
			"t": float(w.get("t", 0.5)),
			"len": float(w.get("len", 12)),
			"depth": float(w.get("depth", 3)),
		})
	return out


static func _scratch(v: Variant) -> Dictionary:
	if not (v is Dictionary) or v.is_empty():
		return {}
	return {
		"x": float(v.get("x", 60)),
		"y": float(v.get("y", 120)),
		"angle": float(v.get("angle", 0)),
		"phi": float(v.get("phi", 0)),
		"seed": int(v.get("seed", 1)),
	}
