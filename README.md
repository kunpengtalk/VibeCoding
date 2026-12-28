# VibeSkill — 面向 AI Agent 的三业务线资产市场

VibeSkill 是一套企业级的**Agent Skills / Website Templates / Data APIs** 资产市场解决方案。
前端为 Vue 3 + Vite + Tailwind，后端为 Python 3.13 + FastAPI + SQLModel + PostgreSQL/Redis，
并通过统一 JWT、积分账户与 VibePay 网关实现注册、支付、订阅、credits 计费与用量审计。

> 旧项目曾使用 Node/Express + JSON 文件存储；本仓库已将该业务的全部核心能力
> （市场目录、统一结算、API Key、数据适配层、多屏预览、订阅与计费）
> 完整迁移到 Python + PostgreSQL 技术栈，并保留原有用户体系。

---

## 目录结构

```
VibeSkill/
├── VibeSkill/          # C 端用户业务（原 VibeBase，已更名）
│   ├── vibe-base/       # FastAPI 后端：认证、支付、积分、市场 API、数据适配层
│   └── vibe-base-web/   # Vue 3 前端：落地页、市场、账户、控制台
├── VibeAdmin/          # 运营管理后台
│   ├── vibe-admin/      # FastAPI 后端：管理员体系、市场内容/订单管理
│   └── vibe-admin-web/  # Vue 3 管理后台：市场运营、用户/订单/日志/权限
├── deploy/              # 生产 Docker / Nginx 部署脚本
├── docs/                # 架构与指南文档
├── scripts/             # 通用脚本（统一验证 verify.sh、vibe_common 一致性检查等）
├── docker-compose.middleware.yml  # 本地中间件（PostgreSQL 5433 + Redis 6379）
├── docker-compose.vibebase.yml   # VibeSkill 容器化运行
├── Makefile             # 常用脚手架命令
├── README.md            # 本文件
└── STARTUP.md           # 本地一键启动说明
```

---

## 架构总览

```
┌──────────────────────────────┐
│ 用户端 (Vue 3 SPA, :5175)   │
│  落地页 / 市场 / 账户 / 控制台 │
└───────┬──────────────────────┘
        │  /api/v1/...
        ▼
┌──────────────────────────────┐
│ FastAPI 后端 (Python, :8081) │
│  · JWT 双 token 认证         │
│  · 用户 / 订单 / 积分 / API Key │
│  · 市场目录 + 结算 + 数据适配 │
└───────┬──────────────────────┘
        │  SQLAlchemy / SQLModel
        ▼
┌──────────────────────────────┐
│ PostgreSQL 16 (:5433) + Redis│
│  users / point_accounts /    │
│  market_skills/templates/data│
│  market_orders/api_keys/usage│
└───────┬──────────────────────┘
        ▼
┌──────────────────────────────┐
│ 运营后台 (Vue 3, :5173)      │
│ FastAPI (:8080) 共享同一 DB  │
└──────────────────────────────┘
```

---

## 三业务线

| 业务线 | 说明 | 路由 |
| --- | --- | --- |
| Agent Skills | 设计级界面技能，含 18 种交互式 mockup 预览（12 技能 + 6 模板专属）。 | `/marketplace`, `/skills/{id}` |
| Website Templates | 博客、WordPress、电商、落地页、作品集与 SaaS 模板，双许可证与 ZIP 下载。 | `/templates`, `/templates/{id}` |
| Data APIs | 开源数据聚合 + 免费 / 付费数据接口，在线 Playground、API Key、credits 计费与用量审计。 | `/data`, `/data/{id}` |

---

## 核心功能

### 用户与账户
- 用户名 / 邮箱 / 手机号注册与登录，JWT 双 token（access + refresh）。
- 统一 `users` 表存储账户、余额、会员与认证状态；`market_profiles` 存储市场权益与计划。
- `point_accounts` / `point_transactions` 管理积分账本，与市场 credits 语义对应。

### 市场与目录
- PostgreSQL 持久化技能、模板、数据产品、来源与同步日志。
- 搜索、筛选、排序、分页、详情、版本、文件、相关推荐。
- 多屏预览引擎（Vue 实现）渲染 12 种技能 + 6 种模板专属 mockup 与 12 套配色。

