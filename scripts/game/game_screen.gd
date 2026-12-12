extends Control
## 게임 화면. 배치는 요청서대로: 위 손님(계산대), 아래 책상, 오른쪽 흥정 패널, 맨 위 HUD.
## 상태와 규칙은 GameState.day(Day)가 갖고, 이 화면은 Day의 시그널로 갱신하고 버튼을 Day의 행동으로 넘긴다.
##   godot --path . res://scenes/game.tscn
## 자동 플레이 스크린샷 (확인용): ... -- --shots=/절대/경로/폴더 [--seed=N]

const PANEL_W := 560.0
const COUNTER_H := 430.0

var hud: Hud
var counter: CounterView
var desk: DeskView
var panel: NegotiationPanel
var pop_layer: Control
var book_pop: Popover
var rules_pop: Popover
var modal: Modal
var day: Day

var _shelf_open := false
## 지금 떠 있는 모달 종류: start, shelf, settle, help ("" = 없음). Enter가 무엇을 누를지 정한다.
var _modal_kind := ""


func _ready() -> void:
	Shortcuts.install()
	theme = UiStyle.make_theme()
	_build()
	_connect_controls()
	GameState.day_started.connect(_bind)

	var shots := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	GameState.new_day()
	if not shots.is_empty():
		_shots.call_deferred(shots)


func _exit_tree() -> void:
	GameState.day = null
	GameState.time_scale = 1.0


# =====================================================================
# 화면 구성
# =====================================================================

func _build() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	hud = Hud.new()
	root.add_child(hud)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	body.add_child(left)
	counter = CounterView.new()
	counter.custom_minimum_size.y = COUNTER_H
	left.add_child(counter)
	desk = DeskView.new()
	desk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(desk)
	panel = NegotiationPanel.new()
	panel.custom_minimum_size.x = PANEL_W
	body.add_child(panel)

	pop_layer = Control.new()
	pop_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pop_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pop_layer)
	book_pop = Popover.new("시세표 책자", UiStyle.BOOK_BLUE, Vector2(720, 800))
	book_pop.visible = false
	pop_layer.add_child(book_pop)
	book_pop.set_body(Sheets.price_book(1))
	rules_pop = Popover.new("감정 규칙서", UiStyle.BOOK_PURPLE, Vector2(640, 760))
	rules_pop.visible = false
	pop_layer.add_child(rules_pop)
	rules_pop.set_body(Sheets.rules_book())

	modal = Modal.new()
	add_child(modal)
	modal.closed.connect(func() -> void:
		_shelf_open = false
		_modal_kind = "")


func _connect_controls() -> void:
	hud.book_pressed.connect(toggle_book)
	hud.rules_pressed.connect(toggle_rules)
	desk.book_pressed.connect(toggle_book)
	desk.rules_pressed.connect(toggle_rules)
	hud.shelf_pressed.connect(open_shelf)
	hud.start_pressed.connect(func() -> void: day.start_business())
	panel.grade_selected.connect(func(g: String) -> void: day.select_grade(g))
	panel.offer_made.connect(func(p: int) -> void: day.offer(p))
	panel.fake_called.connect(func() -> void: day.call_fake())
	panel.rejected.connect(func() -> void: day.reject())
	panel.sell_accepted.connect(func() -> void: day.sell_accept())
	panel.sell_held.connect(func() -> void: day.sell_hold())
	panel.sell_refused.connect(func() -> void: day.sell_refuse())


# =====================================================================
# Day -> 화면
# =====================================================================

func _bind(d: Day) -> void:
	day = d
	d.changed.connect(_on_changed)
	d.phase_changed.connect(_on_phase)
	d.customer_arrived.connect(_on_arrived)
	d.customer_updated.connect(_on_updated)
	d.customer_ending.connect(_on_ending)
	d.customer_left.connect(_on_left)
	d.logged.connect(func(e: Dictionary) -> void: desk.add_log(e.time, e.text, e.kind))
	d.settled.connect(_on_settled)
	book_pop.close()
	rules_pop.close()
	desk.clear_log()
	_on_changed()
	_on_phase(d.phase)


func _on_changed() -> void:
	hud.set_clock(day.minute)
	hud.set_cash(day.cash)
	hud.set_rep(day.rep)
	hud.set_shelf_count(day.shelf_cards().size(), int(GameData.rules.day.shelf_max))


func _on_phase(p: String) -> void:
	hud.set_start_visible(p == "prep")
	match p:
		"start":
			counter.clear_customer()
			desk.show_card(null)
			counter.set_empty_text("가게 문이 닫혀 있어요")
			panel.show_idle("prep")
			_open_modal("start", "카드샵 첫날", Sheets.start(func() -> void: day.open_shop()), false, 1000)
		"prep":
			modal.close()
			counter.set_empty_text("진열대 가격을 확인하고 영업을 시작하세요")
			panel.show_idle("prep")
			open_shelf()
		"open":
			modal.close()
			counter.set_empty_text("다음 손님을 기다리는 중…")
			panel.show_idle("open")
		"closed":
			counter.set_empty_text("영업 종료")
			panel.show_idle("closed")


