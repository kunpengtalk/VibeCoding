#!/usr/bin/env bash
# VibeSkill monorepo（Python/FastAPI + Vue 3）统一验证脚本。
#
# 默认（离线模式）：
#   1. vibe_common 一致性检查（scripts/check_vibe_common_sync.sh）
#   2. VibeSkill 后端离线单元测试（test_user_info_safe.py / test_llm_provider.py / test_market_data_providers.py）
#   3. VibeAdmin 后端离线单元测试（test_llm_providers.py / test_marketplace_admin.py / test_beta_invite_admin.py / test_admin_captcha.py / test_admin_2fa.py）
#   4. VibeSkill 前端 type-check + build:prod
#   5. VibeAdmin 前端 build
#
# 可选：
#   --with-services   先通过 docker compose 拉起本地 PostgreSQL(5433) + Redis(6379)，
#                     再运行 VibeSkill 后端集成/冒烟测试：
#                     tests/smoke_test.py、tests/test_marketplace_round2.py、
#                     tests/test_marketplace_security.py
#   VERIFY_SKIP_FRONTEND=1  跳过前端（仅后端快速检查）
#
# 退出码：0 全部必需步骤通过；非 0 任一失败。
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${REPO:-$(cd "$SCRIPT_DIR/../../.." && pwd)}"
WITH_SERVICES=0
for arg in "$@"; do
  case "$arg" in
    --with-services) WITH_SERVICES=1 ;;
    --offline) WITH_SERVICES=0 ;;
    -h|--help)
      sed -n '2,25p' "$0"
      exit 0
      ;;
    *) echo "[verify] 未知参数: $arg" >&2; exit 2 ;;
  esac
done

export PATH="$HOME/.local/bin:/usr/local/bin:/opt/homebrew/bin:$PATH"

FAILED_STEPS=""
SKIPPED_STEPS=""
PASSED_STEPS=""

step() { echo "[verify] $*"; }
record_pass() { PASSED_STEPS="${PASSED_STEPS:+$PASSED_STEPS; }$1"; step "PASS  $1"; }
record_fail() {
  FAILED_STEPS="${FAILED_STEPS:+$FAILED_STEPS; }$1"
  echo "[verify] FAIL  $1" >&2
}
record_skip() {
  SKIPPED_STEPS="${SKIPPED_STEPS:+$SKIPPED_STEPS; }$1"
  step "SKIP  $1"
}

# 运行一个必需步骤：run_required <名称> <工作目录> <命令...>
run_required() {
  local name="$1"; shift
  local dir="$1"; shift
  step "---- $name ----"
  if ( cd "$dir" && "$@" ); then
    record_pass "$name"
  else
    record_fail "$name"
  fi
}

cd "$REPO" || { echo "[verify] 仓库不存在: $REPO" >&2; exit 1; }
step "repo=$REPO"

# ---------- 1. vibe_common 一致性 ----------
if [ -f "$REPO/scripts/check_vibe_common_sync.sh" ]; then
  run_required "vibe_common 一致性检查" "$REPO" bash scripts/check_vibe_common_sync.sh
else
  record_fail "vibe_common 一致性检查（缺少 scripts/check_vibe_common_sync.sh）"
fi

# ---------- 2. VibeSkill 后端离线单元测试 ----------
VS_PY="$REPO/VibeSkill/vibe-base/.venv/bin/python"
[ -x "$VS_PY" ] || VS_PY="$(command -v python3 || true)"
if [ -n "$VS_PY" ] && [ -d "$REPO/VibeSkill/vibe-base" ]; then
  run_required "VibeSkill 后端 test_user_info_safe" "$REPO/VibeSkill/vibe-base" "$VS_PY" tests/test_user_info_safe.py
  run_required "VibeSkill 后端 test_llm_provider" "$REPO/VibeSkill/vibe-base" "$VS_PY" tests/test_llm_provider.py
  run_required "VibeSkill 后端 test_market_data_providers" "$REPO/VibeSkill/vibe-base" "$VS_PY" tests/test_market_data_providers.py
else
  record_fail "VibeSkill 后端离线测试（缺少 .venv/python 或目录）"
fi

