#!/usr/bin/env bash
# One-click deploy of Ghost on a Hetzner VPS with no public SSH.
# Both the blog (HTTPS) and SSH reach the box through a single Cloudflare Tunnel.
# SSH is additionally gated by Cloudflare Access (email OTP).

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARTIFACTS="$HERE/artifacts"
STATE="$ARTIFACTS/state.env"
mkdir -p "$ARTIFACTS"

# ── helpers ───────────────────────────────────────────────────────────────────

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m  %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m  %s\n' "$*" >&2; exit 1; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "missing dependency: $1 (install it and retry)"
}

cf_api() {
  local method="$1" path="$2" body="${3:-}"
  local args=(-sS -X "$method" "https://api.cloudflare.com/client/v4${path}"
              -H "Authorization: Bearer ${CF_API_TOKEN}"
              -H "Content-Type: application/json")
  [[ -n "$body" ]] && args+=(--data "$body")
  curl "${args[@]}"
}

cf_check() {
  # Every CF API call wraps its payload in {success, errors, result}.
  # Fail loudly on any non-success so we don't paper over a broken tunnel.
  local resp="$1" ctx="$2"
  if [[ "$(jq -r '.success' <<<"$resp")" != "true" ]]; then
    echo "$resp" | jq . >&2 || echo "$resp" >&2
    die "Cloudflare API call failed: $ctx"
  fi
}

hcloud_json() { hcloud "$@" -o json; }

# ── preflight ─────────────────────────────────────────────────────────────────

log "Preflight: checking CLIs and env"

for c in hcloud curl jq ssh-keygen openssl; do require_cmd "$c"; done

if [[ -f "$HERE/.env" ]]; then
  set -o allexport; source "$HERE/.env"; set +o allexport
fi

: "${HCLOUD_TOKEN:?set HCLOUD_TOKEN in .env}"
: "${CF_API_TOKEN:?set CF_API_TOKEN in .env}"
: "${CF_ACCOUNT_ID:?set CF_ACCOUNT_ID in .env}"
: "${CF_ZONE_ID:?set CF_ZONE_ID in .env}"
: "${DOMAIN:?set DOMAIN in .env}"
: "${SSH_ADMIN_EMAIL:?set SSH_ADMIN_EMAIL in .env}"

GHOST_SUBDOMAIN="${GHOST_SUBDOMAIN:-blog}"
SSH_SUBDOMAIN="${SSH_SUBDOMAIN:-ssh}"
SERVER_NAME="${SERVER_NAME:-ghost-blog}"
SERVER_TYPE="${SERVER_TYPE:-cx22}"
LOCATION="${LOCATION:-nbg1}"
IMAGE="${IMAGE:-ubuntu-24.04}"

BLOG_FQDN="${GHOST_SUBDOMAIN}.${DOMAIN}"
SSH_FQDN="${SSH_SUBDOMAIN}.${DOMAIN}"
TUNNEL_NAME="${SERVER_NAME}-tunnel"
FW_NAME="${SERVER_NAME}-fw"
SSH_KEY_NAME="${SERVER_NAME}-key"

export HCLOUD_TOKEN  # hcloud CLI reads this

# Sanity: verify CF token actually works before provisioning anything paid.
cf_check "$(cf_api GET /user/tokens/verify)" "CF_API_TOKEN verify"

# ── 1. SSH key (generated locally; only usable through the tunnel) ───────────

if [[ ! -f "$ARTIFACTS/id_ed25519" ]]; then
  log "Generating throwaway SSH keypair in $ARTIFACTS/"
  ssh-keygen -t ed25519 -N "" -C "${SERVER_NAME}@tunnel-only" -f "$ARTIFACTS/id_ed25519" >/dev/null
fi
PUBKEY="$(cat "$ARTIFACTS/id_ed25519.pub")"

# ── 2. Cloudflare Tunnel (or reuse existing) ─────────────────────────────────

log "Creating Cloudflare Tunnel '$TUNNEL_NAME'"
existing_tunnel="$(cf_api GET "/accounts/${CF_ACCOUNT_ID}/cfd_tunnel?name=${TUNNEL_NAME}&is_deleted=false")"
cf_check "$existing_tunnel" "list tunnels"
TUNNEL_ID="$(jq -r '.result[0].id // empty' <<<"$existing_tunnel")"

