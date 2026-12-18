#!/usr/bin/env bash
# QA 输入专用入口（QA-1401）：每次独立 run_id 与 run-N.log，不触碰用户存档。
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${PROJECT_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
SIZE="${QA_SIZE:-1920x1080}"
STAMP="$(date +%Y%m%d-%H%M%S)"
ROOT="${BLACKTIDE_QA_ROOT:-$PROJECT_DIR/qa_runs/${STAMP}-$$}"
case "$SIZE" in
	1280x720) TIER=720p ;;
	1920x1080) TIER=1080p ;;
	2560x1440) TIER=1440p ;;
	*) TIER="${SIZE//x/_}" ;;
esac
export BLACKTIDE_QA_ROOT="$ROOT"
export BLACKTIDE_RUN_ID="$(basename "$ROOT")"
export SMOKE_SIZE="$SIZE"
export XDG_DATA_HOME="${XDG_DATA_HOME_QA:-$ROOT/xdg}"
mkdir -p "$ROOT/logs" "$XDG_DATA_HOME"
BIN="${GODOT_BIN:-godot}"
echo "[QA-WRAPPER] root=$ROOT size=$SIZE xdg=$XDG_DATA_HOME"
"$BIN" --path "$PROJECT_DIR" -- --qa-input 2>&1 | tee "$ROOT/logs/stdout-qa-input-$TIER.log"
exit "${PIPESTATUS[0]}"
