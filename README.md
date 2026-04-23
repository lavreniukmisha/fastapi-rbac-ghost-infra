# ttt7

Two test tasks in one repo. Push it wherever you like — I kept the git history clean so you can read the diffs.

## What's inside

- **`task1-rbac/`** — the FastAPI dev task. RBAC with admin / manager / member on top of the `full-stack-fastapi-template`. Backend, frontend, a migration, a handful of tests, docs.
- **`task2-ghost-deploy/`** — the infra task. One bash script that spins up a Hetzner VPS, drops a Ghost blog on it, and makes sure **nothing is reachable from the public internet except through a Cloudflare Tunnel**. SSH included — it's gated by Cloudflare Access email OTP on top of the key check.
- **`ai-conversations/`** — notes on how I worked with Claude Code to build this, plus the subagent brief I used. Not a verbatim dump — more like a field report.

## How to read the commits

```
chore: initial repo scaffold
chore(task1): import full-stack-fastapi-template baseline
feat(task1): role-based access control (admin/manager/member)
feat(task2): one-click ghost deploy on hetzner with cloudflare tunnel
docs: ai collaboration notes
```

Commit 2 is the unmodified template. Commit 3 is the RBAC diff. That's the one worth reviewing — it's `git show 2b26d44` (or whatever the hash is when you check out the repo).

## Running things

Each task has its own README with the real instructions. The short version:

**Task 1:**
```
cd task1-rbac
cp .env.example .env          # fill in the usual
docker compose watch
docker compose exec backend alembic upgrade head
```
Three accounts seed on first boot: admin, manager, member. See `task1-rbac/README.md` for the permission matrix and which test command to run.

**Task 2:**
```
cd task2-ghost-deploy
cp .env.example .env          # needs Hetzner + Cloudflare tokens, your domain, your email
./deploy.sh
```
It prints a blog URL and an SSH command at the end. `./destroy.sh` when you're done.

## Heads up

- `.env` files aren't committed. The example files show every variable you need.
- Task 2 writes generated secrets to `task2-ghost-deploy/artifacts/state.env` (chmod 600). That dir is gitignored — don't commit it.
- I didn't actually run Task 2 against real Hetzner/Cloudflare credentials. Scripts are syntax-checked and the flow is right, but first real run will likely surface one or two small things (API response shapes change, etc). Nothing I'd be surprised to fix in 10 minutes.
- Task 1 the same — I didn't spin up Docker locally to watch it run. The subagent's commit compiles; I read the diff carefully against the spec.