if [[ -z "$TUNNEL_ID" ]]; then
  TUNNEL_SECRET="$(openssl rand -base64 32)"
  create_resp="$(cf_api POST "/accounts/${CF_ACCOUNT_ID}/cfd_tunnel" \
    "$(jq -nc --arg name "$TUNNEL_NAME" --arg secret "$TUNNEL_SECRET" \
        '{name:$name, tunnel_secret:$secret, config_src:"cloudflare"}')")"
  cf_check "$create_resp" "create tunnel"
  TUNNEL_ID="$(jq -r '.result.id' <<<"$create_resp")"
fi

token_resp="$(cf_api GET "/accounts/${CF_ACCOUNT_ID}/cfd_tunnel/${TUNNEL_ID}/token")"
cf_check "$token_resp" "fetch tunnel token"
TUNNEL_TOKEN="$(jq -r '.result' <<<"$token_resp")"
log "Tunnel ID: $TUNNEL_ID"

# ── 3. Tunnel ingress config ─────────────────────────────────────────────────

log "Configuring tunnel ingress: $BLOG_FQDN → ghost, $SSH_FQDN → sshd"
ingress_json="$(jq -nc \
  --arg blog "$BLOG_FQDN" \
  --arg ssh  "$SSH_FQDN" \
  '{config:{ingress:[
      {hostname:$blog, service:"http://localhost:2368"},
      {hostname:$ssh,  service:"ssh://localhost:22"},
      {service:"http_status:404"}
  ]}}')"
cf_check "$(cf_api PUT "/accounts/${CF_ACCOUNT_ID}/cfd_tunnel/${TUNNEL_ID}/configurations" "$ingress_json")" "tunnel ingress"

# ── 4. DNS records → tunnel ──────────────────────────────────────────────────

upsert_cname() {
  local name="$1" target="${TUNNEL_ID}.cfargotunnel.com"
  local existing; existing="$(cf_api GET "/zones/${CF_ZONE_ID}/dns_records?type=CNAME&name=${name}")"
  cf_check "$existing" "lookup $name"
  local rec_id; rec_id="$(jq -r '.result[0].id // empty' <<<"$existing")"
  local body; body="$(jq -nc --arg n "$name" --arg t "$target" \
      '{type:"CNAME", name:$n, content:$t, proxied:true, ttl:1}')"
  if [[ -z "$rec_id" ]]; then
    cf_check "$(cf_api POST "/zones/${CF_ZONE_ID}/dns_records" "$body")" "create CNAME $name"
  else
    cf_check "$(cf_api PUT  "/zones/${CF_ZONE_ID}/dns_records/${rec_id}" "$body")" "update CNAME $name"
  fi
}

log "Upserting DNS records for $BLOG_FQDN and $SSH_FQDN"
upsert_cname "$BLOG_FQDN"
upsert_cname "$SSH_FQDN"

# ── 5. Cloudflare Access app for SSH (email-gated) ───────────────────────────

log "Ensuring Access application protects $SSH_FQDN (allow: $SSH_ADMIN_EMAIL)"
apps_resp="$(cf_api GET "/accounts/${CF_ACCOUNT_ID}/access/apps?domain=${SSH_FQDN}")"
cf_check "$apps_resp" "list access apps"
APP_ID="$(jq -r '.result[0].id // empty' <<<"$apps_resp")"

app_body="$(jq -nc --arg d "$SSH_FQDN" --arg n "${SERVER_NAME}-ssh" \
  '{name:$n, domain:$d, type:"self_hosted", session_duration:"24h",
    app_launcher_visible:false, auto_redirect_to_identity:false}')"

if [[ -z "$APP_ID" ]]; then
  created="$(cf_api POST "/accounts/${CF_ACCOUNT_ID}/access/apps" "$app_body")"
  cf_check "$created" "create access app"
  APP_ID="$(jq -r '.result.id' <<<"$created")"
else
  cf_check "$(cf_api PUT "/accounts/${CF_ACCOUNT_ID}/access/apps/${APP_ID}" "$app_body")" "update access app"
fi

policy_body="$(jq -nc --arg email "$SSH_ADMIN_EMAIL" \
  '{name:"admin-email", decision:"allow", precedence:1,
    include:[{email:{email:$email}}]}')"
existing_pol="$(cf_api GET "/accounts/${CF_ACCOUNT_ID}/access/apps/${APP_ID}/policies")"
cf_check "$existing_pol" "list access policies"
POL_ID="$(jq -r '.result[0].id // empty' <<<"$existing_pol")"
if [[ -z "$POL_ID" ]]; then
  cf_check "$(cf_api POST "/accounts/${CF_ACCOUNT_ID}/access/apps/${APP_ID}/policies" "$policy_body")" "create access policy"
