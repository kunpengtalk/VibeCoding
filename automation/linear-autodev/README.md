# linear-autodev · VibeSkill（新栈）

当前仓库 `/Users/jwangkun/Coding/VibeSkill` 的 Linear 无人值守开发套件，适配 **Python/FastAPI + Vue 3 monorepo**（顶层仓库 + `VibeSkill/`、`VibeAdmin/` 两个 submodule）。

- Linear 项目：`VibeSkill`（团队 `JWA`，workspace `jwangkun`）
- 技能定义：`.claude/skills/linear-autodev/SKILL.md`
- 运行状态目录：`~/.vibeskill-coding-autodev/`（`config.env`、`queue.json`、`logs/`、`briefings/`），**独立于旧仓库的 `~/.vibeskill-autodev/`**
- 定时触发：Orca Automation「VibeSkill 新栈 Linear 无人值守开发」（每小时 `0 * * * *`，Asia/Shanghai）
- 旧仓库 `~/Git/skills-marketplace` 的「VibeSkill Linear 无人值守开发」自动化已停用

## 文件

| 文件 | 作用 |
|---|---|
| `scripts/sync-queue.sh` / `scripts/sync_queue.py` | 一次性把项目全部 open issue 合并进 `queue.json`（按 JWA 编号升序） |
| `scripts/autodev-precheck.sh` | Orca 自动化预检：项目内是否有未关闭 issue |
| `scripts/verify.sh` | 当前仓库统一验证：`make check` + 后端离线单测 + 两前端 type-check/build；`--with-services` 额外启动 PG/Redis 跑后端 smoke/marketplace 测试 |
| `scripts/notify.sh` | 可选聚合云推（未配置凭据仅写日志） |
| `config.example.env` | 配置示例（实际配置放 `~/.vibeskill-coding-autodev/config.env`，不入库） |

## 手动操作

```bash
cd /Users/jwangkun/Coding/VibeSkill

# 同步队列
bash automation/linear-autodev/scripts/sync-queue.sh

# 本地验证（离线）
bash automation/linear-autodev/scripts/verify.sh

# 带 PG/Redis 的后端集成测试
bash automation/linear-autodev/scripts/verify.sh --with-services
```

## 注意

- 顶层仓库当前存在未提交的结构重整改动（对应 Linear `JWA-54`）；⚠️ 在提交前**不要**让自动化 stash/reset 这些改动，SKILL 已写明仅 `JWA-54` 可处理既有脏区。
- 新批次任务从 `JWA-54` 开始；`JWA-30~JWA-53` 属于旧 Node/Express 仓库，已不再处理。
