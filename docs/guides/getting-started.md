# 快速开始

## 前置条件

- Node.js 22+、npm 10+（VibeAdmin 可用 pnpm）
- Python 3.13（VibeSkill/vibe-base 已带 `.venv`）
- Docker Desktop（用于 PostgreSQL / Redis / MinIO）

## 1. 启动中间件

```bash
docker compose -f docker-compose.middleware.yml up -d
```

默认：

- PostgreSQL：`localhost:5433`，库 `vibe`，用户/密码 `vibe`
- Redis：`localhost:6379`
- MinIO：`localhost:9000`（控制台 9001）

## 2. 启动 VibeSkill 后端

```bash
cd VibeSkill/vibe-base
cp .env.example .env   # 首次需要配置 SECRET_KEY / DATABASE_URL 等
.venv/bin/python main.py
```

访问 `http://localhost:8081/docs` 查看统一 API 文档。

## 3. 启动 VibeSkill 前端

```bash
cd VibeSkill/vibe-base-web
npm install
npm run dev
```

访问 `http://localhost:5175/`。

## 4. 启动 VibeAdmin（运营后台）

```bash
cd VibeAdmin/vibe-admin
.venv/bin/python run_server.py
```

```bash
cd VibeAdmin/vibe-admin-web
pnpm install
pnpm dev
```

访问 `http://localhost:5173/`。

## 常用验证命令

```bash
# 后端冒烟测试（会自动建表/写测试数据）
cd VibeSkill/vibe-base && .venv/bin/python tests/smoke_test.py

# 前端生产构建
cd VibeSkill/vibe-base-web && npm run build:prod

# 同步检查 vibe_common
make check
```
