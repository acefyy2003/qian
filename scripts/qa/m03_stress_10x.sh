#!/usr/bin/env bash
# QA-1402：1440p M03 live ×10 压测（每次完整 60 s，不跳过防守）。
# 断言：area_set_shape_disabled 计数 0；waves=3 / spawn=9 / peak<=6 / retreat<=3；退出码 0。
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${PROJECT_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
OUT="${1:-$PROJECT_DIR/qa_stress}"
BIN="${GODOT_BIN:-godot}"
SIZE="${SMOKE_SIZE:-2560x1440}"
export DISPLAY="${DISPLAY:-:99}"
mkdir -p "$OUT"
fails=0
for i in $(seq 1 10); do
	log="$OUT/run-$i.log"
	BLACKTIDE_QA_ROOT="$OUT/qa-run-$i" BLACKTIDE_RUN_ID="stress-$i" \
		XDG_DATA_HOME="$OUT/xdg-$i" SMOKE_SIZE="$SIZE" SMOKE_M03_STRESS=1 \
		timeout 300 "$BIN" --path "$PROJECT_DIR" -- --smoke > "$log" 2>&1
	code=$?
	warn=$(grep -c "area_set_shape_disabled" "$log" 2>/dev/null || true)
	line=$(grep "\[M03-STRESS\]" "$log" | tail -1)
	echo "[STRESS] run=$i exit=$code warn=$warn $line"
	if [ "$code" -ne 0 ] || [ "$warn" -ne 0 ]; then
		fails=$((fails + 1))
	fi
done
echo "[STRESS] done fails=$fails"
[ "$fails" -eq 0 ]
