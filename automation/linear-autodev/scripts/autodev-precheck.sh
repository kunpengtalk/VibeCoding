#!/usr/bin/env bash
# Orca automation 预检：项目 VibeSkill 是否还有 open 的 Linear issue。
# 退出码 0 = 有待办，继续运行自动化；非 0 = 跳过本轮（不唤醒 Agent）。
#
# 运行目录：~/.vibeskill-coding-autodev（独立于旧仓库的 ~/.vibeskill-autodev）
set -uo pipefail

RUN_DIR="${LINEAR_AUTODEV_HOME:-$HOME/.vibeskill-coding-autodev}"
if [ -f "$RUN_DIR/config.env" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$RUN_DIR/config.env"
  set +a
fi
LINEAR_TEAM="${LINEAR_TEAM:-JWA}"
LINEAR_PROJECT="${LINEAR_PROJECT:-VibeSkill}"

ORCA_BIN="${ORCA_BIN:-$(command -v orca 2>/dev/null || true)}"
if [ -z "$ORCA_BIN" ] && [ -x "/Applications/Orca.app/Contents/Resources/bin/orca" ]; then
  ORCA_BIN="/Applications/Orca.app/Contents/Resources/bin/orca"
fi
[ -n "$ORCA_BIN" ] || exit 1

OUT=$("$ORCA_BIN" linear list --team "$LINEAR_TEAM" --filter open --limit 200 --json 2>/dev/null) || exit 1
printf '%s' "$OUT" | python3 -c '
import json, sys
project = sys.argv[1]
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(1)
if not data.get("ok"):
    sys.exit(1)
issues = (data.get("result") or {}).get("issues") or []
for item in issues:
    proj = (item.get("project") or {}).get("name")
    state = item.get("state") or {}
    # 只要项目内还有未关闭条目（含 In Review，便于下一轮检查人工回复）就唤醒
    if proj == project and state.get("type") not in ("completed", "canceled", "duplicate"):
        sys.exit(0)
sys.exit(1)
' "$LINEAR_PROJECT"
