---
name: linear-autodev
description: 从 Linear 自动领取项目 VibeSkill 下未完成任务/Bug 的完整开发闭环，由 Orca Automation 每小时触发。适用于当前 Python/FastAPI + Vue 3 monorepo（/Users/jwangkun/Coding/VibeSkill）。每轮先把全部未完成任务一次性同步到本地 queue.json，再按顺序逐条实现；验证/构建/测试驱动闭环；需求不明回退创建人；完成后回写 Linear 状态与评论。
---

# Linear 自动开发 · linear-autodev（VibeSkill 新栈版）

> 本目录是 `/Users/jwangkun/Coding/VibeSkill`（VibeSkill + VibeAdmin monorepo）的自动开发流程。
> 旧仓库 `/Users/jwangkun/Git/skills-marketplace`（Node/Express）的自动化已停用，**不要**再修改旧仓库。

## 1. 职责与数据流

每小时由 Orca Automation 启动一次：

```
每轮开始：抓取 Linear 项目 VibeSkill 全部未完成条目
  → 一次性全量同步进本地任务队列 ~/.vibeskill-coding-autodev/queue.json
  → 轮内循环：取队首 queued 一条 → 认领（assignee + In Progress + 认领评论）
  → 按任务描述实现（主代理只编排，重活派子代理）
  → 验证（automation/linear-autodev/scripts/verify.sh）→ 失败修复循环
  → 特性分支提交 → 合并 main（子模块内先提交，再更新顶层子模块指针）
  → 回写 Linear 状态（In Review）+ 完成评论
  → 立即取下一条 queued 继续；直到队列无可处理条目或达到本轮上限
```

- 队列是全量本地 todo list，阶段 0/2 必须一次性同步全部 open issue。
- 多任务**串行**，绝不并行改多个任务。
- 单条失败按第 8 节处置后记录队列，不阻塞同一轮下一条。
- 需求不明**退回创建人**并在 Linear 评论说明缺什么，回复前不继续实现。

## 2. 固定配置

- 仓库根：`/Users/jwangkun/Coding/VibeSkill`（顶层仓库，包含两个 git submodule：`VibeSkill/`、`VibeAdmin/`）
- 默认分支：`main`
- Linear 接入：`orca linear`（Orca CLI）
  - Workspace：`jwangkun`；Team：`JWA`；Project：`VibeSkill`
  - 状态：`Backlog` / `Todo` / `In Progress` / `In Review` / `Done` / `Canceled` / `Duplicate`
  - 本自动化负责的新批次从 `JWA-54` 起（`JWA-30`~`JWA-53` 是旧仓库历史任务，已完成/In Review，不要改动它们）
- 本技能文件：`/Users/jwangkun/Coding/VibeSkill/.claude/skills/linear-autodev/SKILL.md`
- 定时触发：Orca Automation「VibeSkill 新栈 Linear 无人值守开发」（`0 * * * *`，Asia/Shanghai）
- 运行套件：`/Users/jwangkun/Coding/VibeSkill/automation/linear-autodev/`
- 运行状态目录：`~/.vibeskill-coding-autodev/`（独立于旧仓库的 `~/.vibeskill-autodev/`）
  - 配置：`config.env`；队列：`queue.json`；日志：`logs/`；简报：`briefings/`
- 分支策略：每条 issue 一个 `feature/<issue-key>-<slug>` 分支（在受影响的仓库内），提交后合并回该仓库 `main`；顶层仓库变更直接走 `main`（或同规则分支）
- 验证命令：`bash automation/linear-autodev/scripts/verify.sh`（默认离线基线）
  - 需要跑后端 Database 冒烟时：`bash automation/linear-autodev/scripts/verify.sh --with-services`
- 完成后的 Linear 状态：`In Review`（`AUTODEV_FINAL_STATE`）

## 3. 多任务队列

队列文件 `$HOME/.vibeskill-coding-autodev/queue.json`：

```json
{
  "workspace": "jwangkun",
  "team": "JWA",
  "project": "VibeSkill",
  "queue": [
    {
      "issue_id": "JWA-54",
      "linear_uuid": "...",
      "title": "...",
      "status": "queued|implementing|building|verifying|in_review|done|failed|waiting_confirmation|waiting_clarification",
      "branch": "feature/JWA-54-...",
      "started_at": null,
      "finished_at": null,
      "result": null,
      "error": null,
      "asked_to": null,
      "asked_at": null,
      "asked_count": 0,
      "question": null,
      "commit": null,
      "verification": null
    }
  ]
}
```

