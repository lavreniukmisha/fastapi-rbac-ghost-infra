# ttt7

Two take-home tasks in one repo.

- `task1-rbac/` — FastAPI dev task. Role-based access control (admin / manager / member) added to the `full-stack-fastapi-template`.
- `task2-ghost-deploy/` — infra task. One-click bash deploy of Ghost on a Hetzner VPS with no public ports; all traffic (blog + SSH) goes through a single Cloudflare Tunnel. SSH is additionally gated by Cloudflare Access email OTP.
- `ai-conversations/` — chat logs with Claude Code during the work.

## Git history

The history is linear and readable:

```
chore: initial repo scaffold
chore(task1): import full-stack-fastapi-template baseline
feat(task1): role-based access control (admin/manager/member)
feat(task2): one-click ghost deploy on hetzner with cloudflare tunnel
docs: ai collaboration notes
docs: rewrite notes in plain voice
docs: rewrite ai-conversations as chat logs
```

The second commit is the unmodified upstream template. The third is the RBAC diff — that's the one to review for Task 1 (`git show <hash> -- task1-rbac`).

## Task 1 — RBAC on FastAPI template

```bash
cd task1-rbac
cp .env.example .env         # edit secrets
docker compose watch
docker compose exec backend alembic upgrade head
```

Three accounts seed on first boot: admin, manager, member. Permission matrix, authorization approach, and test commands live in [`task1-rbac/README.md`](task1-rbac/README.md). Trade-offs and future work in [`task1-rbac/NOTES.md`](task1-rbac/NOTES.md).

Tests:

```bash
cd task1-rbac/backend && uv run pytest -k rbac
```

## Task 2 — Ghost on Hetzner via Cloudflare Tunnel

```bash
cd task2-ghost-deploy
cp .env.example .env         # fill in Hetzner + Cloudflare tokens, domain, email
./deploy.sh                  # prints the blog URL + an SSH command
./destroy.sh                 # tears everything back down
```

Architecture, threat model, and trade-offs are documented in [`task2-ghost-deploy/README.md`](task2-ghost-deploy/README.md).

## Caveats

- `.env` files are not committed. The `.env.example` files list every variable.
- Task 2 writes generated secrets to `task2-ghost-deploy/artifacts/state.env` (chmod 600). That directory is gitignored.
- I did not run Task 2 against real Hetzner and Cloudflare accounts. Scripts are syntax-checked and the API shapes are right per the docs, but the first real deploy may surface minor issues (API field drift, cloud-init timing). Same caveat applies to Task 1: I read the diff against the spec rather than running `docker compose up` end to end.
