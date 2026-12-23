terraform {
  # >= 1.7 : blocs `import` avec `for_each` (imports conditionnels, voir imports.tf).
  required_version = ">= 1.7"

  required_providers {
    radarr = {
      source  = "devopsarr/radarr"
      version = "~> 2.3"
    }
    sonarr = {
      source  = "devopsarr/sonarr"
      version = "~> 3.4"
    }
    prowlarr = {
      source  = "devopsarr/prowlarr"
      version = "~> 3.2"
    }
    # API REST générique : réglages absents des providers devopsarr (UI Radarr).
    restapi = {
      source  = "Mastercard/restapi"
      version = "~> 3.0"
    }
  }
}

# URL internes (nom de conteneur sur traefik_net), jamais les URL publiques
# Traefik (interceptées par le Forward Auth Tinyauth).
provider "radarr" {
  url     = var.radarr_url
  api_key = var.radarr_api_key
}

provider "sonarr" {
  url     = var.sonarr_url
  api_key = var.sonarr_api_key
}

provider "prowlarr" {
  url     = var.prowlarr_url
  api_key = var.prowlarr_api_key
}

provider "restapi" {
  alias                = "radarr"
  uri                  = var.radarr_url
  write_returns_object = true

  headers = {
    "X-Api-Key"    = var.radarr_api_key
    "Content-Type" = "application/json"
  }
}
