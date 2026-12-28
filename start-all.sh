#!/usr/bin/env bash
#
# VibeSkill 全栈一键启动脚本（中间件 + 后端 + 前端）
# --------------------------------------------------------------
# 启动内容：
#   中间件      PostgreSQL(5433) + Redis(6379) + MinIO(9000)   [Docker]
#   后端        VibeAdmin :8080  /  VibeSkill :8081
#   前端        VibeAdmin :5173  /  VibeSkill :5175
#
# 用法：
#   cd /Users/jwangkun/Coding/VibeSkill
#   ./start-all.sh
# --------------------------------------------------------------

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$SCRIPT_DIR"

for d in /Applications/ServBay/package/node/*/bin; do
  [ -d "$d" ] && export PATH="$d:$PATH"
done
export PATH="/Applications/ServBay/bin:/opt/miniconda3/bin:/usr/local/bin:/opt/homebrew/bin:$PATH"

LOG_DIR="/tmp/vibe-logs"
mkdir -p "$LOG_DIR"

C_GREEN=$'\033[0;32m'; C_RED=$'\033[0;31m'; C_RST=$'\033[0m'

port_up() { lsof -nP -iTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1; }

wait_for() {
  local port="$1" name="$2" i
  for i in $(seq 1 60); do
    if port_up "$port"; then echo "  ${C_GREEN}✅ $name 已就绪 (:$port)${C_RST}"; return 0; fi
    sleep 1
  done
  echo "  ${C_RED}⚠️  $name 60s 内未就绪 (:$port)，日志：$LOG_DIR${C_RST}"
  return 1
}

ensure_service() {
  local port="$1" name="$2" logfile="$3" cmd="$4"
  if port_up "$port"; then echo "• $name 已在运行 (:$port)，跳过"; return 0; fi
  echo "• 启动 $name ..."
  nohup bash -c "$cmd" > "$logfile" 2>&1 &
  disown 2>/dev/null || true
}

pick_python() {
  for cand in "$ROOT/VibeSkill/vibe-base/.venv/bin/python" python3; do
    if [ -x "$cand" ] || command -v "$cand" >/dev/null 2>&1; then
      if "$cand" -c "import uvicorn" >/dev/null 2>&1; then echo "$cand"; return 0; fi
    fi
  done
  echo "python3"
}

echo
echo "========== [1/4] 中间件 (PostgreSQL + Redis + MinIO) =========="
ensure_service 5433 "PostgreSQL" "$LOG_DIR/postgres.log" \
  "docker start vibe-postgres >/dev/null 2>&1 || docker compose -f '$ROOT/docker-compose.middleware.yml' up -d postgres"
ensure_service 6379 "Redis" "$LOG_DIR/redis.log" \
  "docker start vibe-admin-redis-1 >/dev/null 2>&1 || docker start vibe-redis >/dev/null 2>&1 || docker compose -f '$ROOT/docker-compose.middleware.yml' up -d redis"
ensure_service 9000 "MinIO" "$LOG_DIR/minio.log" \
  "docker start vibe-minio >/dev/null 2>&1 || docker compose -f '$ROOT/docker-compose.middleware.yml' up -d minio minio-init"

echo
echo "========== [2/4] 后端 API =========="
ADMIN_PY="$(pick_python)"
ensure_service 8080 "VibeAdmin 后端" "$LOG_DIR/vibe-admin-be.log" \
  "cd '$ROOT/VibeAdmin/vibe-admin' && '$ADMIN_PY' -m uvicorn app.main:app --host 127.0.0.1 --port 8080"
ensure_service 8081 "VibeSkill 后端" "$LOG_DIR/vibe-skill-be.log" \
  "cd '$ROOT/VibeSkill/vibe-base' && '$ADMIN_PY' -m uvicorn main:app --host 0.0.0.0 --port 8081"

echo
echo "========== [3/4] 前端 =========="
ensure_service 5173 "VibeAdmin 前端" "$LOG_DIR/vibe-admin-fe.log" \
  "cd '$ROOT/VibeAdmin/vibe-admin-web' && pnpm dev"
ensure_service 5175 "VibeSkill 前端" "$LOG_DIR/vibe-skill-fe.log" \
  "cd '$ROOT/VibeSkill/vibe-base-web' && npm run dev"

echo
echo "========== [4/4] 等待服务就绪 =========="
wait_for 5433 "PostgreSQL"; wait_for 6379 "Redis"; wait_for 9000 "MinIO"
wait_for 8080 "VibeAdmin 后端"; wait_for 8081 "VibeSkill 后端"
wait_for 5173 "VibeAdmin 前端"; wait_for 5175 "VibeSkill 前端"

echo
echo "============================================================"
echo "  VibeSkill 全栈服务访问地址"
echo "============================================================"
printf "%-22s %-8s %s\n" "VibeAdmin 前端" "5173" "http://localhost:5173/"
printf "%-22s %-8s %s\n" "VibeSkill 前端" "5175" "http://localhost:5175/"
printf "%-22s %-8s %s\n" "VibeAdmin 后端" "8080" "http://localhost:8080/   (API 文档: /docs)"
printf "%-22s %-8s %s\n" "VibeSkill 后端" "8081" "http://localhost:8081/   (API 文档: /docs)"
printf "%-22s %-8s %s\n" "PostgreSQL" "5433" "localhost:5433   库=vibe 用户=vibe"
printf "%-22s %-8s %s\n" "Redis" "6379" "localhost:6379"
printf "%-22s %-8s %s\n" "MinIO" "9000" "http://localhost:9000   控制台: http://localhost:9001"
echo "============================================================"
