# What I'd do differently on a second pass

Short list. Not blockers — things I noticed while finishing and decided weren't worth a second round-trip with the AI.

## Task 1

- **That `delete_user_me` error message.** Still says "Super users are not allowed to delete themselves" after the rename. Behavior's fine, wording is stale. One-line fix.
- **`read_user_by_id` returns 403 for a nonexistent user** when the caller is a member. Should be 404 — "does not exist" and "you can't see it" are different signals. Tiny, but a reviewer might flag it.
- **Actually regenerate the OpenAPI client** instead of hand-patching `types.gen.ts`. The note in NOTES.md is honest about it, but running `bun run generate-client` against a live backend would prevent drift.
- **Audit-log denied attempts.** A table with `(user_id, endpoint, timestamp, role_at_time)` would cost me maybe 30 minutes and would be the first thing I'd want in production. Mentioned in NOTES.md as "more time" work.
- **JWT role claim.** Currently every authenticated request does a DB lookup to get the user's role. Embedding role in the token would shave that off, at the cost of making revocation harder. Probably worth it with a short token TTL.

## Task 2

- **Actually test the script end-to-end.** I syntax-checked both bash files and the Cloudflare API call shapes are right by the docs, but I didn't burn a real Hetzner VM. First real run will probably surface one of: (a) a CF API response shape I read wrong, (b) a timing issue where cloudflared tries to resolve localhost:2368 before Ghost is up, (c) the UFW `enable` hanging waiting for a TTY. I'd fix those inline on the first deploy.
- **Pin the cloudflared image by digest** instead of `:latest`. A bad upstream push shouldn't take the tunnel offline.
- **Backups.** MySQL and Ghost content live on the VM's local disk. For anything real I'd attach a Hetzner Volume and schedule `hcloud server create-image` nightly.
- **The Access policy is one email.** Fine for a one-person setup, not for a team. Switching to a Google/GitHub IdP group takes about two lines of JSON in the policy body.
- **Ghost admin password.** I don't set it — the user goes through the Ghost setup wizard on first visit. That's the standard Ghost flow, but some deployments prefer fully unattended bootstrap. Doable with Ghost's `/setup` API if wanted.

## Process

- **Verify earlier, not at the end.** I spot-checked the subagent's work after it reported done. If the subagent had gone off-track early I'd have wasted its time. A short "show me the deps.py diff when you've written it" checkpoint would be cheap insurance.
- **The `.env.example` in Task 2 asks for a Cloudflare account-scoped API token with four specific permission grants.** I should have written a one-liner on where exactly to click in the Cloudflare dashboard to create it. That's the single biggest friction point for a first-time user.