- **入队（全量下载）**：每轮运行 `bash automation/linear-autodev/scripts/sync-queue.sh`（调用 `orca linear list --team JWA --filter open --limit 200 --json`，只保留 `project.name == "VibeSkill"` 且未关闭的条目；按 issue 编号升序）。
- **可领取条件**：Linear 状态为 `Backlog` 或 `Todo`（`state.type` 为 `backlog`/`unstarted`），且 queue 中状态为 `queued` 或可恢复的中间态。
  - `In Progress` 且不在 queue 中 → 视为他人已认领，跳过；
  - `In Review`/`Done`/`Canceled`/`Duplicate` 不作为新待办领取。
- **出队**：一次只处理队首一条，终态后在同一轮继续取下一条 `queued`。
- **人工反馈回流**：`in_review`/`failed` 条目，如 Linear 有晚于 `finished_at` 的新人工评论且状态不是 Done/Canceled，下一轮置回 `queued`。
- **断点恢复**：中间态条目下一轮优先恢复，保留 `branch`/`commit`/`verification`。

## 4. 主代理协议（优先级最高）

1. 主代理只做编排与监控，**不在主上下文里写实现代码**；重活派 `general-purpose` 子代理（如工具支持），简报必须自包含：仓库、分支、issue 完整描述、验收标准、验证命令、禁止事项（不得 commit/push/操作 Linear/改 queue.json）。
2. 需要用户拍板：Linear 评论 +（可选）`scripts/notify.sh`，queue 置 `waiting_confirmation` 停下等待；未答复不重复打扰。
3. 子代理汇报 → 主代理轻量核验（diff、验证输出、日志）→ 决定下一步。
4. **诚实汇报**：只有实测验证通过才能说完成/流转状态；失败、跳过、阻塞如实写。
5. **认领即评论**：动代码前必须先 `assignee set --me` + 状态 `In Progress` + 评论说明开发思路/验收口径/计划；完成后评论写实际改动/验证证据/遗留风险。
6. **超时治理**：单个任务实现 ≤ 30–40 分钟；无实质推进（无新提交/日志无增长）→ 查根因/换路径/重新派子代理。
7. **多子代理冲突**：共享工作区串行调度；只有主代理改 queue.json。

## 5. 验证闭环（当前仓库）

完成标准 = **离线验证 + 受影响范围验证 + 变更自检**：

```bash
cd /Users/jwangkun/Coding/VibeSkill
bash automation/linear-autodev/scripts/verify.sh
```

脚本按序执行并输出 PASS/FAIL/SKIP 摘要：

1. `bash scripts/check_vibe_common_sync.sh`（两份 `vibe_common` 一致性）
2. VibeSkill 后端离线单测：`VibeSkill/vibe-base/.venv/bin/python tests/test_user_info_safe.py`、`tests/test_llm_provider.py`
3. VibeAdmin 后端离线单测：`VibeAdmin/vibe-admin/.venv/bin/python tests/test_llm_providers.py`
4. VibeSkill 前端：`npm run type-check` + `npm run build:prod`
5. VibeAdmin 前端：`pnpm build`

若任务涉及后端数据库逻辑（smoke / marketplace 接口）：

```bash
bash automation/linear-autodev/scripts/verify.sh --with-services
# 等价于先 docker compose -f docker-compose.middleware.yml up -d postgres redis，
# 再跑 VibeSkill/vibe-base/tests/{smoke_test.py,test_marketplace_round2.py,test_marketplace_security.py}
```

- 失败修复循环 ≤ 3 次；仍失败则如实记录并评论，状态回落 `Todo`。
- 前端/接口改动尽量补充对应单元测试或真实本地冒烟，不能只靠编译通过。
- `make check` 必须保持通过（禁止只改一份 `vibe_common`）。

### 提交与子模块规则

- 顶层仓库：`/Users/jwangkun/Coding/VibeSkill`（远端 `PeakCode-AI/VibeCoding.git`）。
- 子模块：`VibeSkill/`（远端 `PeakCode-AI/VibeBase.git`）、`VibeAdmin/`（远端 `PeakCode-AI/VibeAdmin.git`）。
- 修改子模块代码时：先在子模块内提交（`git -C VibeSkill ...` / `git -C VibeAdmin ...`），再在顶层 `git add VibeSkill`（或 `VibeAdmin`）并提交指针更新，message 带 `Refs: JWA-XX`。
- 合并回 `main`：`git switch main && git merge --ff-only <branch>`（冲突则 rebase 后再 ff）；`git push` 失败（无权限/网络）记录在评论与队列中，不阻塞本地合并与闭环；禁止 force push / `git reset --hard`。
- 绝不提交 `.env`、真实密钥、个人 token。

