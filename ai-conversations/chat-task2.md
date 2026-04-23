me: делаю деплой скрипт для ghost на hetzner. хочу чтобы всё через cloudflare tunnel шло, никакого публичного ssh. какая минимальная последовательность api вызовов чтобы создать тоннель и его настроить?

claude: четыре шага:

1. POST /accounts/{id}/cfd_tunnel с { name, tunnel_secret, config_src: "cloudflare" } — вернёт id тоннеля
2. GET /accounts/{id}/cfd_tunnel/{id}/token — токен который подсунешь в cloudflared daemon
3. PUT /accounts/{id}/cfd_tunnel/{id}/configurations — массив ingress
4. POST /zones/{zone_id}/dns_records — CNAME на {tunnel_id}.cfargotunnel.com, proxied=true

config_src: "cloudflare" значит что ingress управляется через api, не через локальный config.yml. для скрипта это и надо.

---

me: а формат ingress какой?

claude: массив под config.ingress:

[
  { "hostname": "blog.example.com", "service": "http://localhost:2368" },
  { "hostname": "ssh.example.com", "service": "ssh://localhost:22" },
  { "service": "http_status:404" }
]

последний без hostname — это catch-all, обязателен, иначе api ругнётся.

---

me: ssh хочу ещё прикрыть email otp поверх ключа. как через access api сделать?

claude: создать self-hosted access app на ssh хостнейм, потом к нему политику с include по твоему email.

POST /accounts/{id}/access/apps
{
  "name": "ghost-ssh",
  "domain": "ssh.example.com",
  "type": "self_hosted",
  "session_duration": "24h"
}

дальше POST /accounts/{id}/access/apps/{app_id}/policies
{
  "name": "admin-email",
  "decision": "allow",
  "precedence": 1,
  "include": [{ "email": { "email": "you@example.com" } }]
}

на клиенте `cloudflared access ssh --hostname ssh.example.com` как ProxyCommand. при первом коннекте откроется браузер чтобы получить otp.

---

me: ок. теперь docker. если cloudflared в compose будет с network_mode: host, смогу я в ingress service писать http://ghost:2368 по имени контейнера?

claude: нет. host network кладёт контейнер в netns хоста, compose-овый dns туда не достаёт.

варианта два:
а) оставить cloudflared на compose bridge, и как-то дотянуться до sshd на хосте (сложнее — или пробрасывать sshd в контейнер или ставить сайдкар)
б) cloudflared на host network, а ghost публиковать на 127.0.0.1:2368. тогда всё адресуется через localhost.

(б) чище. sshd и так на localhost:22 сидит, ingress единообразный.

---

me: делаю б. что там со scope токена, какие конкретно пермишены нужны?

claude: account-scoped token:

- Cloudflare Tunnel: Edit (account)
- Access: Apps and Policies: Edit (account)
- DNS: Edit (zone)
- Zone: Read (zone)

плюс если zero trust команда ещё не инициализирована — нужно один раз зайти на one.dash.cloudflare.com под этим аккаунтом, иначе access эндпоинты будут 400-ить. бесплатный план подходит.

---

me: хетзнеровский firewall — как сделать полностью deny-all-inbound политику через hcloud cli?

claude: создать и залить пустой массив правил:

hcloud firewall create --name mything
hcloud firewall replace-rules mything --rules-file <(echo '[]')

у хетзнера дефолт и так "нет inbound правил — значит закрыто". но replace-rules с [] идемпотентен, и если кто-то потом в дашборде правило добавит — прогон скрипта снова затрёт.

---

me: спасибо. последнее — cloud-init. хочу чтобы compose файл читал env из отдельного .env файла, оба через write_files прописываются. это сработает?

claude: да. пишешь оба файла через write_files с permissions 0600 для .env и 0644 для compose.yml. в runcmd потом:

cd /opt/ghost && docker compose --env-file .env up -d

докер подставит переменные в ${...} внутри compose.yml во время парсинга. единственное — в compose.yml не используй переменные для имён сервисов или ключей, только для значений.

---

me: ага, у меня как раз так. пошёл писать.
