# VibeSkill 本地与生产启动指南

本文说明如何在本地或服务器上启动 VibeSkill 全栈（前端 + 后端 + 中间件 + 运营后台）。

## 1. 服务端口规划

| 服务 | 端口 | 说明 |
| --- | ---: | --- |
| VibeSkill 前端 | 5175 | Vue 3 + Vite，`strictPort: true` |
| VibeSkill 后端 | 8081 | FastAPI + uvicorn，`/docs` 自动文档 |
| 运营后台前端 | 5173 | VibeAdmin 前端 |
| 运营后台后端 | 8080 | FastAPI，与 VibeSkill 共享同一 PostgreSQL |
| PostgreSQL | 5433 | 主数据库（`vibe` 库） |
| Redis | 6379 | 缓存 / 限流 / token 黑名单 |
| MinIO | 9000 / 9001 | S3 兼容对象存储 |

---

## 2. 本地一键启动

```bash
cd /Users/jwangkun/Coding/VibeSkill
./start-all.sh
```

脚本会：

1. 启动 Docker 中间件（PostgreSQL / Redis / MinIO）
2. 启动 VibeSkill 后端（8081）
3. 启动 VibeSkill 前端（5175）
4. 可选：启动运营后台（8080 / 5173）
5. 等待端口就绪并做健康检查

---

## 3. 手动启动

### 3.1 中间件

```bash
docker compose -f docker-compose.middleware.yml up -d
```

### 3.2 VibeSkill 后端

```bash
cd VibeSkill/vibe-base
python main.py        # 默认 :8081
```

首次启动会自动：

- 建表（统一 ORM 模型 `vibe_common/models`）
- 灌入默认 AI 能力种子
- 灌入市场种子数据（`data/market_seed.json`）

### 3.3 VibeSkill 前端

```bash
cd VibeSkill/vibe-base-web
npm install
npm run dev          # 默认 :5175
```

### 3.4 运营后台（可选）

```bash
cd VibeAdmin/vibe-admin && python run_server.py       # :8080
cd VibeAdmin/vibe-admin-web && npm install && pnpm dev  # :5173
```

---

## 4. 部署

生产部署位于 `deploy/`：

- `deploy/prod/docker-compose.prod.yml`：VibeAdmin 主站
- `deploy/prod/docker-compose.vibebase-cn.yml`：VibeSkill 用户端

### 4.1 Docker 化后端

```bash
cd VibeSkill/vibe-base
docker compose up -d --build
```

### 4.2 前端 Docker 化

```bash
cd VibeSkill/vibe-base-web
docker build -t vibeskill-web .
docker run -p 80:80 vibeskill-web
```

---

## 5. 验证与常用命令

统一验证入口（顶层仓库根目录，`scripts/verify.sh`）：

```bash
make verify                             # 等同 bash scripts/verify.sh（默认离线）
bash scripts/verify.sh --offline        # 离线必需检查：vibe_common 同步 + 后端离线单测 + 前端 type-check/build
bash scripts/verify.sh --with-services  # 额外启动中间件（PG 5433 / Redis 6379）并运行后端集成/冒烟测试
bash scripts/verify.sh --help           # 查看参数、环境变量与检查范围
```

单步常用命令：

```bash
# vibe_common 一致性
bash scripts/check_vibe_common_sync.sh

# VibeSkill 后端离线单测（使用 .venv，无需 DB）
cd VibeSkill/vibe-base
.venv/bin/python tests/test_user_info_safe.py
.venv/bin/python tests/test_llm_provider.py

# VibeSkill 后端冒烟/集成测试（需先启动中间件 PostgreSQL 5433 + Redis 6379）
.venv/bin/python tests/smoke_test.py
.venv/bin/python tests/test_marketplace_round2.py
.venv/bin/python tests/test_marketplace_security.py

# VibeAdmin 后端离线单测（使用 .venv，无需 DB）
cd VibeAdmin/vibe-admin
.venv/bin/python tests/test_llm_providers.py

# 前端构建
cd VibeSkill/vibe-base-web && npm run type-check && npm run build:prod
cd VibeAdmin/vibe-admin-web && pnpm build

# Docker 一键重启
docker compose -f docker-compose.middleware.yml down
```

---

## 6. 数据库迁移

本仓库使用 SQLAlchemy / SQLModel `create_all` + 幂等 `ALTER TABLE ... ADD COLUMN IF NOT EXISTS`
完成建表与字段演进。市场模型位于 `vibe_common/models/marketplace.py`，
新增表会自动创建，新增列通过 `init_data.py` 的 `ALTER TABLE` 补齐。
