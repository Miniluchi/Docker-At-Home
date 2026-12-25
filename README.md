# Docker At Home

Self-hosted Docker stack for home services, organised by functional profiles.

## 📁 Architecture

A single `docker-compose.yml` uses **profiles** to group services:

- **infrastructure** — Traefik, Tailscale, Arcane, Pocket ID, Tinyauth, CrowdSec
- **media** — Jellyfin, Seerr, Radarr, Sonarr, Prowlarr, qBittorrent + Gluetun, qui, Tracearr
- **devtools** — SonarQube, Pocket ID, Tinyauth
- **security** — CrowdSec
- **tools** — openGym, Pocket ID
- **all** — Every service

> The databases (Tracearr, SonarQube) start with their parent service.

### 🌐 Public vs private (Tailscale)

Only **Jellyfin**, **Seerr**, **Pocket ID**, **SonarQube** and **Hermes** are public (`*.${DOMAIN_BASE}`, CrowdSec in front), exclusively through a Cloudflare Tunnel: no port is open on the router. Hermes is additionally restricted by a Cloudflare WAF rule to the IPs of the `hermes_allow` list (work + home). Everything else lives on `*.lan.${DOMAIN_BASE}`, reachable only through the tailnet: a Tailscale sidecar shares Traefik's network namespace, so the node's `100.x` IP exposes Traefik `:443` to authorized devices. TLS uses a Let's Encrypt DNS-01 wildcard (Cloudflare provider), and SSO (Tinyauth Forward Auth, or native OIDC against Pocket ID where supported) stays on the private UIs as defense-in-depth. Full design, DNS plan and rollback: [`docs/acces-prive-tailscale.md`](docs/acces-prive-tailscale.md).

### 🛡️ Cloudflare Tunnel and real client IPs

`cloudflared` (remote-managed, token in `.env`) has a fixed IP `192.168.97.250` on `traefik_net`. Every public hostname is configured in the Zero Trust dashboard as `https://traefik:443` with **Match SNI to Host**. Traefik only trusts `X-Forwarded-For` from that IP (access logs for CrowdSec), and the bouncer reads `CF-Connecting-IP` from it.

## 🚀 Quick start

1. **Configuration**

   Secrets live in Proton Pass (vault `Docker-At-Home`); `.env.tpl` references them and generates `.env`:

   ```bash
   pass-cli login
   pass-cli inject -i .env.tpl -o .env --force
   ```

2. **Start everything**

   ```bash
   docker compose --profile all up -d
   ```

3. **Start a specific profile** (infrastructure first)

   ```bash
   docker compose --profile infrastructure up -d
   docker compose --profile media up -d
   ```

4. **Start several profiles at once**

   ```bash
   docker compose --profile infrastructure --profile media up -d
   ```

## 🛠️ Management

```bash
docker compose --profile all down
docker compose --profile media down

docker compose logs -f [service]
docker compose --profile media logs -f

docker compose restart [service]
docker compose --profile media restart
```

## ⚙️ Services

### 🏗️ infrastructure

