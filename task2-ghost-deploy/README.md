# One-click Ghost on Hetzner, tunnel-only

Provisions a Ghost blog on a Hetzner Cloud VPS that has **no public ports**. Both
HTTPS traffic to the blog and SSH for operators reach the box over a single
**Cloudflare Tunnel**; SSH is additionally gated by **Cloudflare Access**
(email OTP). Deletes everything cleanly with `destroy.sh`.

```
┌──────────┐  HTTPS   ┌───────────────┐   outbound tunnel   ┌──────────────┐
│ reader   │ ───────▶ │ Cloudflare    │ ◀─────────────────  │  Hetzner VPS │
└──────────┘          │   edge        │                     │  ┌─────────┐ │
┌──────────┐  SSH     │               │                     │  │ Ghost   │ │
│ operator │─(Access)▶│               │ ──ingress routes──▶ │  │ sshd    │ │
└──────────┘          └───────────────┘                     │  │cloudflared│ │
                                                             │  └─────────┘ │
                                                             └──────────────┘
       Hetzner firewall: ⛔ inbound everything, ✅ outbound everything
```

## What you get

- **Ghost 5** + **MySQL 8** running under Docker Compose.
- **cloudflared** on host networking. Only opens one outbound connection; no listening sockets exposed to the internet.
- **Hetzner cloud firewall** denies all inbound traffic (no port 22, no 80, no 443).
- **Cloudflare DNS** CNAMEs for `blog.<domain>` and `ssh.<domain>`, both pointing at the tunnel.
- **Cloudflare Access** self-hosted application on `ssh.<domain>` with an email allowlist, so SSH is gated even before the key check.
- Throwaway SSH keypair in `artifacts/` — usable *only* through the tunnel (port 22 is firewalled everywhere else).
- All generated secrets saved to `artifacts/state.env` (chmod 600).

## Prerequisites

Local CLIs:

| Tool | Why | Install |
|------|-----|---------|
| `hcloud` | Hetzner Cloud CLI | `brew install hcloud` |
| `cloudflared` | SSH through the tunnel | `brew install cloudflare/cloudflare/cloudflared` |
| `curl`, `jq`, `openssl`, `ssh-keygen` | Cloudflare API calls, key gen | usually preinstalled |

Accounts / tokens:

- **Hetzner Cloud** project + API token with Read & Write.
- **Cloudflare** zone for your domain + account-scoped API token with:
  - `Account → Cloudflare Tunnel : Edit`
  - `Account → Access: Apps and Policies : Edit`
  - `Zone → DNS : Edit`
  - `Zone → Zone : Read`
- Cloudflare **Zero Trust** team must be initialized (free plan is enough) — visit `one.dash.cloudflare.com` once before running.

## Usage

```bash
cp .env.example .env
# edit .env — fill in HCLOUD_TOKEN, CF_API_TOKEN, CF_ACCOUNT_ID, CF_ZONE_ID,
# DOMAIN, SSH_ADMIN_EMAIL

./deploy.sh
```

At the end it prints:
- `https://blog.<domain>` — public blog; visit `/ghost/` to create the owner account.
- `ssh -o ProxyCommand="cloudflared access ssh --hostname %h" -i artifacts/id_ed25519 root@ssh.<domain>` — SSH through the tunnel. Your browser opens once for Cloudflare Access to email `SSH_ADMIN_EMAIL` an OTP.

To undo:

```bash
./destroy.sh
```

## Security properties

- **No inbound reachability.** Hetzner firewall has zero inbound rules; UFW inside the VM is also deny-inbound. `nmap` against the VM's IPv4 from the internet returns nothing.
- **SSH has two independent gates.** Cloudflare Access (identity-based, email OTP) has to pass *before* the SSH key check. Losing the key alone or losing the Access login alone gives no access.
- **Ghost bound to loopback.** The Ghost container publishes on `127.0.0.1:2368`, not `0.0.0.0`. Even if the firewalls are misconfigured, the port isn't listening on the public interface.
- **Short-lived server credentials.** The ed25519 keypair in `artifacts/` is generated per-deploy; rotate by deleting it and re-running `deploy.sh` after `destroy.sh`.

## Trade-offs & notes

- **Cloudflare Tunnel vs Tailscale SSH / WireGuard.** Tunnel was chosen because one daemon handles both the public blog traffic *and* the operator SSH path — no VPN client needed on the reader side, and operators only need `cloudflared` (no tailnet membership). Tailscale SSH would be simpler operationally if the team is already on a tailnet; swap the `cloudflared` service in `cloud-init.yaml` for `tailscale` and drop the Access app.
- **TLS terminates at the Cloudflare edge.** The tunnel leg is encrypted end-to-end (QUIC), but if you need full end-to-end TLS *including* the VM, add a TLS cert to Ghost and change the ingress `service` to `https://localhost:2368`.
- **Idempotency.** Re-running `deploy.sh` reuses existing tunnel / firewall / SSH key / Access app and only recreates the server if it's missing. Rotate secrets by deleting `artifacts/state.env` first.
- **Backups not included.** Volumes (`mysql-data`, `ghost-content`) live on the VM only. For anything real, add Hetzner Volumes + snapshots or a nightly `hcloud server create-image` before enabling write traffic.
- **`latest` tag on cloudflared.** Fine for a demo; pin to a digest for production so a bad upstream push can't take the tunnel offline.
- **One email in the Access policy.** Widen `include` in `deploy.sh` (search for `admin-email`) to a group, IdP, or SAML org for team use.

## Layout

```
task2-ghost-deploy/
├── deploy.sh          # orchestrator — local CLI
├── destroy.sh         # tear everything down
├── cloud-init.yaml    # runs on the VM at first boot
├── .env.example
└── artifacts/         # generated at runtime: keypair, rendered cloud-init, state
```
