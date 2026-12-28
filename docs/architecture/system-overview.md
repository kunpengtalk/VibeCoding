# VibeSkill 系统架构

## 1. 总览

VibeSkill 是面向 AI Agent 的三业务线资产市场：

- **Agent Skills**：技能目录、交互式 mockup 预览、版本/文件、安装计数与购买解锁。
- **Website Templates**：网站模板目录、多屏预览、Personal / Commercial 许可证、ZIP 下载。
- **Data APIs**：数据产品目录、在线 Playground、API Key、credits 计费、用量审计与开放数据源适配。

系统由两个前后端工程组成：

- `VibeSkill/`：C 端用户产品（Vue 3 + FastAPI）
- `VibeAdmin/`：运营后台（Vue 3 + FastAPI）

两者共享同一 PostgreSQL 数据库和 Redis，共享 `vibe_common` ORM 模型。

## 2. 技术栈

| 层 | 技术 |
| --- | --- |
| 前端 | Vue 3.5 + TypeScript + Vite 6 + Tailwind CSS 4 + Pinia |
| 后端 | Python 3.13 + FastAPI + SQLAlchemy 2.0 + SQLModel |
| 数据库 | PostgreSQL 16（主数据） + Redis（缓存、限流、token 黑名单） |
| 文件存储 | MinIO / S3 兼容对象存储 |
| 支付 | VibePay 原生 API（MD5 签名、异步/同步回调、幂等入账） |

## 3. 数据模型（PostgreSQL）

市场相关表定义位于 `vibe_common/models/marketplace.py`：

| 表 | 说明 |
| --- | --- |
| `users` | C 端用户（与 VibeAdmin 共享） |
| `point_accounts` / `point_transactions` | 积分账户与流水，市场 credits 复用该体系 |
| `market_profiles` | 市场用户权益：计划、到期时间、已购技能/模板/数据、模板许可证 |
| `market_skills` | Agent Skills 目录（JSON 字段存储 tags/files/versions/star_history 等） |
| `market_templates` | 网站模板目录（license_tiers、screens、pages、files 等） |
| `market_data_products` | 数据产品目录（provider、endpoints、schema、sample_response 等） |
| `market_creators` | 创作者资料 |
| `market_sources` / `market_sync_logs` | 技能来源与同步日志 |
| `market_orders` | 市场订单（plan/lifetime/skill/template/data），含 VibePay 字段 |
| `market_api_keys` | 市场 API Key（SHA-256 哈希存储，仅创建时返回明文） |
| `market_data_usage` | 数据调用用量（credits、延迟、fallback、API Key 关联） |
| `market_settings` | 市场同步调度配置（GitHub token 仅服务端保存） |

## 4. 鉴权与安全

- 用户认证：JWT 双 token（access/refresh），`Authorization: Bearer`。
- 密码：bcrypt 哈希；兼容旧 SHA256 存量。
- API Key：`vsk_live_...` 前缀，服务端仅保存 SHA-256 哈希，可撤销。
- 订单与权益：所有订单/权益校验绑定当前登录用户 `user_id`，越权返回 404。
- 支付验签：VibePay 回调校验 MD5 签名、`param` 与金额，幂等处理重复回调。
- 供应商密钥：只从环境变量读取，不落库、不下发前端、不写日志。

## 5. 关键流程

### 5.1 注册与登录
`POST /api/v1/user/register` / `login` / `email-login` / `sms-login` 签发双 token；
首次进入市场时自动创建 `market_profiles` 并发放 Free 计划初始 100 credits。

### 5.2 市场结算
1. `POST /api/v1/market/billing/checkout`：服务端按目录价格/促销规则计价并创建待支付订单。
2. 本地模拟支付：`POST /api/v1/market/billing/orders/{id}/pay`。
3. VibePay：`POST /api/v1/market/billing/orders/{id}/vibepay` 获取收款二维码，异步回调
   `/api/v1/market/payments/vibepay/notify` 验签后结算。
4. 结算动作：
   - plan/lifetime：写入 `market_profiles.plan`、到期时间并加 credits；
   - skill：加入 `owned_skills`；
   - template：加入 `owned_templates` + `template_licenses`；
   - data：加入 `owned_data`。

### 5.3 数据调用
- 免费试调用：`POST /api/v1/market/data-products/{id}/try`（不扣 credits，返回快照/实时结果）。
- 正式调用：`POST /api/v1/market/data-products/{id}/query`，支持会话 Token 或 API Key；
  校验权益、credits 余额，按 `credits_per_call` 扣费，记录用量。
- 上游失败时自动回退内置快照并标记 `fallback: true`。

### 5.4 模板下载
`GET /api/v1/market/templates/{id}/download?license=personal|commercial`
校验免费或已购许可证/有效付费计划（Personal 随方案赠送），生成 ZIP（README、LICENSE、
template.json 与起始页面）。

## 6. 前端结构（VibeSkill/vibe-base-web）

路由表见 `VibeSkill/vibe-base-web/src/router/index.ts`，共 19 条（含 404 与兜底重定向）：

- `/`：落地页（`Home.vue`）
- `/marketplace`、`/skills/:id`：Agent Skills 市场与详情
- `/templates`、`/templates/:id`：网站模板市场与详情
- `/data`、`/data/:id`：Data APIs 市场与详情 / Playground
- `/pricing`、`/creators`、`/api-docs`：定价、创作者、API 文档
- `/account`：账户（概览、权益、订单、API Key、用量、偏好）
- `/login`、`/signup`、`/forgot-password`：登录 / 注册 / 重置密码
- `/about`、`/terms`、`/privacy`：关于 / 服务条款 / 隐私政策（当前为 `Placeholder.vue` 占位视图）
- `/404`：页面未找到；未匹配路径 `/:pathMatch(.*)*` 重定向至 `/404`

旧路由 `/sources`、`/editor`、`/dashboard`、`/settings`、`/app/console/*`、`/auth/*` 已下线：账户能力收敛到 `/account`，认证入口为 `/login`、`/signup`、`/forgot-password`，API 文档为 `/api-docs`。

## 7. 运营后台（VibeAdmin）

- 通过 `require_permission(PERM_MARKETPLACE_MANAGE)` 保护市场管理接口。
- 新增接口前缀 `/api/v1/marketplace/*`：技能、模板、数据产品、订单、来源、设置、用户画像列表。
- 管理后台新增「市场运营」菜单，统一查看市场内容与订单。
