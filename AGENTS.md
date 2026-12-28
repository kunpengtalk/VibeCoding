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

Use the commands inside each subproject; they are not run from repo root.

```bash
# VibeSkill backend
cd VibeSkill/vibe-base
python main.py        # http://localhost:8081
.venv/bin/python tests/smoke_test.py

# VibeSkill web frontend
cd VibeSkill/vibe-base-web
npm install
npm run dev           # http://localhost:5175
npm run build:prod    # Vite production build
npm run type-check    # vue-tsc
npm run format        # Prettier

# Admin backend
cd VibeAdmin/vibe-admin
python run_server.py

# Admin frontend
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

- `VibeSkill/vibe-base/tests/*.py`: FastAPI smoke / unit tests.
- `VibeAdmin/vibe-admin/tests/*`: admin endpoint tests.
- Frontend: use `npm run type-check` for type safety.

Name tests with `<subject>.test.ts` or `<subject>_test.py`. Run tests from the subproject that owns the code.

## Commit & Pull Request Guidelines

- Use Conventional Commits: `feat:`, `fix:`, `docs:`, `refactor:`, `chore:`, `test:`.
- Keep PRs small and subproject-scoped.
- Include a clear description, affected paths, how to validate, and linked issues when available.

## Security & Configuration Tips

- Do not commit `.env` files; copy `.env.example` where needed.
- The shared database is PostgreSQL; start middleware before dependent backends.
- Avoid changing schema or secrets without updating corresponding backend docs/tests.