func _on_arrived(c: Dictionary) -> void:
	counter.show_customer(int(c.face), c.mood, c.line, int(c.pat), int(c.max))
	desk.show_card(c.card)
	if c.kind == "seller":
		panel.show_buy(int(c.ask), day.cash)
	elif c.state == "active":
		var card: CardInstance = c.card
		panel.show_sell(card, card.price, int(c.offer))


func _on_updated(c: Dictionary) -> void:
	counter.set_mood(c.mood)
	counter.set_line(c.line)
	counter.set_patience(int(c.pat), int(c.max))
	panel.show_buy(int(c.ask), day.cash, day.tag, int(c.ask))


func _on_ending(c: Dictionary) -> void:
	counter.set_mood(c.mood)
	counter.set_line(c.line)
	counter.set_patience(0, 0)
	panel.show_result("매입 종료" if c.kind == "seller" else "판매 종료", c.result)


func _on_left(_c: Dictionary) -> void:
	counter.leave()
	desk.show_card(null)
	panel.show_idle(day.phase)
	if _shelf_open:
		open_shelf()   # 팔린 카드가 빠지도록 다시 그림


func _on_settled(s: Dictionary) -> void:
	book_pop.close()
	rules_pop.close()
	_open_modal("settle", "영업 정산", Sheets.settle(s, func() -> void:
		modal.close()
		GameState.new_day(true)), false, 1000)


# =====================================================================
# 창
# =====================================================================

func _open_modal(kind: String, title: String, content: Control, closable: bool, width: float) -> void:
	modal.open(title, content, closable, width)
	_modal_kind = kind


## 시세표: 책상에 카드가 있으면 그 카드에 찍힌 세트·번호로 바로 이동해 그 줄을 강조한다
func toggle_book() -> void:
	if book_pop.visible:
		book_pop.close()
		return
	var set_id := 1
	var printed := 0
	if day and not day.cust.is_empty():
		var c: CardInstance = day.cust.card
		set_id = c.set_id
		printed = c.shown_number().substr(0, 3).to_int()   # 찍힌 번호 그대로 (가품 번호면 표에 없음)
	var content := Sheets.price_book(set_id, printed)
	book_pop.set_body(content)
	book_pop.open_at(Vector2(40, 110))
	var row: Control = content.get_meta("highlight", null)
	if row:
		book_pop.scroll_to(row)


func toggle_rules() -> void:
	if rules_pop.visible:
		rules_pop.close()
	else:
		rules_pop.open_at(Vector2(800, 140))


func open_shelf() -> void:
	if day == null or day.phase == "start" or (modal.visible and not _shelf_open):
		return
	var content := Sheets.shelf(day.inv, int(GameData.rules.day.shelf_max), func() -> void:
		day.changed.emit()
		open_shelf.call_deferred())
	_open_modal("shelf", "진열대·재고", content, true, 1100)
	_shelf_open = true


# =====================================================================
# 단축키 (동작 목록과 키는 Shortcuts)
# =====================================================================

func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


## 누르고 있는 동안 동작하는 것(Space 루페, 방향키 기울이기)은 매 프레임 키 상태로 맞춘다 (뗀 신호를 놓쳐도 안 멈춤)
func _process(_delta: float) -> void:
	var ok := desk.has_card() and not modal.visible and not _typing()
	var cv := desk.card_view
	cv.loupe_hold = ok and Input.is_action_pressed("sc_loupe_hold")
	if ok:
		cv.key_tilt = Vector2(Input.get_axis("sc_tilt_left", "sc_tilt_right"), Input.get_axis("sc_tilt_up", "sc_tilt_down"))
	else:
		cv.key_tilt = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var action := ""
	for row in Shortcuts.TABLE:
		if event.is_action_pressed(row[0]):
			action = row[0]
			break
	if action.is_empty():
		return
	if _handle_shortcut(action):
		get_viewport().set_input_as_handled()


