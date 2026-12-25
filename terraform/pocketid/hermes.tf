# Hermes natif (Webapp de la gateway, routée par traefik-dynamic.yml) : client public PKCE
# (Hermes ne gère pas les client secrets). Public via Cloudflare Tunnel (hermes.<domaine>) ;
# le callback .lan reste jusqu'à validation (rollback). Hermes ne vérifie pas les groupes :
# seul allowed_user_groups filtre.

resource "pocketid_group" "hermes" {
  name          = "hermes-access"
  friendly_name = "Hermes"
}

resource "pocketid_client" "hermes" {
  name         = "Hermes"
  client_id    = "hermes"
  launch_url   = "https://hermes.${var.domain_base}"
  logo_url     = "${local.launcher_icons}/hermes.png"
  is_public    = true
  pkce_enabled = true
  callback_urls = [
    "https://hermes.${var.domain_base}/auth/callback",
    "https://hermes.lan.${var.domain_base}/auth/callback",
  ]
  allowed_user_groups = [pocketid_group.hermes.id]
}
