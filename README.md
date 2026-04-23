# ttt7 — take-home deliverables

Two independent tasks, each in its own subdirectory. Clean up before running: copy the provided `.env.example` files, never commit secrets.

## Contents

| Path | What it is |
|------|------------|
| [`task1-rbac/`](task1-rbac/) | Full-stack FastAPI template with role-based access control (admin / manager / member) bolted on. Backend, frontend, migration, tests, docs. |
| [`task2-ghost-deploy/`](task2-ghost-deploy/) | One-click bash deploy of Ghost on a Hetzner VPS with **no public SSH and no public HTTP ports** — everything traverses a single Cloudflare Tunnel; SSH is additionally gated by Cloudflare Access email OTP. |
| [`ai-conversations/`](ai-conversations/) | Transcripts and notes from the AI collaboration used to produce these deliverables (Claude Code, subagent delegation, decision log). |

## Task 1 — quickstart

```bash
cd task1-rbac
cp .env.example .env     # then edit secrets
docker compose watch
docker compose exec backend alembic upgrade head
# admin / manager / member accounts seed automatically on first boot
```

See [`task1-rbac/README.md`](task1-rbac/README.md) for the permission matrix, the authorization approach, and test commands. [`task1-rbac/NOTES.md`](task1-rbac/NOTES.md) covers trade-offs and what I'd add with more time.

The git history shows the RBAC work as a single focused commit on top of the unmodified template baseline, so you can read the diff directly:

```bash
git log --oneline -- task1-rbac
git show <rbac-commit> -- task1-rbac
```

## Task 2 — quickstart

```bash
cd task2-ghost-deploy
cp .env.example .env     # fill in Hetzner + Cloudflare tokens and your domain
./deploy.sh
# → prints the blog URL and a single SSH command that goes through the tunnel
./destroy.sh             # when you're done
```

See [`task2-ghost-deploy/README.md`](task2-ghost-deploy/README.md) for the threat model, the trade-offs (Cloudflare Tunnel vs Tailscale vs WireGuard), and the end-to-end traffic diagram.

## How the AI was used

Both tasks were scaffolded and implemented in a single Claude Code session. Task 1's RBAC implementation was delegated to a specialist `fullstack-developer` subagent running in the background while the main session built task 2 in parallel. Full transcripts are in [`ai-conversations/`](ai-conversations/) — they show the delegation brief, the agent's report back, and the verification step I ran against the delivered code.
