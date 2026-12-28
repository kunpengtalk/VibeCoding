# Repository Guidelines

## Project Structure & Module Organization

This repository is a multi-product workspace. Keep changes scoped to the relevant subproject.

- `README.md`: overall architecture and launch matrix.
- `VibeSkill/`: user-facing AI product.
  - `VibeSkill/vibe-base/`: backend APIs, models, schemas.
  - `VibeSkill/vibe-base-web/`: Vue user web app.
- `VibeAdmin/`: operations backend; see `VibeAdmin/README.md`.
  - `VibeAdmin/vibe-admin-web/`: admin frontend.
  - `VibeAdmin/vibe-admin/`: FastAPI backend.
- `docs/`: shared architecture and deployment docs.
- `deploy/`: production Docker / Nginx deployment configs.

## Build, Test, and Development Commands

统一验证入口位于顶层仓库根目录（`scripts/verify.sh`，默认离线模式无需中间件）：

```bash
# 顶层仓库根目录
make verify                              # = bash scripts/verify.sh
make verify-offline                      # = bash scripts/verify.sh --offline
make verify-services                     # = bash scripts/verify.sh --with-services
bash scripts/verify.sh --offline         # 离线必需检查：vibe_common 同步、后端离线单测、前端 type-check/build
bash scripts/verify.sh --with-services   # 额外启动 PostgreSQL(5433) + Redis(6379) 并运行后端集成/冒烟测试
bash scripts/verify.sh --help            # 查看参数与环境变量（VERIFY_SKIP_FRONTEND=1 / REPO=...）
```

各子项目命令：

```bash
# VibeSkill backend（Python 3.13，.venv 位于 VibeSkill/vibe-base/.venv）
cd VibeSkill/vibe-base
python main.py                                  # http://localhost:8081
.venv/bin/python tests/test_user_info_safe.py   # 离线单测（无 DB）
.venv/bin/python tests/test_llm_provider.py     # 离线单测（无 DB）
.venv/bin/python tests/smoke_test.py            # 冒烟测试（需 PG/Redis）

# VibeSkill web frontend（npm）
cd VibeSkill/vibe-base-web
npm install
npm run dev           # http://localhost:5175
npm run build:prod    # Vite production build
npm run type-check    # vue-tsc
npm run format        # Prettier

# Admin backend（Python 3.12，.venv 位于 VibeAdmin/vibe-admin/.venv）
cd VibeAdmin/vibe-admin
python run_server.py
.venv/bin/python tests/test_llm_providers.py    # 离线单测（无 DB）

# Admin frontend（pnpm；无 pnpm 时用 corepack pnpm）
cd VibeAdmin/vibe-admin-web
corepack enable && pnpm install
pnpm dev              # http://localhost:5173
pnpm build            # vue-tsc + Vite production build
pnpm lint             # ESLint checks
```

## Coding Style & Naming Conventions

- Frontend: TypeScript first; Vue components use `<script setup>` and Composition API.
- Naming: PascalCase for components, camelCase for variables/functions, kebab-case for file-based route directories.
- CSS/Styles: Tailwind utility classes first; keep local styles minimal.
- Admin frontend: 2-space indentation and `@antfu/eslint-config` rules.
- Backend: follow FastAPI + SQLModel patterns; keep response envelope consistent (`resp_200/404/500`).

## Testing Guidelines

- 统一验证入口（顶层仓库根目录）：`make verify` 或 `bash scripts/verify.sh --offline`（默认离线，无需 PostgreSQL/Redis）。
- 需要 PostgreSQL(5433) + Redis(6379) 的后端集成/冒烟测试：`bash scripts/verify.sh --with-services`（脚本会通过 `docker compose -f docker-compose.middleware.yml up -d postgres redis` 启动中间件并等待端口就绪）。
- `VibeSkill/vibe-base/tests/*.py`：FastAPI 冒烟 / 离线单元测试；离线单测直接 `.venv/bin/python tests/<name>.py`（后端虚拟环境在 `VibeSkill/vibe-base/.venv`，缺少时 verify 脚本会明确提示并 FAIL）。
- `VibeAdmin/vibe-admin/tests/*.py`：管理后台离线单元测试；使用 `VibeAdmin/vibe-admin/.venv/bin/python tests/test_llm_providers.py`（`.venv/bin/pytest` 的 shebang 可能损坏，请用 `.venv/bin/python -m pytest` 或直接运行测试文件）。
- 前端类型检查：`VibeSkill/vibe-base-web` 下 `npm run type-check`；构建：`npm run build:prod`；管理后台前端：`VibeAdmin/vibe-admin-web` 下 `pnpm build`（无 pnpm 时 `corepack pnpm build`）。

Name tests with `<subject>.test.ts` or `<subject>_test.py`. Run tests from the subproject that owns the code.

## Commit & Pull Request Guidelines

- Use Conventional Commits: `feat:`, `fix:`, `docs:`, `refactor:`, `chore:`, `test:`.
- Keep PRs small and subproject-scoped.
- Include a clear description, affected paths, how to validate, and linked issues when available.

## Security & Configuration Tips

- Do not commit `.env` files; copy `.env.example` where needed.
- The shared database is PostgreSQL; start middleware before dependent backends.
- Avoid changing schema or secrets without updating corresponding backend docs/tests.
