# 部署指南

## 端口与架构

| 组件 | 本地端口 | 说明 |
| --- | ---: | --- |
| VibeSkill 前端 | 5175 | Vite dev；生产由 Nginx 托管 `dist/` |
| VibeSkill 后端 | 8081 | FastAPI，`/docs` 文档 |
| VibeAdmin 前端 | 5173 | 管理后台 |
| VibeAdmin 后端 | 8080 | 与 VibeSkill 共享 PostgreSQL |
| PostgreSQL | 5433 | 主库 `vibe` |
| Redis | 6379 | 限流 / 缓存 / token 黑名单 |

## Docker Compose

仓库根目录：

```bash
# 中间件
docker compose -f docker-compose.middleware.yml up -d

# VibeSkill 后端（复用中间件 PG/Redis）
docker compose -f docker-compose.vibebase.yml up -d --build
```

生产编排位于 `deploy/prod/`：

- `docker-compose.prod.yml`：VibeAdmin + VibeSkill 用户端 + 独立数据库
- `docker-compose.vibebase-cn.yml`：国内服务器版本（含 PostgreSQL/Redis/MinIO 容器）

## 前端构建

```bash
cd VibeSkill/vibe-base-web
npm ci
npm run build:prod      # 输出 dist/
```

Nginx 将 `/api/v1` 反向代理到 VibeSkill 后端（8081），其余路径回退到 `index.html`。

## 数据初始化

后端启动时 `database/init_data.py` 会：

1. `Base.metadata.create_all(engine)` 创建所有表（含市场表）
2. 幂等 `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` 补齐历史表字段
3. 灌入默认 AI 能力种子
4. 若市场表为空，从 `data/market_seed.json` 灌入 24 技能 / 24 模板 / 20 数据产品 / 4 来源 / 6 创作者

## 环境变量

生产需通过环境变量注入：

- `DATABASE_URL`、`REDIS_URL`、`SECRET_KEY`、`MASTER_KEY`
- `VIBEPAY_CORPORATE_ID`、`VIBEPAY_CORPORATE_SECRET`、`VIBEPAY_APP_ID`
- 可选：`DATACOMMONS_API_KEY`、`PREMIUM_DATA_API_KEY`、`VIBESKILL_SALE_ENDS_AT`
