#!/usr/bin/env bash
#
# VibeSkill monorepo 统一验证脚本（仓库级独立脚本，不依赖 automation/）。
#
# 默认离线模式（等同 --offline）：
#   1. vibe_common 一致性检查（bash scripts/check_vibe_common_sync.sh）
#   2. VibeSkill 后端离线单测：tests/test_user_info_safe.py、tests/test_llm_provider.py、
#      tests/test_market_data_providers.py
#   3. VibeAdmin 后端离线单测：tests/test_llm_providers.py、tests/test_marketplace_admin.py、
#      tests/test_beta_invite_admin.py、tests/test_admin_captcha.py、tests/test_admin_2fa.py
#   4. VibeSkill 前端：i18n 键一致性检查（npm run check:i18n）+ 单元测试（npm run test:unit）+ npm run type-check + npm run build:prod
#   5. VibeAdmin 前端：pnpm test:marketplace + pnpm test:beta + pnpm test:auth + pnpm test:2fa + pnpm build（无 pnpm 时 corepack pnpm）
#
# 可选：
#   --with-services   额外检查 docker、用 docker compose 启动 PostgreSQL(5433) + Redis(6379)，
#                     等待端口就绪后运行 VibeSkill 后端集成/冒烟测试：
#                     tests/smoke_test.py、tests/test_marketplace_round2.py、
#                     tests/test_marketplace_security.py
#   VERIFY_SKIP_FRONTEND=1  跳过前端检查（记为 SKIP）
#   REPO=<path>             覆盖仓库根目录（默认按脚本相对路径推导）
#
# 退出码：0 全部必需步骤通过；1 存在失败步骤；2 参数错误。
set -uo pipefail

usage() {
  cat <<'EOF'
VibeSkill monorepo 统一验证脚本

用法:
  bash scripts/verify.sh [选项]

选项:
  --offline         离线模式（默认）：仅运行无需中间件的必需检查
  --with-services   额外启动 PostgreSQL(5433) + Redis(6379) 并运行后端集成/冒烟测试
  -h, --help        显示本帮助并退出

环境变量:
  REPO=<path>             覆盖仓库根目录（默认按脚本所在路径推导）
  VERIFY_SKIP_FRONTEND=1  跳过前端 type-check / build（记为 SKIP）

离线检查步骤:
  1. bash scripts/check_vibe_common_sync.sh（vibe_common 一致性）
  2. VibeSkill 后端单测：tests/test_user_info_safe.py、tests/test_llm_provider.py、tests/test_market_data_providers.py
  3. VibeAdmin 后端单测：tests/test_llm_providers.py、tests/test_marketplace_admin.py、tests/test_beta_invite_admin.py、tests/test_admin_captcha.py、tests/test_admin_2fa.py
  4. VibeSkill 前端：i18n 键一致性检查（npm run check:i18n）+ 单元测试（npm run test:unit）+ npm run type-check + npm run build:prod
  5. VibeAdmin 前端：pnpm test:marketplace + pnpm test:beta + pnpm test:auth + pnpm test:2fa（Node 原生测试）+ pnpm build（无 pnpm 时 corepack pnpm）

--with-services 额外步骤:
  - 检查 docker 可用性
  - docker compose -f docker-compose.middleware.yml up -d postgres redis
  - 等待 5433/6379 端口就绪（最多约 60s）
  - 运行 VibeSkill 后端 tests/smoke_test.py、tests/test_marketplace_round2.py、
    tests/test_marketplace_security.py

退出码:
  0  全部必需步骤通过
  1  存在失败的必需步骤
  2  参数错误
EOF
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${REPO:-$(cd "$SCRIPT_DIR/.." && pwd)}"
WITH_SERVICES=0

while [ $# -gt 0 ]; do
  case "$1" in
    --offline)
      WITH_SERVICES=0
      ;;
    --with-services)
      WITH_SERVICES=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "[verify] 未知参数: $1" >&2
      echo "[verify] 使用 --help 查看用法" >&2
      exit 2
      ;;
  esac
  shift
done

export PATH="$HOME/.local/bin:/usr/local/bin:/opt/homebrew/bin:$PATH"

PASSED_STEPS=""
FAILED_STEPS=""
SKIPPED_STEPS=""

log() { echo "[verify] $*"; }

record_pass() {
  PASSED_STEPS="${PASSED_STEPS}  - $1
"
  log "PASS $1"
}

record_fail() {
  FAILED_STEPS="${FAILED_STEPS}  - $1
"
  log "FAIL $1"
}

record_skip() {
  SKIPPED_STEPS="${SKIPPED_STEPS}  - $1
"
  log "SKIP $1"
}

