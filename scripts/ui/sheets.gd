class_name Sheets
extends RefCounted
## 팝오버와 모달에 들어가는 내용물을 만든다. 상태는 받지 않고 넘겨받은 값만 그린다.


static func _rich(bbcode: String, size := 19) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = false
	r.add_theme_font_override("normal_font", UiStyle.font(500))
	r.add_theme_font_override("bold_font", UiStyle.font(800))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", UiStyle.INK)
	r.text = bbcode
	return r


static func _note(text: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiStyle.inset(UiStyle.CREAM_DARK, 12, 14))
	pc.add_child(_rich(text, 18))
	return pc


static func _h(text: String) -> Label:
	return UiStyle.label(text, 22, 800)


## 표: rows의 각 칸은 String 또는 Control. right_cols는 오른쪽 정렬할 열 번호.
## expand_col: 남는 폭을 차지할 열
static func table(headers: Array, rows: Array, right_cols: Array = [], size := 18, expand_col := 1) -> GridContainer:
	var g := GridContainer.new()
	g.columns = headers.size()
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	for i in headers.size():
		var l := UiStyle.label(headers[i], size - 2, 700, UiStyle.INK_SOFT)
		if right_cols.has(i):
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL if i == expand_col else Control.SIZE_FILL
		g.add_child(l)
	for r in rows:
		for i in r.size():
			var cell: Variant = r[i]
			var node: Control
			if cell is Control:
				node = cell
			else:
				var l := UiStyle.label(str(cell), size, 600)
				if right_cols.has(i):
					l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				node = l
			node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			g.add_child(node)
	return g


# ---- 시세표 책자 ----

## 세트 탭 + 번호·카드·희귀도·S등급 시세 표.
## highlight_no: 이 번호 줄을 강조하고 그 줄을 meta "highlight"로 돌려준다 (0이면 없음).
## 표에 없는 번호(가품에 찍힌 031~036 등)면 그 사실을 맨 위에 알린다.
static func price_book(set_id := 1, highlight_no := 0) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(UiStyle.label("오늘의 고정 시세 · 판매 시세 = S등급 시세 × 등급 배율", 17, 500, UiStyle.INK_SOFT))
	var per := GameData.cards_per_set()
	if highlight_no > per:
		v.add_child(_note("카드에 찍힌 번호 [b]%03d[/b]은 시세표에 없어요." % highlight_no))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var holder := VBoxContainer.new()
	v.add_child(holder)
	var group := ButtonGroup.new()
	var show := func(sid: int, hl: int) -> void:
		for c in holder.get_children():
			c.queue_free()
		var rows := []
		for no in range(1, per + 1):
			var d := GameData.get_card(sid, no)
			var r := GameData.rarity_info(d.rarity)
			if no == hl:
				var num := UiStyle.label("▶ %03d" % no, 18, 800, Color.WHITE)
				var sb := StyleBoxFlat.new()
				sb.bg_color = UiStyle.ACCENT
				sb.set_corner_radius_all(8)
				sb.content_margin_left = 8
				sb.content_margin_right = 8
				num.add_theme_stylebox_override("normal", sb)
				var name_row := CardThumb.row(d.emoji, d.name, 30, 18, 800)
				(name_row.get_child(1) as Label).add_theme_color_override("font_color", UiStyle.ACCENT.darkened(0.2))
				var price := UiStyle.label(UiStyle.won(d.base), 18, 800, UiStyle.ACCENT.darkened(0.2))
				price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rows.append([num, name_row, UiStyle.label("%s %s" % [r.symbol, r.name], 18, 800, UiStyle.ACCENT.darkened(0.2)), price])
				v.set_meta("highlight", num)
			else:
				rows.append(["%03d" % no, CardThumb.row(d.emoji, d.name, 30, 18), "%s %s" % [r.symbol, r.name], UiStyle.won(d.base)])
		holder.add_child(table(["번호", "카드", "희귀도", "S등급 시세"], rows, [3]))
	for s: Dictionary in GameData.sets:
		var b := Button.new()
		b.text = "%d탄 %s" % [s.id, s.name]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		UiStyle.toggle(b, 19)
		b.button_pressed = int(s.id) == set_id
		var sid := int(s.id)
		b.pressed.connect(func() -> void: show.call(sid, highlight_no if sid == set_id else 0))
		var icon := CardThumb.emoji_texture(s.symbol)
		if icon:
			b.icon = icon
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 24)
		tabs.add_child(b)
	show.call(set_id, highlight_no)
	return v


# ---- 감정 규칙서 ----

