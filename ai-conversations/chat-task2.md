me: writing a deploy script for ghost on hetzner. want everything to go through a cloudflare tunnel, no public ssh. what's the minimum sequence of api calls to create a tunnel and wire it up?

claude: four steps:

1. POST /accounts/{id}/cfd_tunnel with { name, tunnel_secret, config_src: "cloudflare" } — returns the tunnel id
2. GET /accounts/{id}/cfd_tunnel/{id}/token — returns the token you pass to the cloudflared daemon
3. PUT /accounts/{id}/cfd_tunnel/{id}/configurations — your ingress array
4. POST /zones/{zone_id}/dns_records — CNAME pointing at {tunnel_id}.cfargotunnel.com, proxied=true

config_src: "cloudflare" means ingress is managed via the api instead of a local config.yml. that's what you want for a script.

---

me: what's the ingress format?

claude: array under config.ingress:

[
  { "hostname": "blog.example.com", "service": "http://localhost:2368" },
  { "hostname": "ssh.example.com", "service": "ssh://localhost:22" },
  { "service": "http_status:404" }
]

the last entry with no hostname is the catch-all and it's required — the api rejects the config otherwise.

---

me: i want ssh to be gated by email otp on top of the key check. how does that look against the access api?

claude: create a self-hosted access app on the ssh hostname, then attach a policy with an email include.

POST /accounts/{id}/access/apps
{
  "name": "ghost-ssh",
  "domain": "ssh.example.com",
  "type": "self_hosted",
  "session_duration": "24h"
}

then POST /accounts/{id}/access/apps/{app_id}/policies
{
  "name": "admin-email",
  "decision": "allow",
  "precedence": 1,
  "include": [{ "email": { "email": "you@example.com" } }]
}

on the client side use `cloudflared access ssh --hostname ssh.example.com` as a ProxyCommand. first connection opens a browser for the otp.

---

me: ok. on the docker side — if cloudflared runs in compose with network_mode: host, can i still reference the ghost service by container name in the ingress?

claude: no. host networking puts the container in the host's net namespace, so compose's internal dns doesn't reach it.

two options:
a) keep cloudflared on the compose bridge and find a way to reach sshd on the host (harder — you'd need to expose sshd into a container or run a sidecar)
b) put cloudflared on host network and publish ghost on 127.0.0.1:2368 on the host. then everything is addressable via localhost.

(b) is cleaner. sshd already listens on localhost:22, ingress ends up uniform.

---

me: going with b. what token scopes does the cloudflare api token need exactly?

claude: account-scoped token with:

- Cloudflare Tunnel: Edit (account)
- Access: Apps and Policies: Edit (account)
- DNS: Edit (zone)
- Zone: Read (zone)

also your zero trust team needs to be initialized for the account — if you've never opened one.dash.cloudflare.com under it, the access endpoints will 400. free plan is enough.

---

me: hetzner firewall — how do i make a fully deny-all-inbound policy via the hcloud cli?

claude: create it and then replace-rules with an empty array:

hcloud firewall create --name mything
hcloud firewall replace-rules mything --rules-file <(echo '[]')

hetzner's default is already "no rules means closed". but replace-rules with [] is idempotent — if someone later adds a rule in the dashboard, the next script run wipes it.

---

me: last one. cloud-init — i want the compose file to read env from a separate .env, both written via write_files. will that work?

claude: yes. write both via write_files with permissions 0600 on the .env and 0644 on compose.yml. then in runcmd:

cd /opt/ghost && docker compose --env-file .env up -d

docker substitutes ${...} values in compose.yml at parse time. only caveat: don't use variables for service names or top-level keys, only for values.

---

me: that's how i have it. going to write it up, thanks.