## 단축키 하나를 처리한다. 처리했으면 true (테스트에서도 직접 부른다)
func _handle_shortcut(action: String) -> bool:
	if _typing():
		# 입력칸에서는 글자를 그대로 친다. Esc만 입력칸에서 빠져나오게 (Enter·Tab은 입력칸이 처리)
		if action == "sc_close":
			get_viewport().gui_release_focus()
			return true
		return false
	if modal.visible:
		return _modal_shortcut(action)
	match action:
		"sc_close":
			return _close_top()
		"sc_book":
			toggle_book()
		"sc_rules":
			toggle_rules()
		"sc_shelf":
			open_shelf()
		"sc_help":
			_open_modal("help", "단축키", Sheets.shortcuts(), true, 1100)
		"sc_confirm":
			if day.phase == "prep":
				day.start_business()
			else:
				return panel.trigger(action)
		"sc_loupe", "sc_uv", "sc_flip", "sc_front":
			return desk.trigger(action)
		"sc_loupe_hold", "sc_tilt_up", "sc_tilt_down", "sc_tilt_left", "sc_tilt_right":
			return desk.has_card()   # _process에서 처리. Space가 다른 곳에 새지 않게 먹기만 한다
		_:
			return panel.trigger(action)
	return true


func _modal_shortcut(action: String) -> bool:
	match action:
		"sc_close":
			# Modal도 ui_cancel로 닫지만, 그건 글자 키코드 기준이다. 물리 키 Esc로도 확실히 닫히게.
			if modal.closable:
				modal.close()
				return true
		"sc_confirm":
			match _modal_kind:
				"start":
					day.open_shop()
				"shelf":
					if day.phase == "prep":
						day.start_business()
					else:
						modal.close()
				"settle":
					modal.close()
					GameState.new_day(true)
				_:
					modal.close()
			return true
		"sc_shelf":
			if _modal_kind == "shelf":
				modal.close()
				return true
		"sc_help":
			if _modal_kind == "help":
				modal.close()
				return true
	return false


## Esc 순서: (모달은 Modal이 먼저 닫음) -> 맨 앞 팝오버 -> 고정 루페
func _close_top() -> bool:
	for i in range(pop_layer.get_child_count() - 1, -1, -1):
		var c := pop_layer.get_child(i)
		if c is Popover and c.visible:
			c.close()
			return true
	return desk.close_loupe()


# =====================================================================
# 자동 플레이 스크린샷
# =====================================================================

var _snaps := {}


func _snap(dir: String, name: String) -> void:
	var ts := GameState.time_scale
	GameState.time_scale = 0.0
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("[shot] %s  %s %s 현금 %s 평판 %d" % [name, day.phase, UiStyle.hhmm(day.minute), UiStyle.won(day.cash), day.rep])
	_snaps[name] = true
	GameState.time_scale = ts


func _active(kind: String) -> bool:
	return not day.cust.is_empty() and day.cust.kind == kind and day.cust.state == "active"


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _snap(dir, "1_start")
	day.open_shop()
	await _snap(dir, "2_prep")
	day.start_business()
	GameState.time_scale = 16.0
	var guard := 0
	while day.summary.is_empty() and guard < 60000:
		guard += 1
		await get_tree().process_frame
		if guard % 300 == 0:
			print("  [진행] %s %s 손님=%s fps=%d" % [day.phase, UiStyle.hhmm(day.minute), "-" if day.cust.is_empty() else "%s/%s" % [day.cust.kind, day.cust.state], Engine.get_frames_per_second()])
		if _active("seller"):
			var card: CardInstance = day.cust.card
			if not _snaps.has("3_seller") and not card.fake:
				await _snap(dir, "3_seller")
				day.select_grade(card.grade)
				panel.show_buy(int(day.cust.ask), day.cash, card.grade, GameData.round_price(day.cust.ask * 0.3))
				if day.offer(GameData.round_price(day.cust.ask * 0.3)) == "counter":
					await _snap(dir, "4_counter")
				if _active("seller"):
					day.offer(int(day.cust.ask))
				await _snap(dir, "5_result")
			elif card.fake:
				day.call_fake()
			else:
				day.select_grade(card.grade)
				if day.offer(int(day.cust.ask)) == "invalid":
					day.reject()
				# 산 카드는 진열해서 구매 손님이 오게 한다
				for c in day.inv:
					if not c.shelf:
						day.set_shelf(c, true)
		elif _active("buyer"):
			if not _snaps.has("6_buyer"):
				await _snap(dir, "6_buyer")
				toggle_book()
				toggle_rules()
				await _snap(dir, "7_popovers")
				toggle_book()
				toggle_rules()
			if guard % 2 == 0:
				day.sell_hold()
			else:
				day.sell_accept()
	await _snap(dir, "8_settle")
	modal.close()
	GameState.new_day(true)
	await _snap(dir, "9_restart")
	print("  다시 시작: phase=%s 현금=%d 평판=%d 재고=%d 기록=%d" % [day.phase, day.cash, day.rep, day.inv.size(), day.logs.size()])
	print("  log 마지막 5줄:")
	for e in day.logs.slice(-5):
		print("   ", e.time, " ", e.text)
	get_tree().quit()
