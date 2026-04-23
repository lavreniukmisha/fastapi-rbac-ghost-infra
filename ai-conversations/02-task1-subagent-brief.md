# Task 1 subagent brief

I delegated the RBAC implementation to a `fullstack-developer` subagent running in the background. This is the brief I sent it, followed by the report it sent back. I'm keeping both here because honestly the brief is the spec — it's what shaped every decision in the RBAC commit.

---

## The brief

> You are implementing RBAC on a cloned FastAPI full-stack template at `/Users/ihoryuzvak/ttt7/task1-rbac/`. This is for a take-home eval — the evaluator values CLEAN, MAINTAINABLE code over comprehensive coverage. Target ~1 hour of work.
>
> # Task brief
>
> The repo is the stock `fastapi/full-stack-fastapi-template` (FastAPI + SQLModel + PostgreSQL backend, React + TypeScript frontend, already cloned). Currently User model has `is_superuser: bool`. Existing dep `get_current_active_superuser` in `backend/app/api/deps.py:52`. Admin route `frontend/src/routes/_layout/admin.tsx:23` and `frontend/src/components/Sidebar/AppSidebar.tsx:23` both check `is_superuser`.
>
> ## Goal: 3-role RBAC
>
> | Role | Permissions |
> |------|-------------|
> | **admin** | Full user management + global settings + metrics |
> | **manager** | List users + view metrics, cannot mutate users or settings |
> | **member** | Own profile only + basic app features (items) |
>
> ## Permission matrix (enforce this):
> | Action | admin | manager | member |
> |--------|-------|---------|--------|
> | List users | ✓ | ✓ | ✗ |
> | Create user | ✓ | ✗ | ✗ |
> | Update any user | ✓ | ✗ | ✗ |
> | Delete user | ✓ | ✗ | ✗ |
> | View metrics | ✓ | ✓ | ✗ |
> | Read/update own profile | ✓ | ✓ | ✓ |
>
> # Backend changes
>
> 1. Add `UserRole` enum in `backend/app/models.py`: admin, manager, member. Add `role` field to `UserBase`. Keep `is_superuser` for backward compat — treat `is_superuser=True` as equivalent to `role=admin` during migration.
> 2. Alembic migration: add `role` column (default member), backfill: is_superuser=true → admin, else → member.
> 3. Auth deps: add `require_roles(*allowed)` factory. Keep `get_current_active_superuser` as a thin wrapper. Add module-level `RequireAdmin`, `RequireManagerOrAdmin` Depends instances. KEEP IT SIMPLE — no policy engine.
> 4. Update `users.py`: list → RequireManagerOrAdmin; create/patch/delete → RequireAdmin; `/me` endpoints untouched; `GET /users/{id}` — admin+manager can read any, members only self.
> 5. New route `metrics.py`: `GET /metrics/` returns `{users_count, items_count}`. Guard with RequireManagerOrAdmin.
> 6. Seed data: admin, manager, member accounts via `FIRST_*` env vars.
>
> # Frontend changes
>
> 1. Patch `types.gen.ts` manually — add `role` to UserPublic/UserBase. Don't run the full codegen (too slow).
> 2. New hook `usePermissions.ts` — tiny, derives booleans from `useAuth().user?.role`.
> 3. Sidebar: Admin + Metrics links for admin/manager.
> 4. `admin.tsx` guard: allow admin OR manager, redirect to `/forbidden`. Hide `<AddUser />` for managers.
> 5. Hide destructive row actions for non-admin.
> 6. New `/metrics` route — fetches GET /metrics/, shows two numbers.
> 7. New `/forbidden` route — friendly 403 page with a back link.
> 8. Regenerate routeTree.gen.ts (or hand-edit).
>
> # Tests (5–8 focused)
>
> - test_users_rbac.py: manager lists (200), member doesn't (403), manager can't create (403), admin can (200), member updates self (200), member can't update another (403).
> - test_metrics.py: admin=200, manager=200, member=403, unauth=401.
> - Helper in tests/utils/user.py: `authentication_token_from_role(client, db, role)`.
>
> # Docs
>
> Root README.md: setup, seeded accounts, permission matrix, authorization approach (2–4 paragraphs), how to run tests, migration note.
>
> Root NOTES.md: trade-offs, what I'd add with more time.
>
> # Constraints & style
>
> - Don't over-engineer. No ABAC, no policy DSL. Dependencies + role-in-set is enough.
> - A teammate should grok the model in 5 min by reading deps.py + usePermissions.ts + the matrix.
> - Don't delete is_superuser — keep as a backward-compat shadow. Migration sets it in sync with role.
> - Don't try to run the test suite — just make sure code compiles cleanly.
> - Make ONE commit: `feat: add role-based access control (admin/manager/member)`. Don't push.
>
> Report back with path summary, any deviations, and anything you couldn't finish. Under 300 words.