- **Traefik** — Reverse proxy with automatic SSL (Let's Encrypt, DNS-01 via Cloudflare)
- **Tailscale** — Sidecar node `dah-proxy` sharing Traefik's netns; entry point of the private zone
- **Arcane** — Docker management UI (OIDC SSO via Pocket ID) and image updates: daily check + automatic digest updates (schedules set in the UI, *Settings → Automations*); infra (Traefik, Tailscale, CrowdSec, Pocket ID, Tinyauth, PostgreSQL, Gluetun, Arcane) is notify-only via the `com.getarcaneapp.arcane.updater=false` label ([getarcaneapp/arcane](https://github.com/getarcaneapp/arcane))
- **Pocket ID** — OIDC identity provider (passkeys), single user/group directory (SQLite); its *My apps* page is the landing page of the homelab
- **Tinyauth** — Traefik Forward Auth, login delegated to Pocket ID
- **CrowdSec** — Intrusion detection; feeds the Traefik bouncer middleware on the public routers

### 🎬 media

- **Jellyfin** — Media streaming server
- **Jellyseerr** — Media request interface for Jellyfin
- **Radarr** — Movie automation
- **Sonarr** — TV show automation
- **Prowlarr** — Indexer manager for Radarr/Sonarr
- **qBittorrent** — Torrent client, all traffic routed through Gluetun
- **qui** — Modern qBittorrent WebUI with native OIDC, plus a client proxy for external apps ([autobrr/qui](https://github.com/autobrr/qui))
- **Gluetun** — VPN client (WireGuard)
- **gluetun-qbt-watchdog** — Syncs Gluetun's forwarded port into qBittorrent and restarts it when the tunnel drops ([brunoorsolon/gluetun-qbt-watchdog](https://github.com/brunoorsolon/gluetun-qbt-watchdog))
- **Tracearr** — Jellyfin activity history and stats, OIDC via Pocket ID (TimescaleDB + Redis) ([connorgallopo/Tracearr](https://github.com/connorgallopo/Tracearr))
- **iSponsorBlockTV** — Skips/mutes YouTube ads and SponsorBlock segments on the Apple TV via the Lounge API ([dmunozv04/iSponsorBlockTV](https://github.com/dmunozv04/iSponsorBlockTV))

### 🧰 devtools

- **SonarQube** — Code quality / static analysis (dedicated PostgreSQL)
- **Pocket ID**, **Tinyauth** — see _infrastructure_

### 🛡️ security

- **CrowdSec** — Behaviour-based intrusion detection; blocks flagged IPs on the public routers (jellyfin/seerr/id/pdf)

### 🏋️ tools

- **openGym** — Workout and body-weight tracker, OIDC via Pocket ID, with an iPhone and Apple Watch app that syncs over the tailnet; `opengym-mcp` serves its MCP tools at `https://gym.lan.${DOMAIN_BASE}/mcp`, authenticated by a scoped token created in the app settings ([DuarteSantos8/openGym](https://github.com/DuarteSantos8/openGym))

## 📂 Media layout

Unified layout under `${MEDIA_PATH}`:

```
/srv/.../media/
├── downloads/
│   ├── movies/
│   └── tv/
├── movies/
└── tv/
```

**Recommended configuration**:

- Radarr → root folder: `/data/movies`
- Sonarr → root folder: `/data/tv`
- qBittorrent → downloads: `/data/downloads`
- Jellyfin → libraries: `/data/movies` and `/data/tv`

## 📺 iSponsorBlockTV (Apple TV pairing)

Pairing is required before the daemon can run — it exits while `devices` is empty. Auto-discovery (`--net=host`) is Linux-only, so pairing uses a TV code.

1. On the Apple TV: **YouTube app → Settings → Link with TV code** (leave that screen open).
2. On the Mac, run the wizard and paste the code:

```bash
docker compose run --rm isponsorblocktv setup-cli
```

3. Answer `n` to the API-key and channel-whitelist questions (whitelisting is the only feature needing a YouTube Data API key), then start it:

```bash
docker compose --profile media up -d isponsorblocktv
```

Settings live in `isponsorblocktv/config.json` (gitignored — it holds the pairing `screen_id`). Defaults: `mute_ads` and `skip_ads` enabled, SponsorBlock categories `sponsor`, `selfpromo`, `interaction`, `music_offtopic`. Also available: `intro`, `outro`, `preview`, `filler`, `hook`, `exclusive_access`.

Notes:

- YouTube rotates the pairing code format and revokes old `screen_id`s; re-run the wizard if skipping stops working. A warning is logged for the old 26-character format.
- Ad muting does not work when the Apple TV audio goes to a speaker over AirPlay.
- The first unskippable seconds of an ad still play (muted).

## 🔐 SSO with Pocket ID + Tinyauth

- **Pocket ID** (`https://id.${DOMAIN_BASE}`) — OIDC provider, passkey login, single source of users and groups. Admin created at `/setup` on first start.
- **Tinyauth** (`tinyauth.lan.${DOMAIN_BASE}`) — Forward Auth for apps without native SSO; it has no local users and redirects straight to Pocket ID.

### Forward Auth (Traefik → Tinyauth)

Gated on their private hostnames (`*.lan.${DOMAIN_BASE}`), each behind a dedicated **`<service>-access` group**:

`radarr`, `sonarr`, `prowlarr`, `tracearr`, `glances`

Routers use the `tinyauth@docker` middleware (`http://tinyauth:3000/api/auth/traefik`). Per-app rules are `TINYAUTH_APPS_<APP>_CONFIG_DOMAIN` / `_OAUTH_GROUPS` variables on the `tinyauth` service (no Docker socket). An app without a rule is open to any account allowed by the `tinyauth` client.

> **Arr services**: Radarr, Sonarr and Prowlarr have their internal auth disabled (`<AuthenticationMethod>External</AuthenticationMethod>`) and rely entirely on Tinyauth for their **web UI**. If Tinyauth or Pocket ID is down the UI is unreachable but secured.

### API routes outside Forward Auth

API clients send an API key, not a session, so Forward Auth would block them. A higher-priority router exposes each service's API path bypassing Tinyauth, on the private hostname:

| Service     | Router            | Rule                                          | Auth on the API                     |
| ----------- | ----------------- | --------------------------------------------- | ----------------------------------- |
| Radarr      | `radarr-api`      | `Host(radarr.lan.…) && PathPrefix(/api)`      | `X-Api-Key`                         |
| Sonarr      | `sonarr-api`      | `Host(sonarr.lan.…) && PathPrefix(/api)`      | `X-Api-Key`                         |
| Prowlarr    | `prowlarr-api`    | `Host(prowlarr.lan.…) && PathPrefix(/api)`    | `X-Api-Key`                         |

> `priority=100` makes the `/api` prefix win over the catch-all UI router. These routes stay reachable when Tinyauth is down.

> **qBittorrent** has no Traefik route: its UI is served by **qui** (`qui.lan.…`), and native clients (Helmarr) go through qui's client proxy (`/proxy/<key>`). qBittorrent stays reachable internally at `gluetun:8080`, so keep its WebUI auth **enabled**.

### Native OIDC

Issuer `https://id.${DOMAIN_BASE}` (discovery `/.well-known/openid-configuration`); add the `groups` scope where group claims are needed.

- **qui** — OIDC (fully managed by Terraform; built-in login disabled, access gated on the `qui-access` group)
- **Arcane** — OIDC (fully managed by Terraform; admin role and access gated on the `arcane-access` group)
- **Hermes** — native Hermes Agent on the Mac (gateway Webapp on `127.0.0.1:9120`, routed to `hermes.${DOMAIN_BASE}` by `traefik-dynamic.yml`, public through the Cloudflare Tunnel behind a WAF IP allowlist + CrowdSec); OIDC handled by Hermes (fully managed by Terraform; public PKCE client, no secret; access gated on the `hermes-access` group)
- **openGym** — OIDC (fully managed by Terraform; the only way to sign in, access gated on the `opengym-access` group; the first profile created becomes admin)
- **Seerr**, **Jellyfin** — local login (launcher shortcut only)
- **SonarQube** — local login (no SAML in Pocket ID)

> Pocket ID asks each user to consent once per client.

## 🧬 Infrastructure as Code (Terraform)

Two independent modules under `terraform/`:

- `terraform/pocketid/` — Pocket ID clients and groups (provider `pocket-id/pocketid`)
- `terraform/arr/` — Radarr / Sonarr / Prowlarr (providers `devopsarr/{radarr,sonarr,prowlarr}`)

### `terraform/pocketid/`

| File                                               | Purpose                                                                  |
| -------------------------------------------------- | ------------------------------------------------------------------------ |
| `providers.tf`, `variables.tf`, `terraform.tfvars` | Provider + connection (Pocket ID URL & API key, `domain_base`)           |
| `qui.tf`, `arcane.tf`, `tracearr.tf`, `hermes.tf`, `opengym.tf` | OIDC clients (+ `<app>-access` group, generated env file) |
| `launcher.tf`                                      | *My apps* shortcuts for apps without native OIDC (no callback URL, so they cannot sign anyone in) |
| `forward_auth.tf`                                  | `<service>-access` groups + the single `tinyauth` client (`generated/tinyauth.env`) |

`client_secret` is only readable at creation and lives in the state: keep `terraform.tfstate` out of git (it is).

**Usage** (from a container on `traefik_net`, the public URL is not reachable from the host):

```bash
cd terraform/pocketid
docker run --rm -it --network traefik_net -v "$PWD":/work -w /work \
  --entrypoint sh hashicorp/terraform:latest -c "terraform init && terraform apply"
```

> After `apply`, add users to the relevant **`<service>-access`** groups in Pocket ID, otherwise access is denied.

> The Pocket ID image runs as uid 65532: after restoring a `pocketid_data` backup, `chown 65532:65532` the volume before starting it. There is no downgrade from v3 to v2 other than restoring a v2 backup.

### `terraform/arr/`

Codifies the Radarr / Sonarr / Prowlarr configuration (quality settings, indexers, download clients, notifications). It talks to each service over its internal URL (container name on `traefik_net`) authenticated by API key. Requires **Terraform ≥ 1.7** (conditional `import` blocks with `for_each`).

| File                     | Purpose                                                                                                                                                       |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `providers.tf`, `variables.tf`, `terraform.tfvars` | Providers + connection (URLs, API keys, qBittorrent, paths)                                                                         |
| `locals.tf`              | TRaSH-style **custom formats** (MULTi/TRUEFRENCH/FRENCH favoured; VOSTFR/VFQ/unwanted blocked) with per-resolution scores                                       |
| `radarr.tf`, `sonarr.tf` | Root folder, qBittorrent download client, custom formats, quality profiles, recycle bin                                                                       |
| `prowlarr.tf`            | qBittorrent download client, Radarr/Sonarr applications                                                                                                        |
| `indexers.tf`            | Prowlarr Cardigann indexers (Generation-Free, C411, TR4KER, Nostradamus — disabled) — **adopted by import**, `enable` per indexer                  |
| `sync_profile.tf`        | Prowlarr sync profile (**minimum-seeders floor** for grabbing)                                                                                                 |
| `quality_definitions.tf` | TRaSH quality sizes (`min_size = 0` — custom formats do the filtering)                                                                                         |
| `imports.tf`             | Conditional imports — empty `*_import_id` ⇒ resource created; set ⇒ existing config adopted                                                                    |

**Usage**:

```bash
cd terraform/arr
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

> **Adopting an existing setup**: fill the `*_import_id` / `indexer_import_ids` values in `terraform.tfvars` so Terraform adopts the existing resources instead of creating duplicates. Leave them empty on a fresh server.

## 🔒 Security notes

- ✅ Private services reachable **only through the tailnet** (device identity = first auth layer)
- ✅ Centralised authentication, unified users/groups, passkeys, centralised auth logs
- ✅ CrowdSec + Traefik bouncer on the remaining public edge (jellyfin/seerr/id/pdf/hermes)
- ✅ Hermes (shell access to the Mac mini once signed in) only answers IPs from the Cloudflare `hermes_allow` list; on the move, go out through the Mac mini as Tailscale exit node
- ⚠️ **Single point of failure (assumed)**: if Pocket ID is down, every Forward Auth / OIDC **web UI** is inaccessible (Tinyauth too for Forward Auth); the `/api` routes stay up
- ⚠️ Arr **web UIs** (`AuthenticationMethod=External`) have no protection of their own without Tinyauth — mitigated by the tailnet boundary
- ⚠️ The `/api` routes (and qui's `/proxy/<key>`) bypass Tinyauth and rely on the tailnet + the service's own key/token. Keep those keys secret and qBittorrent's WebUI auth enabled.

**Recommendations**:

1. Monitor Pocket ID and Tinyauth (healthchecks are configured)
2. Back up the PostgreSQL databases regularly
3. Alert on Pocket ID downtime
4. Periodically test a full-stack startup

### Disabling internal auth on Arr services

Only possible by editing `config.xml` directly:

```xml
<AuthenticationMethod>External</AuthenticationMethod>
```

**Procedure**:

1. `docker compose stop radarr sonarr prowlarr`
2. Edit the `config.xml` files in the Docker volumes
3. `docker compose start radarr sonarr prowlarr`