### 订阅与结算
- Free / Creator / Studio / Lifetime 四档方案，服务端统一计价。
- 一次性购买技能、模板许可证（Personal / Commercial）与数据产品。
- 订单、支付、退款/取消、订阅到期、credits 发放、权益写入完整闭环。
- VibePay 原生 API 支付集成（createOrder → 扫码 → 异步回调验签 → 幂等入账）。

### Data APIs
- 数据提供方适配层（Data Commons / DBnomics / DataHub / Open-Meteo / World Bank / Premium）。
- 试调用 `/market/data-products/{id}/try` 与正式调用 `/market/data-products/{id}/query`。
- API Key 鉴权（`vsk_live_...`）、credits 计量、用量记录、限流与快照回退。
- 严格保留 provider、`sourceUrl`、`license` 与 attribution 合规署名。

### 运营后台
- 技能、模板、数据产品、订单、来源、系统设置统一管理。
- 用户、会员、充值、工单、公告、权限体系沿用原有 VibeAdmin 能力。

---

## 技术栈

| 层 | 选型 |
| --- | --- |
| 前端 | Vue 3 + TypeScript + Vite 6 + Tailwind CSS 4 + Pinia + shadcn-vue |
| 后端 | Python 3.13 + FastAPI 0.115 + SQLModel + SQLAlchemy 2.0 |
| 数据库 | PostgreSQL 16（主数据） + Redis（缓存 / 限流 / token 黑名单） |
| 存储 | MinIO / S3 兼容对象存储 |
| 支付 | VibePay 免签支付网关（可降级为本地模拟支付） |
| 部署 | Docker Compose + Nginx |

---

## 快速开始

```bash
# 1) 启动中间件（PostgreSQL 5433 + Redis 6379 + MinIO 9000）
docker compose -f docker-compose.middleware.yml up -d

# 2) 启动 VibeSkill 后端
cd VibeSkill/vibe-base && python main.py      # :8081

# 3) 启动 VibeSkill 前端
cd VibeSkill/vibe-base-web && npm install && npm run dev      # :5175

# 4) 启动运营后台（可选）
cd VibeAdmin/vibe-admin && python run_server.py               # :8080
cd VibeAdmin/vibe-admin-web && npm install && pnpm dev        # :5173
```

后端首次启动会自动建表、灌入默认 AI 能力种子与完整市场种子数据（24 技能 / 24 模板 / 20 数据产品 / 4 来源 / 6 创作者）。

---

## 验证

统一验证入口为顶层仓库的 `scripts/verify.sh`（仓库级独立脚本，不依赖 `automation/` 目录）：

```bash
make verify                              # 等同 bash scripts/verify.sh（默认离线模式）
make verify-offline                      # 等同 bash scripts/verify.sh --offline
make verify-services                     # 等同 bash scripts/verify.sh --with-services
bash scripts/verify.sh --offline         # 离线必需检查，无需 PostgreSQL / Redis
bash scripts/verify.sh --with-services   # 额外启动中间件并运行后端集成/冒烟测试
bash scripts/verify.sh --help            # 查看参数、环境变量与检查范围
```

| 步骤 | 实际命令 | 说明 |
| --- | --- | --- |
| vibe_common 一致性 | `bash scripts/check_vibe_common_sync.sh` | 对比 VibeSkill 与 VibeAdmin 两份 vendored `vibe_common` |
| VibeSkill 后端离线单测 | `VibeSkill/vibe-base/.venv/bin/python tests/test_user_info_safe.py`、`tests/test_llm_provider.py`、`tests/test_market_data_providers.py` | 不依赖数据库（数据 provider 单测含离线 mock/fallback 与前端字段契约校验）；缺少 `.venv/bin/python` 时明确提示并 FAIL |
| VibeAdmin 后端离线单测 | `VibeAdmin/vibe-admin/.venv/bin/python tests/test_llm_providers.py`、`tests/test_marketplace_admin.py`、`tests/test_beta_invite_admin.py`、`tests/test_admin_captcha.py`、`tests/test_admin_2fa.py` | 不依赖数据库（管理后台接口测试用内存 SQLite + ASGI，覆盖 CRUD/权限/异常路径与内测/邀请码/系统设置/图形验证码/TOTP 2FA）；缺少 `.venv/bin/python` 时明确提示并 FAIL |
| VibeSkill i18n 键一致性 | `cd VibeSkill/vibe-base-web && npm run check:i18n`（即 `node scripts/check-i18n.mjs`） | 以 `en.ts` 为基准校验 zh/ja/ko/de/fr/ru 缺失键、多余键与 `{{var}}` 占位符一致性，不一致非 0 退出 |
| VibeSkill 前端单元测试 | `cd VibeSkill/vibe-base-web && npm run test:unit`（Vitest + @vue/test-utils + jsdom） | 需先 `npm install`；离线运行、不访问后端/DB；缺少 node_modules 时与原前端逻辑一致 FAIL |
| VibeSkill 前端 | `VibeSkill/vibe-base-web` 下 `npm run type-check`、`npm run build:prod` | 需先 `npm install` |
| VibeAdmin 前端 | `VibeAdmin/vibe-admin-web` 下 `pnpm test:marketplace`、`pnpm test:beta`、`pnpm test:auth`、`pnpm test:2fa`（Node 原生 `node --test` 跑市场运营/内测/登录/2FA 页纯逻辑测试）、`pnpm build`（无 pnpm 时 `corepack pnpm`） | 需先 `pnpm install`；测试不依赖后端/网络 |
| 中间件（仅 `--with-services`） | `docker compose -f docker-compose.middleware.yml up -d postgres redis` | 轮询等待 5433（PostgreSQL）/ 6379（Redis）就绪，最多约 60s |
| 后端集成 / 冒烟（仅 `--with-services`） | `VibeSkill/vibe-base/.venv/bin/python tests/{smoke_test.py,test_marketplace_round2.py,test_marketplace_security.py}` | 任一失败记 FAIL |