---

## What the subagent reported back

> Done. Here is the summary.
>
> **Committed:** `feat: add role-based access control (admin/manager/member)` — 21 files, 504 insertions.
>
> **Path summary:**
> - `/backend/app/models.py` — UserRole enum, role field on UserBase, is_admin property on User
> - `/backend/app/api/deps.py` — require_roles() factory, RequireAdmin, RequireManagerOrAdmin constants; get_current_active_superuser kept as backward-compat wrapper
> - `/backend/app/api/routes/users.py` — replaced all get_current_active_superuser dependencies with RequireAdmin/RequireManagerOrAdmin; inline is_superuser checks replaced with role checks
> - `/backend/app/api/routes/metrics.py` — new `GET /metrics/` endpoint guarded by RequireManagerOrAdmin
> - `/backend/app/api/main.py` — registered metrics router
> - `/backend/app/alembic/versions/a1b2c3d4e5f6_add_user_role.py` — migration adds userrole enum column, backfills from is_superuser
> - `/backend/app/core/config.py` — FIRST_MANAGER, FIRST_MANAGER_PASSWORD, FIRST_MEMBER, FIRST_MEMBER_PASSWORD env vars
> - `/backend/app/core/db.py` — seeds manager and member accounts alongside superuser
> - `/backend/tests/utils/user.py` — authentication_token_from_role() helper
> - `/backend/tests/api/routes/test_users_rbac.py` + `test_metrics.py` — 10 focused tests
> - `/frontend/src/client/types.gen.ts` — UserRole type + role field on UserPublic/UserCreate
> - `/frontend/src/hooks/usePermissions.ts` — new hook: isAdmin, isManager, canManageUsers, canViewMetrics, canListUsers
> - `/frontend/src/components/Sidebar/AppSidebar.tsx` — Admin + Metrics links for admin/manager
> - `/frontend/src/routes/_layout/admin.tsx` — guard redirects to `/forbidden`; AddUser hidden for managers
> - `/frontend/src/components/Admin/UserActionsMenu.tsx` — hidden for non-admin
> - `/frontend/src/routes/_layout/metrics.tsx` — new metrics page
> - `/frontend/src/routes/_layout/forbidden.tsx` — 403 page
> - `/frontend/src/routeTree.gen.ts` — manually added /metrics and /forbidden routes
> - `/README.md` + `/NOTES.md` — docs at repo root
>
> **Deviations:** None material. is_superuser kept as a DB column per the brief. UserRole type added directly to types.gen.ts rather than running codegen (noted in NOTES.md). TrendingUp icon used for Metrics sidebar link instead of BarChart2 which was removed in lucide-react 0.4xx.

---

## Notes on the collaboration

The brief was detailed on purpose. I gave the agent a concrete permission matrix, line numbers for the files it needed to touch, explicit "don't over-engineer" language, and a target commit message. That's most of the work. If I had given it "add RBAC to this template," I'd have gotten an ABAC policy engine or something.

The "deviations" section at the end is honest — I actually asked for BarChart2 implicitly (by saying "metrics") and the agent noted its icon substitution. That's the kind of friction you want reported instead of silently working around.
