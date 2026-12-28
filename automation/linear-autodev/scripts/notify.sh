#!/usr/bin/env bash
# 可选聚合云推（Juhe）消息推送脚本。
# 凭据从环境变量或 ~/.vibeskill-coding-autodev/config.env 读取；未配置时只记录日志、返回 0，不阻塞主流程。
# 用法: notify.sh "<标题(≤20字符)>" "<内容(≤4000字符)>" [doc_type=txt|html|json|markdown]
set -uo pipefail

TITLE="${1:?标题必填}"
CONTENT="${2:?内容必填}"
DOC_TYPE="${3:-markdown}"

RUN_DIR="${LINEAR_AUTODEV_HOME:-$HOME/.vibeskill-coding-autodev}"
if [ -f "$RUN_DIR/config.env" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$RUN_DIR/config.env"
  set +a
fi
mkdir -p "$RUN_DIR/logs" 2>/dev/null || true
LOG="$RUN_DIR/logs/notify.log"

if [ "${#TITLE}" -gt 20 ]; then TITLE="${TITLE:0:19}"; fi

if [ -z "${JUHE_SERVICE_ID:-}" ] || [ -z "${JUHE_PUSH_TOKEN:-}" ]; then
  echo "[$(date '+%F %T')] notify skipped (JUHE_SERVICE_ID/JUHE_PUSH_TOKEN not set): $TITLE" >>"$LOG"
  exit 0
fi

RESP=$(curl -sS --max-time 30 -X POST "https://tui.juhe.cn/api/plus/pushApi" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "token=${JUHE_PUSH_TOKEN}" \
  --data-urlencode "service_id=${JUHE_SERVICE_ID}" \
  --data-urlencode "title=${TITLE}" \
  --data-urlencode "content=${CONTENT}" \
  --data-urlencode "doc_type=${DOC_TYPE}" 2>&1)
RC=$?
echo "[$(date '+%F %T')] $TITLE -> rc=$RC resp=${RESP:0:300}" >>"$LOG"
if [ "$RC" -ne 0 ]; then
  exit 1
fi
[[ "$RESP" == *'"code":200'* ]] && exit 0
exit 1