static func rules_book() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.add_child(_h("등급 판정"))
	var rows := []
	var order: Array = GameData.grade_order()
	for i in order.size():
		var g: String = order[i]
		rows.append(["%d개 이상" % i if i == order.size() - 1 else "%d개" % i, UiStyle.label(g, 20, 800), "%d%%" % int(GameData.grade_multiplier(g) * 100)])
	v.add_child(table(["결함 수", "등급", "시세 배율"], rows, [2]))
	v.add_child(_note("앞면과 뒷면 결함을 모두 합쳐 1개씩 셉니다.\n• 가장자리 하얀 까짐: 자국마다 1개, 모서리뿐 아니라 테두리 어디든\n• 스크래치: 특정 방향으로 깊게 기울여야 반짝임\n• 구김\n• 센터링 쏠림: 테두리 좌우 폭이 다름"))
	v.add_child(_h("정품 체크리스트"))
	var s1: Dictionary = GameData.get_set(1)
	var s2: Dictionary = GameData.get_set(2)
	var per := GameData.cards_per_set()
	v.add_child(_rich(("• 번호는 001~%03d, 뒤는 항상 [b]/%03d[/b]\n" +
		"• 희귀도 표시가 시세표와 같은지\n" +
		"• 세트 심볼: 1탄 %s, 2탄 %s\n" +
		"• 커먼(●)·언커먼(◆)은 홀로가 없음\n" +
		"• 이름은 고딕체로 인쇄됨\n" +
		"• UV를 비추면 뒷면에 [b]✓ 정품 인증[/b] 인장이 빛남") % [per, per, CardThumb.bb(s1.symbol, 24), CardThumb.bb(s2.symbol, 24)]))
	v.add_child(_h("가격 계산"))
	v.add_child(_note("판매 시세 = S등급 시세 × 등급 배율\n매입 권장가 = 판매 시세의 %d%%" % int(float(GameData.rules.pricing.buy_ratio) * 100)))
	return v


# ---- 진열대·재고 ----

