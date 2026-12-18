#!/usr/bin/env bash
# 冒烟专用入口（QA-1401）：外部 user 目录 + 游戏内 QA 根双重隔离。
# 用法：scripts/qa/run-smoke.sh [1280x720|1920x1080|2560x1440]
set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="${PROJECT_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
SIZE="${1:-${SMOKE_SIZE:-1280x720}}"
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
"$BIN" --path "$PROJECT_DIR" -- --smoke 2>&1 | tee "$ROOT/logs/stdout-smoke-$TIER.log"
exit "${PIPESTATUS[0]}"
