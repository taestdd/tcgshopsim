class_name NegotiationPanel
extends PanelContainer
## 오른쪽 흥정 패널. 모드: idle(대기 안내), buy(매입), sell(판매), result(결과).
## 버튼은 시그널만 보낸다. 규칙 판단은 5단계 게임 흐름이 맡는다.

signal grade_selected(grade: String)
signal offer_made(price: int)
signal fake_called
signal rejected
signal sell_accepted
signal sell_held
signal sell_refused

var _v: VBoxContainer
var _grade := ""
var _offer_edit: LineEdit
var _offer_btn: Button
var _cash_warn: Label
var _ask := 0
var _cash := 0
## 단축키 동작 -> 지금 화면의 버튼 (모드가 바뀔 때마다 새로 채움)
var _keys := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 0, 0, 0, 26))
	var sb: StyleBoxFlat = get_theme_stylebox("panel").duplicate()
	sb.border_width_left = 4
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 0
	sb.set_corner_radius_all(0)
	add_theme_stylebox_override("panel", sb)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_v = VBoxContainer.new()
	_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_v.add_theme_constant_override("separation", 20)
	scroll.add_child(_v)
	show_idle("prep")


func _clear() -> void:
	_keys.clear()
	_offer_edit = null
	_offer_btn = null
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()


func _title(text: String) -> void:
	_v.add_child(UiStyle.label(text, 34, 800))


