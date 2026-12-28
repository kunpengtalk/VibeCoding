#!/usr/bin/env bash
# 一次性把 Linear 项目 VibeSkill 全部未完成任务同步进本地 queue.json（每轮阶段 2 必跑）。
# 用法：bash automation/linear-autodev/scripts/sync-queue.sh
# 退出码：0 同步成功（包含 0 条待办的情况）；非 0 = Orca/Linear 不可用或解析失败。
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_DIR="${LINEAR_AUTODEV_HOME:-$HOME/.vibeskill-coding-autodev}"
if [ -f "$RUN_DIR/config.env" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$RUN_DIR/config.env"
  set +a
fi
RUN_DIR="${LINEAR_AUTODEV_HOME:-$RUN_DIR}"

LINEAR_WORKSPACE="${LINEAR_WORKSPACE:-jwangkun}"
LINEAR_TEAM="${LINEAR_TEAM:-JWA}"
LINEAR_PROJECT="${LINEAR_PROJECT:-VibeSkill}"
QUEUE_FILE="${LINEAR_QUEUE_FILE:-$RUN_DIR/queue.json}"

ORCA_BIN="${ORCA_BIN:-$(command -v orca 2>/dev/null || true)}"
if [ -z "$ORCA_BIN" ] && [ -x "/Applications/Orca.app/Contents/Resources/bin/orca" ]; then
  ORCA_BIN="/Applications/Orca.app/Contents/Resources/bin/orca"
fi
if [ -z "$ORCA_BIN" ]; then
  echo "[sync-queue] 未找到 orca CLI" >&2
  exit 1
fi

OUT="$("$ORCA_BIN" linear list --team "$LINEAR_TEAM" --filter open --limit 200 --json 2>/dev/null)" || {
  echo "[sync-queue] orca linear list 调用失败（检查 Orca 是否已连接 Linear）" >&2
  exit 1
}

printf '%s' "$OUT" | python3 "$SCRIPT_DIR/sync_queue.py" \
  --project "$LINEAR_PROJECT" \
  --team "$LINEAR_TEAM" \
  --workspace "$LINEAR_WORKSPACE" \
  --queue "$QUEUE_FILE"
