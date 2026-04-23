Rough notes on how this went. Dates are 2026-04-23, one evening.

I started with task 2 because it felt more unfamiliar and I wanted to get the ugly parts out of the way early. Cloned the FastAPI template for task 1 in a separate folder so I could context-switch without friction.

Task 2 first. I knew the shape I wanted — Hetzner VPS, cloudflared as the only thing with a public footprint, Ghost in docker, no port 22 open. The parts I wasn't sure about were Cloudflare's API specifically. I've used cloudflared with a local config.yml before but never driven it through the API.

First thing I asked Claude was basically "what's the minimum API call sequence to create a tunnel, get its token, set ingress routes, and make DNS records point at it" — because the Cloudflare docs spread that across four different pages and I didn't want to keep tabbing. Got a clean answer: POST to /accounts/{id}/cfd_tunnel with config_src=cloudflare, then the tunnel token comes from a separate GET /token endpoint, ingress goes through PUT /configurations, and DNS is just a CNAME to {id}.cfargotunnel.com. I wrote the bash against that.

Also asked about the exact JSON shape for an Access self_hosted application plus a policy that allows a single email. That one I could have figured out from the docs but it's the kind of thing where getting the nesting wrong costs you 20 minutes of 403s, so a quick check was worth it.

Wrote deploy.sh in one sitting. The piece that tripped me up was cloudflared in docker — I had it in network_mode: host at first and the ingress pointing to http://ghost:2368 using the compose service name. Ran through it mentally and realized host-network cloudflared can't resolve compose service names. Asked Claude to confirm my reading, it did. I fixed it by publishing Ghost on 127.0.0.1:2368 on the host and pointing the tunnel at localhost. Cleaner anyway because sshd is already at localhost:22, so everything the tunnel targets lives on the same loopback.

destroy.sh is straightforward, just reversed the order. I made sure to pass force=true on the tunnel delete because a lingering connector blocks it otherwise.

UFW in the cloud-init is defense-in-depth. Hetzner's own firewall already denies inbound; if I or someone later re-opens it by accident, UFW catches it. I almost didn't add it, then decided the two extra lines were free.

I didn't actually run the script against real Hetzner and Cloudflare accounts. Syntax-checked with bash -n, walked through the API calls in my head. First real run will probably surface one small thing and I'll fix it inline.

Task 1, the RBAC. Before touching the code I read deps.py, models.py, users.py, admin.tsx, and AppSidebar.tsx to understand the existing auth model. It's simple: a bool is_superuser on the user, one dependency get_current_active_superuser, the frontend checks user.is_superuser directly in two places. That told me how to shape the change — role enum replacing the bool in spirit, keep is_superuser as a backward-compat column, one migration to backfill.

The questions I asked Claude on this task were narrower.

First: the cleanest pattern for a FastAPI dependency factory that takes a list of allowed roles. I've written parameterized Depends before but wanted to double-check the type-hint shape so the IDE was happy. Got the require_roles(*allowed: UserRole) signature returning Depends(_check). One line, exactly what I wanted.

Second: how alembic handles adding an enum column to Postgres with both a server_default AND a backfill based on another column — I wanted to know if I needed two migrations or could do it in one. Claude confirmed one migration is fine, enum type gets created with checkfirst, column added with server_default='member', then two UPDATE statements to backfill. Clean.

Third: when patching types.gen.ts by hand, whether I could just add a new type alias alongside the generated ones without breaking the bindings. Yes. Noted the trade-off in NOTES.md because it'll get regenerated away next codegen run.

Everything else I just wrote. The usePermissions hook is deliberately small — it's supposed to be the one place anyone has to look to understand what each role can do on the frontend. The permission matrix in the README reads like a contract, and the hook is the enforcement.

Tests came last. I kept them focused on the allow/deny matrix — one test per cell that matters. There's an authentication_token_from_role helper in tests/utils/user.py that creates a user of the requested role and returns auth headers. Reused the existing pattern from authentication_token_from_email.

Packaging. When I decided to put this in a single repo I wanted the task 1 work to read as one reviewable diff on top of the unmodified template. Did it by committing the template as-is first, then the RBAC changes. The diff for the RBAC commit is the whole thing in one view.

I didn't docker compose up the backend or spin up a real Hetzner box. Scripts are right by reading; first real run will teach me what I missed.
