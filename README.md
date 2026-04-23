Two tasks in one repo. Push wherever, the history is clean.

task1-rbac is the FastAPI dev task. I took the full-stack-fastapi-template and added three roles on top: admin, manager, member. Backend, frontend, a migration, a few tests, docs.

task2-ghost-deploy is the infra task. One bash script that creates a Hetzner VPS, runs Ghost on it, and makes sure nothing on the box is reachable from the internet directly. Both the blog and SSH go through a single Cloudflare Tunnel. SSH has an extra email OTP check in front of it via Cloudflare Access, so losing the key alone doesn't let you in.

ai-conversations has my notes on how this was built with Claude Code. Not a full transcript, just honest notes.

Git log reads like this:

    chore: initial repo scaffold
    chore(task1): import full-stack-fastapi-template baseline
    feat(task1): role-based access control
    feat(task2): one-click ghost deploy on hetzner with cloudflare tunnel
    docs: ai collaboration notes

The second commit is the unmodified template. The third is the RBAC diff, which is the one worth reviewing.

Running Task 1: cd into task1-rbac, copy .env.example to .env and fill it in, then docker compose watch and alembic upgrade head. Three accounts seed on first boot. The task1-rbac README has the permission matrix and the test commands.

Running Task 2: cd into task2-ghost-deploy, copy .env.example to .env, put in your Hetzner and Cloudflare tokens plus your domain, run ./deploy.sh. It prints a blog URL and an SSH command at the end. ./destroy.sh tears it back down.

Things to know. The .env files aren't committed, the example files list everything you need. Task 2 writes secrets to artifacts/state.env (chmod 600), that folder is gitignored. I didn't actually burn real Hetzner credits running Task 2 end to end — the scripts are syntax-checked and the API shapes are right by the docs, but a first real run will probably surface one or two small things. Same for Task 1, I didn't spin up Docker to watch it run, I read the diff against the spec.
