################################################################################
# Platform Layer: Identity
# Deploy order: 4 — after connectivity (needs virtual_hub_id).
# Manages: Identity VNet, Private DNS Zones, DNS Resolver, PIM, Key Vault.
################################################################################

terraform {
  required_version = ">= 1.9.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.14" }
    azuread = { source = "hashicorp/azuread", version = "~> 3.0" }
  }

  backend "azurerm" {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = ""
    container_name       = "identity-neu"
    key                  = "identity.tfstate"
    use_oidc             = true
  }
}

provider "azurerm" {
  features {}
  use_oidc        = true
  subscription_id = var.identity_subscription_id
}

provider "azuread" { use_oidc = true }

data "azurerm_client_config" "current" {}

# ── Remote state dependencies ─────────────────────────────────────────────────
data "terraform_remote_state" "connectivity" {
  backend = "azurerm"
  config = {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = var.tfstate_storage_account_name
    container_name       = "connectivity-neu"
    key                  = "connectivity.tfstate"
    use_oidc             = true
  }
}

data "terraform_remote_state" "management" {
  backend = "azurerm"
  config = {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = var.tfstate_storage_account_name
    container_name       = "management"
    key                  = "management.tfstate"
    use_oidc             = true
  }
}

# ── Identity VNet ─────────────────────────────────────────────────────────────
module "identity_network" {
  source = "../../modules/identity"

  org          = "dey"
  env          = "plt"
  region_short = "neu"
  location     = "northeurope"
  tags         = var.tags

  address_space            = "10.0.4.0/24"
  pe_subnet_cidr           = "10.0.4.0/27"
  dns_inbound_subnet_cidr  = "10.0.4.32/28"
  dns_outbound_subnet_cidr = "10.0.4.48/28"
  virtual_hub_id           = data.terraform_remote_state.connectivity.outputs.neu_virtual_hub_id
}

# ── Private DNS Zones ─────────────────────────────────────────────────────────
module "dns" {
  source = "../../modules/dns"

  org          = "dey"
  env          = "plt"
  region_short = "neu"
  location     = "northeurope"
  tags         = var.tags

  private_dns_zones      = local.private_dns_zones
  identity_vnet_id       = module.identity_network.vnet_id
  dns_inbound_subnet_id  = module.identity_network.dns_inbound_subnet_id
  dns_outbound_subnet_id = module.identity_network.dns_outbound_subnet_id

  on_premises_dns_domains = var.on_premises_dns_domains
  spoke_vnet_ids          = {} # Populated dynamically as spokes are created

  depends_on = [module.identity_network]
}

# ── PIM + Break-glass ─────────────────────────────────────────────────────────
module "pim" {
  source = "../../modules/pim"

  org        = "dey"
  root_mg_id = var.root_mg_id

  platform_admin_object_ids  = var.platform_admin_object_ids
  platform_reader_object_ids = var.platform_reader_object_ids
  break_glass_object_ids     = var.break_glass_object_ids
  pim_approver_group_id      = var.pim_approver_group_id
}

# ── Identity Key Vault ────────────────────────────────────────────────────────
module "identity_keyvault" {
  source = "../../modules/keyvault"

  org          = "dey"
  env          = "plt"
  region_short = "neu"
  location     = "northeurope"
  tags         = var.tags
  purpose      = "identity"

  private_endpoint_subnet_id   = module.identity_network.pe_subnet_id
  keyvault_private_dns_zone_id = module.dns.private_dns_zone_ids["privatelink.vaultcore.azure.net"]
  log_analytics_workspace_id   = data.terraform_remote_state.management.outputs.log_analytics_workspace_id

  platform_sp_object_id     = var.alz_platform_sp_object_id
  platform_admin_object_ids = var.platform_admin_object_ids

  depends_on = [module.dns]
}

locals {
  private_dns_zones = [
    "privatelink.blob.core.windows.net",
    "privatelink.file.core.windows.net",
    "privatelink.queue.core.windows.net",
    "privatelink.table.core.windows.net",
    "privatelink.dfs.core.windows.net",
    "privatelink.vaultcore.azure.net",
    "privatelink.database.windows.net",
    "privatelink.documents.azure.com",
    "privatelink.azurecr.io",
    "privatelink.azurewebsites.net",
    "privatelink.servicebus.windows.net",
    "privatelink.eventhub.windows.net",
    "privatelink.azure-automation.net",
    "privatelink.monitor.azure.com",
    "privatelink.ods.opinsights.azure.com",
    "privatelink.oms.opinsights.azure.com",
    "privatelink.agentsvc.azure-automation.net",
    "privatelink.search.windows.net",
  ]
}

# ── Outputs ───────────────────────────────────────────────────────────────────
output "identity_vnet_id"             { value = module.identity_network.vnet_id }
output "dns_resolver_inbound_ip"      { value = module.dns.dns_resolver_inbound_ip }
output "private_dns_zone_ids"         { value = module.dns.private_dns_zone_ids }
output "identity_keyvault_id"         { value = module.identity_keyvault.key_vault_id }
output "platform_admins_group_id"     { value = module.pim.platform_admins_group_id }
output "platform_readers_group_id"    { value = module.pim.platform_readers_group_id }
