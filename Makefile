# Vibe monorepo — 常用脚手架命令
# 用法: make help | make verify | make check | make smoke | make sync-common

ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
VIBE_BASE := $(ROOT)/VibeSkill/vibe-base
SCRIPTS := $(ROOT)/scripts

.PHONY: help verify verify-offline verify-services check sync-common smoke unit-safe health-hint status

help:
	@echo "Vibe monorepo targets:"
	@echo "  make verify           - 统一验证入口（默认离线模式，等同 bash scripts/verify.sh）"
	@echo "  make verify-offline   - 离线必需检查（vibe_common + 后端离线单测 + 前端 type-check/build）"
	@echo "  make verify-services  - 额外启动 PG/Redis 并运行后端集成/冒烟测试（需 Docker）"
	@echo "  make sync-common  - 同步 vibe_common Base → Admin 并校验"
	@echo "  make check        - vibe_common 一致性检查"
	@echo "  make smoke        - VibeSkill 冒烟测试 (需 PG/Redis + .venv)"
	@echo "  make unit-safe    - /user/info 白名单单测 (无 DB)"
	@echo "  make status       - 打印子模块与工作区状态"

verify:
	@bash "$(SCRIPTS)/verify.sh"

verify-offline:
	@bash "$(SCRIPTS)/verify.sh" --offline

verify-services:
	@bash "$(SCRIPTS)/verify.sh" --with-services

check:
	@bash "$(SCRIPTS)/check_vibe_common_sync.sh"

sync-common:
	@rsync -a --exclude='__pycache__' \
		"$(VIBE_BASE)/vibe_common/" \
		"$(ROOT)/VibeAdmin/vibe-admin/vibe_common/"
	@bash "$(SCRIPTS)/check_vibe_common_sync.sh"

smoke:
	@cd "$(VIBE_BASE)" && .venv/bin/python tests/smoke_test.py

unit-safe:
	@cd "$(VIBE_BASE)" && .venv/bin/python tests/test_user_info_safe.py

health-hint:
	@echo "VibeSkill:  curl -s http://127.0.0.1:8081/health"
	@echo "VibeAdmin: curl -s http://127.0.0.1:8080/health"

status:
	@git -C "$(ROOT)" submodule status
	@echo "---- working tree ----"
	@git -C "$(ROOT)" status --short
