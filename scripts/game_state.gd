extends Node
## 게임 상태 autoload. 이름: GameState
## 지금 진행 중인 하루(Day)를 들고 매 프레임 시계를 돌린다. 화면은 Day의 시그널로 갱신한다.
## rng / factory 는 시뮬레이터 같은 개발 도구용 범용 난수다 (하루 진행은 Day가 자기 난수 줄기를 쓴다).
##
## 시드 지정 (디버그): 실행 인자에 `-- --seed=1234`
##   godot --path . -- --seed=1234

signal seed_changed(new_seed: int)
signal day_started(day: Day)

var rng := RandomNumberGenerator.new()
var factory: CardFactory
var seed_value: int = 0
var seed_from_args := false

var day: Day
## 시계 배속 (테스트·자동 플레이용). 1 = 실제 0.8초가 게임 1분
var time_scale := 1.0


func _ready() -> void:
	var s := _seed_from_args()
	seed_from_args = s >= 0
	if seed_from_args:
		set_seed(s)
	else:
		rng.randomize()
		set_seed(rng.randi())
	print("[GameState] 시드 %d  (재현: godot --path . -- --seed=%d)" % [seed_value, seed_value])


## 시드를 정하고 난수와 생성기를 처음 상태로 되돌린다.
func set_seed(s: int) -> void:
	seed_value = s
	rng.seed = s   # seed를 넣으면 state도 그 시드의 처음으로 돌아간다
	factory = CardFactory.new(rng)
	seed_changed.emit(s)


## 새 하루를 시작한다. 같은 판을 다시 할 때(처음부터 다시)는 인자로 시드를 줬으면 같은 시드,
## 아니면 새 시드를 쓴다.
func new_day(fresh_seed := false) -> Day:
	if fresh_seed and not seed_from_args:
		var r := RandomNumberGenerator.new()
		r.randomize()
		set_seed(r.randi())
		print("[GameState] 새 시드 %d" % seed_value)
	day = Day.new(seed_value)
	day_started.emit(day)
	return day


func _process(delta: float) -> void:
	if day:
		day.step(delta * time_scale)


func _seed_from_args() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			var v := arg.trim_prefix("--seed=")
			if v.is_valid_int():
				return int(v)
	return -1