## 6. 通知协议

| 场景 | Linear 动作/评论 |
|---|---|
| 开始处理 | assignee=me + 状态 `In Progress` + 认领评论（开发思路/验收口径/计划） |
| 需用户确认 | 评论说明摘要/影响/方案/请回复；queue `waiting_confirmation` |
| 需求不明回退创建人 | 指回创建人 + 状态 `Todo` + 澄清评论；queue `waiting_clarification` |
| 条目失败 | 评论失败原因/证据/已做处置；状态回落 `Todo`；queue `failed` |
| 完成待验收 | 状态 `In Review` + 完成评论（实际改动/commit/验证证据/遗留风险）；queue `in_review` |
| 无待办 | 不发通知，静默写日志 |

## 7. 工作流

### 阶段 0：现场恢复
读取 `queue.json`：非终态条目优先恢复；`waiting_confirmation` 未答复 → 静默结束；`waiting_clarification`/`in_review`/`failed` 检查 Linear 是否有晚于 `finished_at`/`asked_at` 的新评论，有则置回 `queued`。本轮结尾不得把条目留在中间态而无下一步。

### 阶段 1：现场检查（重要）
```bash
cd /Users/jwangkun/Coding/VibeSkill
git status --porcelain
git -C VibeSkill status --porcelain
git -C VibeAdmin status --porcelain
```
- **当前顶层仓库存在尚未提交的结构重整（这是任务 JWA-54 的内容）**：若 `git status` 非空，**绝不允许 stash / reset / checkout / discard / 覆盖任何已有改动**。
  - 只有当队首待处理条目是 `JWA-54`（顶层 monorepo 结构重整收尾）时才继续：保留全部既有改动并按该任务要求完成清理与提交。
  - 若队首不是 `JWA-54` 且工作区仍脏 → 在日志中记录原因，本轮停止，不要修改代码。
- 若工作区干净：`git fetch origin --prune && git pull --ff-only origin main`（失败则记录，不阻塞）。
- 子模块工作区脏（36 个文件，对应 `JWA-56`）同样禁止丢弃；按 JWA-56 任务处理。

### 阶段 2：一次性同步全部未完成任务
```bash
orca linear team list --workspace all --json
bash automation/linear-autodev/scripts/sync-queue.sh
```
全空 → 静默结束。选中某条准备认领时才读取完整详情：
```bash
orca linear issue <ISSUE_ID> --comments --full --json
```

### 阶段 3：认领队首
```bash
orca linear assignee set <ISSUE_ID> --me --json
orca linear status set <ISSUE_ID> --to "In Progress" --json
orca linear comment add <ISSUE_ID> --body "已认领：<标题>。开发思路：<拟改模块/文件 + 验收口径 + 计划步骤>。完成后回写状态与完成评论。" --json
```
写入 queue：`status = "implementing"`，记录 `started_at`、`branch`。

### 阶段 3.1：需求判读
若描述缺少实现必需信息（验收标准、影响模块、数据口径等），不要猜：读取 `result.issue.creator`，将 assignee 指回创建人、状态回落 `Todo`，评论说明缺什么；queue 置 `waiting_clarification`，同一问题最多回退 2 次。

### 阶段 4：实现
- 按 issue 描述的实现要求与验收标准执行；尽量缩小改动范围，沿用现有代码风格。
- 子代理只实现并汇报（文件清单、diff 摘要、验证结果、未决问题），不 commit/push/改 Linear/改 queue.json。

### 阶段 5：验证
执行 `bash automation/linear-autodev/scripts/verify.sh`（必要时 `--with-services`）；失败修复循环 ≤ 3 次。前端/接口类改动必须实际启动/构建验证。

### 阶段 6：提交与合并
```bash
git switch -c feature/<ISSUE_KEY>-<slug>
git add <相关文件> && git commit -m "feat(<scope>): <中文标题>

Refs: <ISSUE_KEY>"
git switch main && git merge --ff-only feature/<ISSUE_KEY>-<slug>
git push origin main || true
```
子模块改动：同上在子模块内执行，再在顶层 `git add <submodule>` 并提交；顶层自己的改动（docs/deploy/scripts/automation）在顶层提交。禁止 force push。

### 阶段 7：回写 Linear
```bash
orca linear status set <ISSUE_ID> --to "In Review" --json
orca linear comment add <ISSUE_ID> --body-file /tmp/<ISSUE_KEY>-done.md --json
```
完成评论必须包含：实际改动（文件/模块）、验证证据（verify 输出摘要/命令结果）、commit 号、遗留风险/说明。更新 `queue.json` 为 `in_review`，写 `~/.vibeskill-coding-autodev/logs/run_<日期>.log`。

