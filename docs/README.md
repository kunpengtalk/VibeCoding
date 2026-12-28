# VibeSkill 文档中心

| 文档 | 说明 |
| --- | --- |
| [architecture/system-overview.md](architecture/system-overview.md) | 系统架构、三业务线、数据模型与鉴权/支付流程 |
| [guides/getting-started.md](guides/getting-started.md) | 本地快速开始与常见问题 |
| [guides/deployment.md](guides/deployment.md) | Docker / 生产部署与端口说明 |

## 项目入口

- 用户端（VibeSkill）：`VibeSkill/vibe-base`（FastAPI）+ `VibeSkill/vibe-base-web`（Vue 3）
- 运营后台（VibeAdmin）：`VibeAdmin/vibe-admin`（FastAPI）+ `VibeAdmin/vibe-admin-web`（Vue 3）
- 本地启动：见仓库根目录 `STARTUP.md`
- 总体说明：见仓库根目录 `README.md`