# run_step <名称> <工作目录> <命令...>
run_step() {
  local name="$1"
  local dir="$2"
  shift 2
  if [ ! -d "$dir" ]; then
    record_fail "$name（目录不存在: $dir）"
    return 1
  fi
  log "---- $name ----"
  if ( cd "$dir" && "$@" ); then
    record_pass "$name"
    return 0
  else
    record_fail "$name"
    return 1
  fi
}

port_listening() {
  local port="$1"
  if command -v lsof >/dev/null 2>&1; then
    lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1
  elif command -v nc >/dev/null 2>&1; then
    nc -z 127.0.0.1 "$port" >/dev/null 2>&1
  else
    return 1
  fi
}

COMPOSE_FILE="$REPO/docker-compose.middleware.yml"
VS_DIR="$REPO/VibeSkill/vibe-base"
VS_PY="$VS_DIR/.venv/bin/python"
AD_DIR="$REPO/VibeAdmin/vibe-admin"
AD_PY="$AD_DIR/.venv/bin/python"

if [ ! -d "$REPO" ]; then
  echo "[verify] 仓库不存在: $REPO" >&2
  exit 1
fi
cd "$REPO" || exit 1

if [ "$WITH_SERVICES" = "1" ]; then
  MODE="with-services"
else
  MODE="offline"
fi
log "repo=$REPO mode=$MODE"

# ---------- 1. vibe_common 一致性 ----------
if [ -f "$REPO/scripts/check_vibe_common_sync.sh" ]; then
  run_step "vibe_common 一致性检查" "$REPO" bash scripts/check_vibe_common_sync.sh
else
  record_fail "vibe_common 一致性检查（缺少 scripts/check_vibe_common_sync.sh）"
fi

# ---------- 2. VibeSkill 后端离线单元测试 ----------
if [ ! -x "$VS_PY" ]; then
  log "提示：未找到 $VS_PY；请在 $VS_DIR 创建虚拟环境并安装依赖（例如 python3.13 -m venv .venv && .venv/bin/pip install -r requirements.txt）"
  record_fail "VibeSkill 后端离线单测（缺少 .venv/bin/python）"
else
  run_step "VibeSkill 后端 test_user_info_safe" "$VS_DIR" "$VS_PY" tests/test_user_info_safe.py
  run_step "VibeSkill 后端 test_llm_provider" "$VS_DIR" "$VS_PY" tests/test_llm_provider.py
  run_step "VibeSkill 后端 test_market_data_providers" "$VS_DIR" "$VS_PY" tests/test_market_data_providers.py
fi

# ---------- 3. VibeAdmin 后端离线单元测试 ----------
if [ ! -x "$AD_PY" ]; then
  log "提示：未找到 $AD_PY；请在 $AD_DIR 创建虚拟环境并安装依赖（例如 python3.12 -m venv .venv && .venv/bin/pip install -r requirements.txt）"
  record_fail "VibeAdmin 后端离线单测（缺少 .venv/bin/python）"
else
  run_step "VibeAdmin 后端 test_llm_providers" "$AD_DIR" "$AD_PY" tests/test_llm_providers.py
  run_step "VibeAdmin 后端 test_marketplace_admin" "$AD_DIR" "$AD_PY" tests/test_marketplace_admin.py
  run_step "VibeAdmin 后端 test_beta_invite_admin" "$AD_DIR" "$AD_PY" tests/test_beta_invite_admin.py
  run_step "VibeAdmin 后端 test_admin_captcha" "$AD_DIR" "$AD_PY" tests/test_admin_captcha.py
  run_step "VibeAdmin 后端 test_admin_2fa" "$AD_DIR" "$AD_PY" tests/test_admin_2fa.py
fi

# ---------- 4/5. 前端 ----------
if [ "${VERIFY_SKIP_FRONTEND:-0}" = "1" ]; then
  record_skip "前端检查（VERIFY_SKIP_FRONTEND=1）"
