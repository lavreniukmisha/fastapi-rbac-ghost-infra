#!/usr/bin/env bash
# Undo everything deploy.sh created. Safe to re-run.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE="$HERE/artifacts/state.env"

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m  %s\n' "$*" >&2; }

if [[ -f "$HERE/.env" ]]; then set -o allexport; source "$HERE/.env"; set +o allexport; fi
[[ -f "$STATE" ]] && { set -o allexport; source "$STATE"; set +o allexport; }

: "${HCLOUD_TOKEN:?}"; : "${CF_API_TOKEN:?}"; : "${CF_ACCOUNT_ID:?}"; : "${CF_ZONE_ID:?}"
: "${DOMAIN:?}"
GHOST_SUBDOMAIN="${GHOST_SUBDOMAIN:-blog}"
SSH_SUBDOMAIN="${SSH_SUBDOMAIN:-ssh}"
SERVER_NAME="${SERVER_NAME:-ghost-blog}"
BLOG_FQDN="${GHOST_SUBDOMAIN}.${DOMAIN}"
SSH_FQDN="${SSH_SUBDOMAIN}.${DOMAIN}"

export HCLOUD_TOKEN

cf() {
  curl -sS -X "$1" "https://api.cloudflare.com/client/v4$2" \
    -H "Authorization: Bearer ${CF_API_TOKEN}" -H "Content-Type: application/json" ${3:+--data "$3"}
}

log "Deleting Hetzner server '$SERVER_NAME'"
hcloud server delete "$SERVER_NAME" 2>/dev/null || warn "server not found"

log "Deleting Hetzner firewall '${SERVER_NAME}-fw'"
hcloud firewall delete "${SERVER_NAME}-fw" 2>/dev/null || warn "firewall not found"

log "Deleting Hetzner ssh-key '${SERVER_NAME}-key'"
hcloud ssh-key delete "${SERVER_NAME}-key" 2>/dev/null || warn "ssh-key not found"

for fqdn in "$BLOG_FQDN" "$SSH_FQDN"; do
  rec_id="$(cf GET "/zones/${CF_ZONE_ID}/dns_records?type=CNAME&name=${fqdn}" | jq -r '.result[0].id // empty')"
  if [[ -n "$rec_id" ]]; then
    log "Deleting DNS record $fqdn"
    cf DELETE "/zones/${CF_ZONE_ID}/dns_records/${rec_id}" >/dev/null
  fi
done

if [[ -n "${APP_ID:-}" ]]; then
  log "Deleting Access application for $SSH_FQDN"
  cf DELETE "/accounts/${CF_ACCOUNT_ID}/access/apps/${APP_ID}" >/dev/null || true
fi

if [[ -n "${TUNNEL_ID:-}" ]]; then
  log "Deleting Cloudflare Tunnel $TUNNEL_ID"
  # Tunnel must have 0 active connections before deletion; force=true handles lingering connectors.
  cf DELETE "/accounts/${CF_ACCOUNT_ID}/cfd_tunnel/${TUNNEL_ID}?force=true" >/dev/null || true
fi

rm -f "$STATE"
log "Done."