- 每步输出 `[verify] PASS/FAIL/SKIP <名称>`，结束时打印包含 PASS / FAIL / SKIP 三段的 `verify summary`；任一必需步骤失败则退出码非 0。
- 默认离线模式下，服务集成步骤输出 `SKIP ...（需 --with-services）`。
- 环境变量：`VERIFY_SKIP_FRONTEND=1` 跳过前端检查（记为 SKIP）；`REPO=<path>` 覆盖仓库根目录（默认按脚本相对路径推导）。
- 前置依赖：`VibeSkill/vibe-base/.venv`（Python 3.13）、`VibeAdmin/vibe-admin/.venv`（Python 3.12）、两个前端的 `node_modules` 需事先就绪。
- 前端 E2E（Playwright）**不在**默认 verify 中运行：需在 `VibeSkill/vibe-base-web` 下单独执行 `npm run test:e2e`（首次需 `npx playwright install chromium`）；E2E 全量 mock `/api/v1/**` 响应，不访问真实后端/支付/外部数据源。详见 `VibeSkill/vibe-base-web/TESTING.md`。

---

## 关键 API（摘要）

- 认证：`POST /api/v1/user/register` / `login` / `email-login` / `sms-login`
- 用户：`GET /api/v1/user/info` / `user/profile` / `user/update`
- 市场目录：`GET /api/v1/market/skills` / `templates` / `data-products`
- 订单与支付：`POST /api/v1/market/billing/checkout` / `pay` / `cancel`
- 数据调用：`POST /api/v1/market/data-products/{id}/try|query`
- 账户：`GET /api/v1/market/me` / `me/api-keys` / `me/usage`
- 管理后台：`GET /api/v1/marketplace/skills|templates|data-products|orders|sources`

---

## 环境变量

| 变量 | 说明 |
| --- | --- |
| `DATABASE_URL` | PostgreSQL 连接串（默认 `localhost:5433`） |
| `REDIS_URL` | Redis 连接串 |
| `SECRET_KEY` | JWT / 跨服务签名共享密钥 |
| `MASTER_KEY` | Fernet 主密钥（VibeAdmin 与 VibeSkill 保持一致） |
| `VIBEPAY_BASE_URL` | VibePay 网关地址 |
| `VIBEPAY_CORPORATE_ID` / `VIBEPAY_CORPORATE_SECRET` / `VIBEPAY_APP_ID` | VibePay 凭证 |
| `VIBEPAY_CNY_PER_USD` | 汇率换算 |
| `VIBESKILL_SALE_ENDS_AT` | 上线促销截止时间（ISO8601） |

---

## 许可证

| 项目 | 许可证 |
| --- | --- |
| VibeSkill（用户端） | MIT |
| VibeAdmin（后台） | 商业源代码授权协议（VibeAdmin Commercial Source License，非开源；详见 VibeAdmin/LICENSE 与 VibeAdmin/README.md） |
| 本仓库 | MIT（全文见根目录 LICENSE） |