func _note(text: String, bg := UiStyle.CREAM_DARK) -> Label:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiStyle.inset(bg, 14, 16))
	var l := UiStyle.label(text, 19, 500, UiStyle.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pc.add_child(l)
	_v.add_child(pc)
	return l


func _field(label_text: String, value: String, col := UiStyle.INK, size := 46) -> Label:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.add_child(UiStyle.label(label_text, 18, 600, UiStyle.INK_SOFT))
	var v := UiStyle.label(value, size, 800, col)
	box.add_child(v)
	_v.add_child(box)
	return v


func _btn(text: String, style: String, cb: Callable, parent: Control = null, action := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match style:
		"primary": UiStyle.primary(b, 26)
		"good": UiStyle.good(b, 26)
		_: UiStyle.style_button(b, UiStyle.PAPER, UiStyle.INK, 22, 700)
	b.pressed.connect(cb)
	(parent if parent else _v).add_child(b)
	_bind_key(b, action)
	return b


func _bind_key(b: BaseButton, action: String) -> void:
	if action.is_empty():
		return
	_keys[action] = b
	UiStyle.key_badge(b, Shortcuts.badge(action))


## 단축키 실행. 지금 화면에 그 버튼이 있고 눌러도 되는 상태일 때만 동작하고 true를 돌려준다.
func trigger(action: String) -> bool:
	if action == "sc_focus_offer":
		if _offer_edit and is_instance_valid(_offer_edit):
			_offer_edit.grab_focus()
			_offer_edit.select_all()
			return true
		return false
	var b: BaseButton = _keys.get(action)
	if b == null or not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
		return false
	if b.toggle_mode:
		b.button_pressed = true
	b.pressed.emit()
	return true


func offer_has_focus() -> bool:
	return _offer_edit != null and is_instance_valid(_offer_edit) and _offer_edit.has_focus()


# ---- 대기 ----

## phase: "prep" | "open" | "closed"
func show_idle(phase: String) -> void:
	_clear()
	_title("흥정 패널")
	match phase:
		"prep":
			_note("오늘은 시세가 고정된 첫 영업일이에요. 진열대 가격을 확인한 뒤 위의 [영업 시작]을 누르세요. 영업은 18:00에 끝나요.")
		"closed":
			_note("영업이 끝났어요. 정산 결과를 확인하세요.")
		_:
			_note("손님이 오면 여기서 등급을 판정하고 가격을 제시해요.")
	_note("하루 목표\n현금과 재고 가치를 늘리면서 평판도 지키기. 매입 권장가는 판매 시세의 60%예요.", Color("#ffe6dc"))


# ---- 매입 ----

func show_buy(ask: int, cash: int, selected_grade := "", offer := -1) -> void:
	_clear()
	_ask = ask
	_cash = cash
	_grade = selected_grade
	_title("매입 흥정")
	_field("손님 희망가", UiStyle.won(ask))

	_v.add_child(UiStyle.label("내 등급 판정 (필수)", 18, 600, UiStyle.INK_SOFT))
	var grades := HBoxContainer.new()
	grades.add_theme_constant_override("separation", 8)
	_v.add_child(grades)
	var group := ButtonGroup.new()
	var order: Array = GameData.grade_order()
	for gi in order.size():
		var g: String = order[gi]
		var b := Button.new()
		b.text = g
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.toggle(b, 28)
		b.button_pressed = g == selected_grade
		var gg: String = g
		b.pressed.connect(func() -> void:
			_grade = gg
			_offer_btn.disabled = false
			_check_cash()
			grade_selected.emit(gg))
		grades.add_child(b)
		_bind_key(b, "sc_grade_%d" % (gi + 1))

	_v.add_child(UiStyle.label("제시할 매입가", 18, 600, UiStyle.INK_SOFT))
	_offer_edit = LineEdit.new()
	_offer_edit.text = str(ask if offer < 0 else offer)
	_offer_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_offer_edit.text_changed.connect(func(_t: String) -> void: _check_cash())
	_offer_edit.text_submitted.connect(func(_t: String) -> void:
		_offer_edit.release_focus()
		_submit())
	_v.add_child(_offer_edit)
	var quick := GridContainer.new()
	quick.columns = 4
	quick.add_theme_constant_override("h_separation", 6)
	_v.add_child(quick)
	var quick_list: Array = GameData.rules.buy_negotiation.quick_offer_percents
	for qi in quick_list.size():
		var q = quick_list[qi]
		var b := Button.new()
		b.text = "%d%%" % int(q)
		b.tooltip_text = "희망가의 %d%%" % int(q)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_button(b, UiStyle.PAPER, UiStyle.INK, 19, 700)
		var pct := float(q)
		b.pressed.connect(func() -> void:
			_offer_edit.text = str(GameData.round_price(_ask * pct / 100.0))
			_check_cash())
		quick.add_child(b)
		_bind_key(b, "sc_quick_%d" % (qi + 1))
	_v.add_child(UiStyle.label("희망가 기준 빠른 입력", 15, 500, UiStyle.INK_SOFT))
	_cash_warn = UiStyle.label("현금이 부족해요.", 18, 700, UiStyle.BAD)
	_v.add_child(_cash_warn)

	_offer_btn = _btn("이 가격 제시하기", "primary", _submit, null, "sc_confirm")
	_offer_btn.disabled = selected_grade.is_empty()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_v.add_child(row)
	_btn("가품이에요", "", func() -> void: fake_called.emit(), row, "sc_fake")
	_btn("돌려보내기", "", func() -> void: rejected.emit(), row, "sc_reject")
	_note("판정은 진열 가격의 기준이 돼요. 카드를 사면 손님이 떠나고, 가품 여부는 장사를 마친 뒤 밝혀져요.")
	_check_cash()


func offer_value() -> int:
	return int(_offer_edit.text.replace(",", "").to_int()) if _offer_edit else 0


func selected_grade() -> String:
	return _grade


func _check_cash() -> void:
	var over := offer_value() > _cash
	_cash_warn.visible = over
	if _offer_btn:
		_offer_btn.disabled = _grade.is_empty() or over or offer_value() <= 0


func _submit() -> void:
	if _grade.is_empty() or offer_value() <= 0 or offer_value() > _cash:
		return
	offer_made.emit(offer_value())


# ---- 판매 ----

## card: 진열대에서 손님이 고른 카드. list_price: 붙여 둔 가격. offer: 손님 제시가
func show_sell(card: CardInstance, list_price: int, offer: int) -> void:
	_clear()
	_title("판매 흥정")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiStyle.inset(UiStyle.CREAM_DARK, 14, 12))
	pc.add_child(row)
	_v.add_child(pc)
	var tex := TextureRect.new()
	tex.texture = CardThumb.emoji_texture(card.definition().emoji)
	tex.custom_minimum_size = Vector2(64, 64)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(tex)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	info.add_child(UiStyle.label(card.definition().name, 26, 800))
	info.add_child(UiStyle.label("%s %s · 내 판정 %s등급" % [GameData.get_set(card.set_id).symbol, card.shown_number(), card.tag], 18, 500, UiStyle.INK_SOFT))
	_field("붙여 둔 가격", UiStyle.won(list_price))
	_field("손님 제시가", UiStyle.won(offer), UiStyle.ACCENT)
	_btn("판매하기" if offer >= list_price else "그 가격에 팔기", "good", func() -> void: sell_accepted.emit(), null, "sc_confirm")
	if offer < list_price:
		_btn("정가는 지킬게요", "", func() -> void: sell_held.emit(), null, "sc_hold")
	_btn("안 팔아요", "", func() -> void: sell_refused.emit(), null, "sc_reject")


# ---- 결과 ----

func show_result(title: String, text: String) -> void:
	_clear()
	_title(title)
	_note(text)