else
  VS_WEB="$REPO/VibeSkill/vibe-base-web"
  if [ -d "$VS_WEB/node_modules" ]; then
    if command -v npm >/dev/null 2>&1; then
      run_step "VibeSkill i18n 键一致性检查" "$VS_WEB" npm run check:i18n
      run_step "VibeSkill 前端单元测试" "$VS_WEB" npm run test:unit
      run_step "VibeSkill 前端 type-check" "$VS_WEB" npm run type-check
      run_step "VibeSkill 前端 build:prod" "$VS_WEB" npm run build:prod
    else
      record_fail "VibeSkill 前端（未找到 npm）"
    fi
  else
    log "提示：未找到 $VS_WEB/node_modules；请先在 $VS_WEB 执行 npm install"
    record_fail "VibeSkill 前端（缺少 node_modules，请先 npm install）"
  fi

  AD_WEB="$REPO/VibeAdmin/vibe-admin-web"
  if [ -d "$AD_WEB/node_modules" ]; then
    if command -v pnpm >/dev/null 2>&1; then
      run_step "VibeAdmin 前端 test:marketplace" "$AD_WEB" pnpm test:marketplace
      run_step "VibeAdmin 前端 test:beta" "$AD_WEB" pnpm test:beta
      run_step "VibeAdmin 前端 test:auth" "$AD_WEB" pnpm test:auth
      run_step "VibeAdmin 前端 test:2fa" "$AD_WEB" pnpm test:2fa
      run_step "VibeAdmin 前端 build" "$AD_WEB" pnpm build
    elif command -v corepack >/dev/null 2>&1; then
      run_step "VibeAdmin 前端 test:marketplace" "$AD_WEB" corepack pnpm test:marketplace
      run_step "VibeAdmin 前端 test:beta" "$AD_WEB" corepack pnpm test:beta
      run_step "VibeAdmin 前端 test:auth" "$AD_WEB" corepack pnpm test:auth
      run_step "VibeAdmin 前端 test:2fa" "$AD_WEB" corepack pnpm test:2fa
      run_step "VibeAdmin 前端 build" "$AD_WEB" corepack pnpm build
    else
      record_fail "VibeAdmin 前端（未找到 pnpm/corepack）"
    fi
  else
    log "提示：未找到 $AD_WEB/node_modules；请先在 $AD_WEB 执行 pnpm install"
    record_fail "VibeAdmin 前端（缺少 node_modules，请先 pnpm install）"
  fi
fi

# ---------- 6. 可选：带中间件的后端集成/冒烟测试 ----------
run_with_services() {
  if ! command -v docker >/dev/null 2>&1; then
    log "提示：未找到 docker，无法运行 --with-services（请安装/启动 Docker Desktop）"
    record_fail "中间件启动（docker 不可用）"
    return
  fi
  if ! docker info >/dev/null 2>&1; then
    log "提示：docker daemon 未运行，无法运行 --with-services（请先启动 Docker Desktop）"
    record_fail "中间件启动（docker daemon 不可用）"
    return
  fi
  if [ ! -f "$COMPOSE_FILE" ]; then
    record_fail "中间件启动（缺少 docker-compose.middleware.yml）"
    return
  fi

  log "---- 启动中间件 postgres(5433) + redis(6379) ----"
  if ! docker compose -f "$COMPOSE_FILE" up -d postgres redis; then
    record_fail "中间件启动（docker compose up -d postgres redis 失败）"
    return
  fi

  local waited=0
  local ready=0
  while [ "$waited" -lt 60 ]; do
    if port_listening 5433 && port_listening 6379; then
      ready=1
      break
    fi
    sleep 1
    waited=$((waited + 1))
  done

  if [ "$ready" != "1" ]; then
    local missing=""
    port_listening 5433 || missing="$missing 5433(PostgreSQL)"
    port_listening 6379 || missing="$missing 6379(Redis)"
    log "提示：可用 docker compose -f $COMPOSE_FILE logs postgres redis 查看启动日志"
    record_fail "中间件就绪（60s 内端口未就绪:$missing）"
    return
  fi
  record_pass "中间件启动（postgres:5433 / redis:6379 就绪）"

  if [ ! -x "$VS_PY" ]; then
    log "提示：未找到 $VS_PY；请在 $VS_DIR 创建虚拟环境并安装依赖"
    record_fail "VibeSkill 后端集成/冒烟测试（缺少 .venv/bin/python）"
    return
  fi

  local t
  for t in tests/smoke_test.py tests/test_marketplace_round2.py tests/test_marketplace_security.py; do
    if [ ! -f "$VS_DIR/$t" ]; then
      record_fail "VibeSkill 后端 $t（文件不存在）"
      continue
    fi
    log "---- 运行 $t ----"
    if ( cd "$VS_DIR" && "$VS_PY" "$t" ); then
      record_pass "VibeSkill 后端 $t"
    else
      record_fail "VibeSkill 后端 $t"
    fi
  done
}

if [ "$WITH_SERVICES" = "1" ]; then
  run_with_services
else
  record_skip "VibeSkill 后端集成/冒烟测试（需 --with-services）"
fi

echo
echo "==================== verify summary ===================="
echo "PASS:"
if [ -n "$PASSED_STEPS" ]; then
  printf '%s' "$PASSED_STEPS"
else
  echo "  (none)"
fi
echo "FAIL:"
if [ -n "$FAILED_STEPS" ]; then
  printf '%s' "$FAILED_STEPS"
else
  echo "  (none)"
fi
echo "SKIP:"
if [ -n "$SKIPPED_STEPS" ]; then
  printf '%s' "$SKIPPED_STEPS"
else
  echo "  (none)"
fi
echo "======================================================="

if [ -n "$FAILED_STEPS" ]; then
  log "FAILED"
  exit 1
fi
log "ALL REQUIRED CHECKS PASSED"
exit 0
