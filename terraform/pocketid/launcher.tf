# Raccourcis de la page « Mes applications » de Pocket ID (page d'accueil du homelab) pour les
# apps sans OIDC natif. Aucune URL de retour : ces clients ne permettent aucune connexion.

locals {
  launcher_icons = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png"

  launcher_apps = {
    # Derrière Tinyauth : visibles seulement pour le groupe <service>-access
    radarr   = { name = "Radarr", host = "radarr.lan", group = "radarr" }
    sonarr   = { name = "Sonarr", host = "sonarr.lan", group = "sonarr" }
    prowlarr = { name = "Prowlarr", host = "prowlarr.lan", group = "prowlarr" }
    glances  = { name = "Glances", host = "glances.lan", group = "glances" }
    # Login local, visibles pour tous les comptes
    jellyfin = { name = "Jellyfin", host = "jellyfin", group = null }
    seerr    = { name = "Seerr", host = "seerr", group = null }
  }
}

resource "pocketid_client" "launcher" {
  for_each            = local.launcher_apps
  name                = each.value.name
  client_id           = each.key
  launch_url          = "https://${each.value.host}.${var.domain_base}"
  logo_url            = "${local.launcher_icons}/${each.key}.png"
  is_public           = true
  callback_urls       = []
  allowed_user_groups = each.value.group == null ? null : [pocketid_group.forward_auth[each.value.group].id]
}
