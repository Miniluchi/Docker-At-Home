# openGym : OIDC natif, seule porte d'entrée (OIDC_ONLY) ; accès réservé à opengym-access.

resource "pocketid_group" "opengym" {
  name          = "opengym-access"
  friendly_name = "openGym"
}

resource "pocketid_client" "opengym" {
  name                = "openGym"
  client_id           = "opengym"
  launch_url          = "https://gym.lan.${var.domain_base}"
  logo_url            = "${local.launcher_icons}/opengym.png"
  callback_urls       = ["https://gym.lan.${var.domain_base}/api/oidc/callback"]
  allowed_user_groups = [pocketid_group.opengym.id]
}

resource "local_sensitive_file" "opengym_env" {
  filename        = "${path.module}/generated/opengym.env"
  file_permission = "0600"
  content         = <<-EOT
    OIDC_ISSUER=https://id.${var.domain_base}
    OIDC_CLIENT_ID=${pocketid_client.opengym.client_id}
    OIDC_CLIENT_SECRET=${pocketid_client.opengym.client_secret}
    OIDC_ALLOWED_GROUPS=${pocketid_group.opengym.name}
  EOT
}