# ---------- 3. VibeAdmin 后端离线单元测试 ----------
AD_PY="$REPO/VibeAdmin/vibe-admin/.venv/bin/python"
[ -x "$AD_PY" ] || AD_PY="$(command -v python3 || true)"
if [ -n "$AD_PY" ] && [ -d "$REPO/VibeAdmin/vibe-admin" ]; then
  run_required "VibeAdmin 后端 test_llm_providers" "$REPO/VibeAdmin/vibe-admin" "$AD_PY" tests/test_llm_providers.py
  run_required "VibeAdmin 后端 test_marketplace_admin" "$REPO/VibeAdmin/vibe-admin" "$AD_PY" tests/test_marketplace_admin.py
  run_required "VibeAdmin 后端 test_beta_invite_admin" "$REPO/VibeAdmin/vibe-admin" "$AD_PY" tests/test_beta_invite_admin.py
  run_required "VibeAdmin 后端 test_admin_captcha" "$REPO/VibeAdmin/vibe-admin" "$AD_PY" tests/test_admin_captcha.py
  run_required "VibeAdmin 后端 test_admin_2fa" "$REPO/VibeAdmin/vibe-admin" "$AD_PY" tests/test_admin_2fa.py
else
  record_fail "VibeAdmin 后端离线测试（缺少 .venv/python 或目录）"
fi

# ---------- 4/5. 前端 ----------
if [ "${VERIFY_SKIP_FRONTEND:-0}" = "1" ]; then
  record_skip "前端 type-check / build（VERIFY_SKIP_FRONTEND=1）"
else
  if [ -d "$REPO/VibeSkill/vibe-base-web/node_modules" ]; then
    run_required "VibeSkill Web type-check" "$REPO/VibeSkill/vibe-base-web" npm run type-check
    run_required "VibeSkill Web build:prod" "$REPO/VibeSkill/vibe-base-web" npm run build:prod
  else
    record_fail "VibeSkill Web（缺少 node_modules，请先 npm install）"
  fi

  if [ -d "$REPO/VibeAdmin/vibe-admin-web/node_modules" ]; then
    if command -v pnpm >/dev/null 2>&1; then
      run_required "VibeAdmin Web build" "$REPO/VibeAdmin/vibe-admin-web" pnpm build
    elif command -v corepack >/dev/null 2>&1; then
      run_required "VibeAdmin Web build" "$REPO/VibeAdmin/vibe-admin-web" corepack pnpm build
    else
      record_fail "VibeAdmin Web（未找到 pnpm/corepack）"
    fi
  else
    record_fail "VibeAdmin Web（缺少 node_modules，请先 pnpm install）"
  fi
fi

# ---------- 6. 可选：带中间件的后端集成/冒烟测试 ----------
run_with_services() {
  cd "$REPO" || return 1
  if ! command -v docker >/dev/null 2>&1; then
    echo "[verify] docker 不可用，无法运行 --with-services" >&2
    return 1
  fi
  step "启动中间件 PostgreSQL(5433) + Redis(6379) ..."
  docker compose -f docker-compose.middleware.yml up -d postgres redis || return 1
  local i
  for i in $(seq 1 40); do
    if docker compose -f docker-compose.middleware.yml ps --status running postgres redis 2>/dev/null | grep -q postgres; then
      if lsof -nP -iTCP:5433 -sTCP:LISTEN >/dev/null 2>&1 && lsof -nP -iTCP:6379 -sTCP:LISTEN >/dev/null 2>&1; then
        break
      fi
    fi
    sleep 1
  done
  if ! lsof -nP -iTCP:5433 -sTCP:LISTEN >/dev/null 2>&1 || ! lsof -nP -iTCP:6379 -sTCP:LISTEN >/dev/null 2>&1; then
    echo "[verify] 中间件 60s 内未就绪（5433/6379）" >&2
    return 1
  fi
  local BACKEND="$REPO/VibeSkill/vibe-base"
  local test_files=(tests/smoke_test.py tests/test_marketplace_round2.py tests/test_marketplace_security.py)
  local ok=0
  local t
  for t in "${test_files[@]}"; do
    if [ -f "$BACKEND/$t" ]; then
      step "运行 $t ..."
      if ( cd "$BACKEND" && "$VS_PY" "$t" ); then
        step "PASS  $t"
      else
        echo "[verify] FAIL  $t" >&2
        ok=1
      fi
    fi
  done
  return "$ok"
}

if [ "$WITH_SERVICES" = "1" ]; then
  step "---- 后端集成/冒烟测试（--with-services）----"
  if run_with_services; then
    record_pass "VibeSkill 后端 smoke / round2 / security 测试"
  else
    record_fail "VibeSkill 后端 smoke / round2 / security 测试"
  fi
else
  record_skip "VibeSkill 后端集成/冒烟测试（需 --with-services 或 VERIFY 时手动执行）"
fi

echo
echo "==================== verify summary ===================="
echo "PASS: ${PASSED_STEPS:-none}"
echo "FAIL: ${FAILED_STEPS:-none}"
echo "SKIP: ${SKIPPED_STEPS:-none}"
echo "======================================================="

if [ -n "$FAILED_STEPS" ]; then
  exit 1
fi
echo "[verify] PASS"
exit 0
