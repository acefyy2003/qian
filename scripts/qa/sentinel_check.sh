#!/usr/bin/env bash
# QA-1401 哨兵验收：真实用户目录预置 save_0..3 / .bak / settings / sentinel，
# 依次跑 --smoke ×2、--qa-input ×2、kill -9 ×1、正常启动 ×1，比对 SHA256/size/mtime。
# 用法：scripts/qa/sentinel_check.sh [证据目录]
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${PROJECT_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
DIR="${BLACKTIDE_USER_DIR:-$HOME/.local/share/godot/app_userdata/黑潮市：霓虹罪行}"
EVID="${1:-$PROJECT_DIR/qa_sentinel}"
BIN="${GODOT_BIN:-godot}"
export DISPLAY="${DISPLAY:-:99}"
mkdir -p "$DIR" "$EVID"

python3 - "$DIR" <<'PY'
import json, os, sys
d = sys.argv[1]
def payload(money, marker):
    return {"money": money, "health": 100.0, "armor": 0.0, "wanted": 0,
            "time_of_day": 19.5, "weather": "clear", "player_pos": [1968, 5344],
            "safehouse": "poi.safehouse_start", "current_weapon": "pistol",
            "weapons": {"fist": {"owned": True, "mag": 0, "reserve": 0},
                        "pistol": {"owned": True, "mag": 12, "reserve": 60}},
            "mission_state": {"main_index": 0, "completed": [], "active": "", "step": 0,
                              "progress": {}, "failed": [], "cooldowns": {},
                              "auto_started": False, "tutorial_seen": {}, "checkpoint": {}},
            "stats": {"marker": marker}, "playtime": 0.0,
            "vehicle": {"active": False}, "checkpoint": {}}
def wrapper(slot, money, marker):
    p = payload(money, marker)
    return {"save_version": 2,
            "meta": {"slot": slot, "kind": "manual", "created_at": "2026-12-01T10:00:00",
                     "updated_at": "2026-12-01T10:00:00", "playtime_seconds": 0,
                     "game_version": "0.1.4", "summary": {"money": money}},
            "payload": p}
for slot in range(4):
    with open(os.path.join(d, f"save_{slot}.json"), "w", encoding="utf-8") as f:
        json.dump(wrapper(slot, 900 + slot * 111, f"sentinel-{slot}"), f, ensure_ascii=False, indent=1)
with open(os.path.join(d, "save_2.json.bak"), "w", encoding="utf-8") as f:
    json.dump(wrapper(2, 1234, "sentinel-bak"), f, ensure_ascii=False, indent=1)
with open(os.path.join(d, "settings.json"), "w", encoding="utf-8") as f:
    json.dump({"language": "zh", "master_volume": 0.42, "music_volume": 0.42,
               "sfx_volume": 0.42, "fullscreen": False, "screen_shake": True,
               "show_fps": False, "minimap": True, "blood": True}, f, ensure_ascii=False, indent=1)
with open(os.path.join(d, "sentinel.txt"), "w", encoding="utf-8") as f:
    f.write("blacktide-qA-sentinel-7f3c9d\n")
print("sentinels written to", d)
PY

manifest() {
	(cd "$DIR" && for f in save_0.json save_1.json save_2.json save_3.json save_2.json.bak settings.json sentinel.txt; do
		if [ -f "$f" ]; then
			printf '%s size=%s mtime=%s sha256=%s\n' "$f" "$(stat -c %s "$f")" "$(stat -c %y "$f")" "$(sha256sum "$f" | cut -d' ' -f1)"
		else
			printf '%s MISSING\n' "$f"
		fi
	done)
}

manifest > "$EVID/sentinel_before.txt"
echo "[SENTINEL] baseline -> $EVID/sentinel_before.txt"

run_case() {
	echo "[SENTINEL] run: $*"
	"$@" >/dev/null 2>&1
	echo "[SENTINEL] exit=$?"
}

run_case env GODOT_BIN="$BIN" SMOKE_SIZE=1280x720 "$SCRIPT_DIR/run-smoke.sh" 1280x720
run_case env GODOT_BIN="$BIN" SMOKE_SIZE=1280x720 "$SCRIPT_DIR/run-smoke.sh" 1280x720
run_case env GODOT_BIN="$BIN" QA_SIZE=1280x720 "$SCRIPT_DIR/run-qa-input.sh"
run_case env GODOT_BIN="$BIN" QA_SIZE=1280x720 "$SCRIPT_DIR/run-qa-input.sh"

# kill -9：直接跑（不套外部 XDG 根），证明游戏内 QA 根隔离；崩溃后哨兵不变。
echo "[SENTINEL] run: kill -9 during --smoke (direct user dir)"
"$BIN" --path "$PROJECT_DIR" -- --smoke > "$EVID/kill9.log" 2>&1 &
KPID=$!
for i in $(seq 1 25); do
	sleep 0.4
	if find "$DIR/qa_runs" -name 'qa_save_*.json' -print -quit 2>/dev/null | grep -q .; then
		break
	fi
done
kill -9 "$KPID" 2>/dev/null
wait "$KPID" 2>/dev/null
echo "[SENTINEL] killed pid=$KPID"

# 正常启动（不进世界、不写档）
"$BIN" --path "$PROJECT_DIR" --quit-after 180 > "$EVID/normal-start.log" 2>&1
echo "[SENTINEL] normal start exit=$?"

manifest > "$EVID/sentinel_after.txt"
if diff -u "$EVID/sentinel_before.txt" "$EVID/sentinel_after.txt" > "$EVID/sentinel_diff.txt"; then
	echo "[SENTINEL] PASS: user saves/settings/sentinel unchanged"
	exit 0
else
	echo "[SENTINEL] FAIL: user dir changed, see $EVID/sentinel_diff.txt"
	exit 1
fi