else
  cf_check "$(cf_api PUT "/accounts/${CF_ACCOUNT_ID}/access/apps/${APP_ID}/policies/${POL_ID}" "$policy_body")" "update access policy"
fi

# ── 6. Secrets for Ghost / MySQL ─────────────────────────────────────────────

gen_pw() { openssl rand -base64 24 | tr -d '/+=' | cut -c1-28; }
if [[ -f "$STATE" ]]; then source "$STATE"; fi
MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD:-$(gen_pw)}"
MYSQL_PASSWORD="${MYSQL_PASSWORD:-$(gen_pw)}"

# ── 7. Render cloud-init ─────────────────────────────────────────────────────

log "Rendering cloud-init"
CLOUD_INIT="$ARTIFACTS/cloud-init.yaml"
sed \
  -e "s|__TUNNEL_TOKEN__|${TUNNEL_TOKEN}|g" \
  -e "s|__BLOG_URL__|https://${BLOG_FQDN}|g" \
  -e "s|__MYSQL_ROOT_PASSWORD__|${MYSQL_ROOT_PASSWORD}|g" \
  -e "s|__MYSQL_PASSWORD__|${MYSQL_PASSWORD}|g" \
  -e "s|__SSH_PUBKEY__|${PUBKEY}|g" \
  "$HERE/cloud-init.yaml" > "$CLOUD_INIT"

# ── 8. Hetzner firewall: no inbound at all ───────────────────────────────────

log "Ensuring Hetzner firewall '$FW_NAME' (deny-all inbound)"
if ! hcloud firewall describe "$FW_NAME" >/dev/null 2>&1; then
  hcloud firewall create --name "$FW_NAME" >/dev/null
fi
# Explicitly clear any inbound rules — we rely on outbound cloudflared only.
hcloud firewall replace-rules "$FW_NAME" --rules-file <(echo '[]') >/dev/null

# ── 9. Hetzner SSH key ───────────────────────────────────────────────────────

if ! hcloud ssh-key describe "$SSH_KEY_NAME" >/dev/null 2>&1; then
  hcloud ssh-key create --name "$SSH_KEY_NAME" --public-key "$PUBKEY" >/dev/null
fi

# ── 10. Server ───────────────────────────────────────────────────────────────

if hcloud server describe "$SERVER_NAME" >/dev/null 2>&1; then
  warn "Server '$SERVER_NAME' already exists — reusing. Delete it first if you need a clean bootstrap."
else
  log "Creating server '$SERVER_NAME' ($SERVER_TYPE @ $LOCATION)"
  hcloud server create \
    --name "$SERVER_NAME" \
    --type "$SERVER_TYPE" \
    --location "$LOCATION" \
    --image "$IMAGE" \
    --ssh-key "$SSH_KEY_NAME" \
    --firewall "$FW_NAME" \
    --user-data-from-file "$CLOUD_INIT" \
    --without-ipv4=false >/dev/null
fi

SERVER_IP="$(hcloud_json server describe "$SERVER_NAME" | jq -r '.public_net.ipv4.ip')"

# ── 11. Persist state ────────────────────────────────────────────────────────

cat >"$STATE" <<EOF
TUNNEL_ID=$TUNNEL_ID
SERVER_NAME=$SERVER_NAME
SERVER_IP=$SERVER_IP
BLOG_FQDN=$BLOG_FQDN
SSH_FQDN=$SSH_FQDN
MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD
MYSQL_PASSWORD=$MYSQL_PASSWORD
APP_ID=$APP_ID
EOF
chmod 600 "$STATE"

# ── 12. Summary ──────────────────────────────────────────────────────────────

cat <<EOF

$(printf '\033[1;32m✔ Deployed.\033[0m')

  Blog        : https://${BLOG_FQDN}
  Ghost admin : https://${BLOG_FQDN}/ghost/  (first visit creates the owner account)
  Server IP   : ${SERVER_IP}  (port 22 is firewalled — unreachable from the internet)

Allow ~60s for cloud-init to pull images, then:

  SSH via tunnel:
    ssh -o ProxyCommand="cloudflared access ssh --hostname %h" \\
        -i $ARTIFACTS/id_ed25519 root@${SSH_FQDN}

  (Your browser will open once for Cloudflare Access email OTP to ${SSH_ADMIN_EMAIL}.)

Secrets and state were written to $STATE (chmod 600).
Tear everything down with ./destroy.sh.
EOF
