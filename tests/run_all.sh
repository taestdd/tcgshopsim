#!/bin/bash
# 모든 자동 확인을 순서대로 돌린다. 하나라도 실패하면 종료 코드 1.
#   bash tests/run_all.sh            (화면 검사 창이 잠깐 뜸)
#   bash tests/run_all.sh --headless (창 없이 되는 것만)
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
fail=0

run() {  # 이름, 명령...
  local name=$1; shift
  local out
  out=$("$@" 2>&1)
  local code=$?
  local summary
  summary=$(echo "$out" | grep -E "확인, 실패" | tail -1)
  if [ $code -eq 0 ]; then echo "통과  $name  $summary"; else echo "실패  $name  $summary"; echo "$out" | grep -E "실패|ERROR" | head -20; fail=1; fi
}

"$GODOT" --headless --path . --import >/dev/null 2>&1
run "에디터에서 열기" bash -c "out=\$($GODOT --headless --editor --path . --quit-after 200 2>&1); echo \"\$out\" | grep -qiE 'SCRIPT ERROR|Parse Error' && { echo \"\$out\"; exit 1; } || exit 0"
run "데이터·카드 생성기" "$GODOT" --headless --path . res://tests/test_card_factory.tscn
run "하루 진행·흥정 규칙" "$GODOT" --headless --path . res://tests/test_day.tscn
if [ "$1" != "--headless" ]; then
  run "화면·조작 (창)" "$GODOT" --path . --resolution 1600x900 res://tests/test_visual.tscn
  run "단축키 (창)" "$GODOT" --path . --resolution 1600x900 res://tests/test_shortcuts.tscn
fi
exit $fail
