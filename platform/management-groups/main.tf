################################################################################
# Platform Layer: Management Groups
# Deploy order: 1 — must run before all other layers.
# State: management-groups container in tfstate storage account.
################################################################################

terraform {
  required_version = ">= 1.9.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.14" }
    azuread = { source = "hashicorp/azuread", version = "~> 3.0" }
  }

  backend "azurerm" {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01" # Created by bootstrap
    storage_account_name = "" # Set via -backend-config or CI/CD env var
    container_name       = "management-groups"
    key                  = "management-groups.tfstate"
    use_oidc             = true # Workload Identity Federation (GitHub Actions)
  }
}

provider "azurerm" {
  features {}
  use_oidc = true
}

provider "azuread" {
  use_oidc = true
}

module "management_groups" {
  source = "../../modules/management-groups"

  org                          = "dey"
  connectivity_subscription_id = var.connectivity_subscription_id
  identity_subscription_id     = var.identity_subscription_id
  management_subscription_id   = var.management_subscription_id
}

# ── Outputs consumed by downstream layers ─────────────────────────────────────
output "root_mg_id"         { value = module.management_groups.root_mg_id }
output "platform_mg_id"     { value = module.management_groups.platform_mg_id }
output "connectivity_mg_id" { value = module.management_groups.connectivity_mg_id }
output "identity_mg_id"     { value = module.management_groups.identity_mg_id }
output "management_mg_id"   { value = module.management_groups.management_mg_id }
output "landingzones_mg_id" { value = module.management_groups.landingzones_mg_id }
output "corp_mg_id"         { value = module.management_groups.corp_mg_id }
output "sandbox_mg_id"      { value = module.management_groups.sandbox_mg_id }
output "env_mg_ids"         { value = module.management_groups.env_mg_ids }