### 阶段 8：继续下一条
回到阶段 3，直到队列无可处理条目或达到 `AUTODEV_MAX_ITEMS_PER_RUN`。

## 8. 异常处置速查

| # | 场景 | 处置 |
|---|---|---|
| 1 | Linear 未连接/401 | 提示在 Orca Settings → Integrations → Linear 连接（或 `orca linear connect`），结束本轮 |
| 2 | verify 失败 | 修复 → 重验，循环 ≤ 3；仍失败记录证据并评论 |
| 3 | 依赖安装失败 | 检查网络/registry，记录日志；不把未构建说成通过 |
| 4 | 端口占用 | 冒烟使用临时端口/配置，不复用固定端口 |
| 5 | 需求不明确 | 回退创建人 + 评论 + `waiting_clarification` |
| 6 | 工作区有非本任务未提交改动 | **禁止 stash/reset/discard**；仅 JWA-54/JWA-56 可处理既有脏区，否则跳过并记录 |
| 7 | 子代理失败/卡死 | 断点写 queue → 派新子代理或主代理轻量接管 |
| 8 | 推送被拒/无权限 | 记录说明，保留本地合并；不 force push |
| 9 | 无待办 | 静默结束，不发通知 |

## 9. 命令速查

```bash
# ---- Orca Linear ----
orca linear team list --workspace all --json
orca linear list --team JWA --filter open --limit 200 --json
orca linear issue <ISSUE_ID> --comments --full --json
orca linear assignee set <ISSUE_ID> --me --json
orca linear status set <ISSUE_ID> --to "In Progress" --json
orca linear status set <ISSUE_ID> --to "In Review" --json
orca linear comment add <ISSUE_ID> --body "..." --json
orca linear comment add <ISSUE_ID> --body-file <file> --json

# ---- 验证 ----
cd /Users/jwangkun/Coding/VibeSkill
bash automation/linear-autodev/scripts/verify.sh
bash automation/linear-autodev/scripts/verify.sh --with-services

# ---- Git（顶层 + 子模块）----
git status --porcelain && git -C VibeSkill status --porcelain && git -C VibeAdmin status --porcelain
git switch -c feature/<ISSUE_KEY>-<slug>
git switch main && git merge --ff-only feature/<ISSUE_KEY>-<slug>
git -C VibeSkill switch main && git -C VibeSkill merge --ff-only feature/<ISSUE_KEY>-<slug>
```

## 10. 项目速查

- 定位：面向 AI Agent 的三业务线资产市场（Agent Skills / Website Templates / Data APIs）+ 运营后台。
- 用户端：`VibeSkill/vibe-base`（Python 3.13 + FastAPI + SQLModel + PostgreSQL/Redis，:8081）+ `VibeSkill/vibe-base-web`（Vue 3 + TypeScript + Vite 6 + Tailwind 4 + Pinia，:5175）。
- 管理端：`VibeAdmin/vibe-admin`（FastAPI，:8080）+ `VibeAdmin/vibe-admin-web`（Vue 3 + shadcn-vue / TanStack Query + Pinia，:5173）。
- 共享：同一 PostgreSQL 库 `vibe`（本地 5433）+ Redis(6379)；`vibe_common` 双份 vendored，由 `make check` 校验一致。
- 购物/支付：`market_*` 系列表；VibePay 免签支付 + 回调验签 + 幂等入账；生产模拟支付熔断。
- 当前已知基线（2026-12-28）：`make check` 通过；两前端 type-check/build 通过；`tests/test_user_info_safe.py`、`test_llm_provider.py`、VibeAdmin `test_llm_providers.py` 离线单测通过。
- 文档：根 `README.md` / `STARTUP.md` / `AGENTS.md` / `docs/architecture/system-overview.md`（注意其中部分路由/许可证描述待 JWA-55 修复）。

## 11. 安全红线

- Linear/Orca、聚合云推、SMTP/SMS、VibePay 密钥只通过环境变量或运行用户私有配置注入，不写入代码、文档、日志、comment。
- 不 force push、不 `git reset --hard`、不 stash/丢弃用户改动、不删他人提交/文件。
- 不抓取未授权站点、不接入未授权真实扣款渠道；数据产品保留 provider/sourceUrl/license/attribution。
- 需求重大不明/破坏性/外向性操作（删库、向外部系统写数据、提 PR 到他人仓库等）→ 先在 Linear 评论并向用户确认。