## inv: Array[CardInstance]. on_change: 가격이나 진열이 바뀌면 호출 (다시 그리기는 호출한 쪽이 판단)
static func shelf(inv: Array, shelf_max: int, on_change: Callable) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	var on_shelf := inv.filter(func(c: CardInstance) -> bool: return c.shelf).size()
	v.add_child(UiStyle.label("진열대는 최대 %d칸이에요 (지금 %d칸). 진열된 카드만 손님이 사 가요. 가격은 시세표 기준으로 정하세요." % [shelf_max, on_shelf], 18, 500, UiStyle.INK_SOFT))
	if inv.is_empty():
		v.add_child(_note("재고가 없어요."))
		return v
	var rows := []
	for c: CardInstance in inv:
		var d := c.definition()
		var name_box := VBoxContainer.new()
		name_box.add_theme_constant_override("separation", 0)
		name_box.add_child(CardThumb.row(d.emoji, d.name, 40, 20, 800))
		name_box.add_child(UiStyle.label("%s · 판정 %s" % [c.shown_number(), c.tag if not c.tag.is_empty() else "-"], 15, 500, UiStyle.INK_SOFT))
		var price := LineEdit.new()
		price.text = str(c.price)
		price.custom_minimum_size.x = 170
		price.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var commit := func(_t := "") -> void:
			var nv := GameData.round_price(float(price.text.replace(",", "").to_int())) if price.text.to_int() > 0 else c.price
			c.price = nv
			price.text = str(nv)
			on_change.call()
		price.text_submitted.connect(commit)
		price.focus_exited.connect(commit)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.x = 130
		if c.shelf:
			b.text = "진열 중"
			UiStyle.good(b, 19)
		else:
			b.text = "진열하기"
			UiStyle.style_button(b, UiStyle.PAPER, UiStyle.INK, 19, 700)
			b.disabled = on_shelf >= shelf_max
		b.pressed.connect(func() -> void:
			c.shelf = not c.shelf
			on_change.call())
		rows.append([name_box, UiStyle.won(c.buy), price, b])
	var t := table(["카드", "", "판매 가격", "진열"], rows, [1])
	# 둘째 열 머리글: 매입가
	(t.get_child(1) as Label).text = "매입가"
	(t.get_child(1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(t)
	return v


# ---- 시작 ----

static func start(on_open: Callable) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	var intro := _rich("삼촌에게 물려받은 카드샵의 첫 영업일이에요. 손님이 가져온 카드를 직접 살펴보고, 등급을 판정하고, 흥정해서 사들이세요. 진열대의 카드는 다른 손님에게 팔 수 있어요.", 21)
	v.add_child(intro)
	v.add_child(_rich(
		"• [b]감정[/b]: 루페로 테두리의 하얀 까짐을, 카드를 기울여 스크래치를 찾고, 테두리 좌우 폭으로 센터링을 봐요. 뒤집어서 UV로 정품 인장도 확인해요.\n" +
		"• [b]시세[/b]: 책상의 시세표 책자에서 카드 번호를 찾고 등급 배율을 곱해요.\n" +
		"• [b]흥정[/b]: 너무 후려치면 평판이 깎이고, 손님이 화나면 떠나요.\n" +
		"• [b]마감[/b]: 18:00에 영업이 끝나고 정산 결과를 보여줘요.", 20))
	var b := Button.new()
	b.text = "가게 열기"
	b.focus_mode = Control.FOCUS_NONE
	UiStyle.primary(b, 28)
	UiStyle.key_badge(b, Shortcuts.badge("sc_confirm"))
	b.custom_minimum_size = Vector2(300, 74)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(on_open)
	v.add_child(b)
	return v


# ---- 정산 ----

## s: {served, bought, sold, net, rep_from, rep_to, cash_from, cash_to, inv_from, inv_to,
##     spent, rev, fake_bought, fake_spent, fake_left, fake_sold, caught, accuracy}
static func settle(s: Dictionary, on_again: Callable) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.add_child(UiStyle.label("오늘 손님 %d명 · 매입 %d건 · 판매 %d건" % [s.served, s.bought, s.sold], 20, 600, UiStyle.INK_SOFT))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	var net: int = s.net
	_tile(g, "총자산 변화 (현금 + 재고 시세)", ("+" if net >= 0 else "") + UiStyle.won(net), UiStyle.GOOD.darkened(0.1) if net >= 0 else UiStyle.BAD)
	_tile(g, "평판", "%d → %d" % [s.rep_from, s.rep_to])
	_tile(g, "현금", "%s → %s" % [UiStyle.won(s.cash_from), UiStyle.won(s.cash_to)])
	_tile(g, "재고 시세 가치", "%s → %s" % [UiStyle.won(s.inv_from), UiStyle.won(s.inv_to)])
	v.add_child(_h("오늘 밝혀진 것"))
	var fake_left: int = s.fake_left
	v.add_child(_rich(
		("• 매입 지출 %s, 판매 수입 %s\n" +
		"• 매입한 가품 [b]%d장[/b] (손실 %s)%s\n" +
		"• 들키지 않고 판 가품 %d장\n" +
		"• 적발한 가품 %d장\n" +
		"• 등급 판정 정확도: %s") % [UiStyle.won(s.spent), UiStyle.won(s.rev), s.fake_bought, UiStyle.won(s.fake_spent),
			(", 그중 %d장은 아직 재고에 있어요" % fake_left) if fake_left > 0 else "", s.fake_sold, s.caught, s.accuracy], 20))
	var grading: Array = s.get("grading", [])
	if not grading.is_empty():
		v.add_child(_h("등급 판정 비교"))
		var rows := []
		for row: Dictionary in grading:
			var ok: bool = row.tag == row.grade
			rows.append([CardThumb.row(row.emoji, "%s  %s" % [row.name, row.no], 28, 17), UiStyle.label(row.tag, 18, 800),
				UiStyle.label(row.grade, 18, 800), UiStyle.label("맞음" if ok else "틀림", 17, 700, UiStyle.GOOD.darkened(0.15) if ok else UiStyle.BAD)])
		v.add_child(table(["카드", "내 판정", "실제", ""], rows, [], 17, 0))
	var b := Button.new()
	b.text = "처음부터 다시"
	b.focus_mode = Control.FOCUS_NONE
	UiStyle.primary(b, 26)
	UiStyle.key_badge(b, Shortcuts.badge("sc_confirm"))
	b.custom_minimum_size = Vector2(300, 70)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(on_again)
	v.add_child(b)
	return v


static func _tile(parent: Control, k: String, value: String, col := UiStyle.INK) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiStyle.inset(UiStyle.CREAM_DARK, 16, 18))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	pc.add_child(v)
	v.add_child(UiStyle.label(k, 17, 600, UiStyle.INK_SOFT))
	v.add_child(UiStyle.label(value, 34, 800, col))
	parent.add_child(pc)


# ---- 단축키 도움말 ----

static func shortcuts() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.add_child(UiStyle.label("한/영 전환 상태와 상관없이 키 위치로 동작해요. 매입가 입력칸에 글자를 치는 동안에는 Enter·Esc·Tab만 동작해요.", 17, 500, UiStyle.INK_SOFT))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	for group in Shortcuts.GROUPS:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 6)
		box.add_child(_h(group))
		for row in Shortcuts.TABLE:
			if row[4] != group:
				continue
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var key := UiStyle.label(row[2], 16, 800, UiStyle.CREAM)
			var sb := StyleBoxFlat.new()
			sb.bg_color = UiStyle.INK
			sb.set_corner_radius_all(7)
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			sb.content_margin_bottom = 2
			key.add_theme_stylebox_override("normal", sb)
			key.custom_minimum_size.x = 64
			key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(key)
			var t := UiStyle.label(row[3], 17, 500)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(t)
			box.add_child(h)
		g.add_child(box)
	return v
