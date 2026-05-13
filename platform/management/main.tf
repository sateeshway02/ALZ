################################################################################
# Platform Layer: Management
# Deploy order: 3 (parallel with connectivity) — after management groups.
# Manages: Log Analytics, Sentinel, Defender for Cloud, Automation Account.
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
    container_name       = "management"
    key                  = "management.tfstate"
    use_oidc             = true
  }
}

provider "azurerm" {
  features {}
  use_oidc        = true
  subscription_id = var.management_subscription_id
}

provider "azuread" { use_oidc = true }

data "azurerm_client_config" "current" {}

data "terraform_remote_state" "management_groups" {
  backend = "azurerm"
  config = {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = var.tfstate_storage_account_name
    container_name       = "management-groups"
    key                  = "management-groups.tfstate"
    use_oidc             = true
  }
}

# ── Management VNet (for private endpoints to LAW/Sentinel) ───────────────────
resource "azurerm_resource_group" "mgmt_network" {
  name     = "dey-plt-neu-rg-network-mgmt-01"
  location = "northeurope"
  tags     = var.tags
}

resource "azurerm_virtual_network" "mgmt" {
  name                = "dey-plt-neu-vnet-mgmt-01"
  resource_group_name = azurerm_resource_group.mgmt_network.name
  location            = azurerm_resource_group.mgmt_network.location
  address_space       = ["10.0.5.0/24"]
  tags                = var.tags
}

resource "azurerm_subnet" "mgmt_pe" {
  name                 = "PrivateEndpointSubnet"
  resource_group_name  = azurerm_resource_group.mgmt_network.name
  virtual_network_name = azurerm_virtual_network.mgmt.name
  address_prefixes     = ["10.0.5.0/27"]
  private_endpoint_network_policies = "Disabled"
}

# ── Central Log Analytics + Sentinel ─────────────────────────────────────────
module "monitoring" {
  source = "../../modules/monitoring"

  org          = "dey"
  env          = "plt"
  region_short = "neu"
  location     = "northeurope"
  tags         = var.tags
  root_mg_id   = data.terraform_remote_state.management_groups.outputs.root_mg_id

  private_endpoint_subnet_id   = azurerm_subnet.mgmt_pe.id
  monitor_private_dns_zone_ids = var.monitor_private_dns_zone_ids
  security_alert_emails        = var.security_alert_emails
}

module "sentinel" {
  source = "../../modules/sentinel"

  log_analytics_workspace_name      = module.monitoring.log_analytics_workspace_name
  log_analytics_resource_group_name = module.monitoring.resource_group_name
  tenant_id                         = data.azurerm_client_config.current.tenant_id
  management_subscription_id        = var.management_subscription_id

  depends_on = [module.monitoring]
}

# ── Defender for Cloud (per subscription — run in each subscription) ──────────
module "defender" {
  source = "../../modules/defender"

  org          = "dey"
  env          = "plt"
  region_short = "neu"
  location     = "northeurope"
  tags         = var.tags

  management_resource_group_name = module.monitoring.resource_group_name
  defender_scope_ids             = ["/subscriptions/${var.management_subscription_id}"]
}

# ── Platform Key Vault (management subscription) ──────────────────────────────
module "platform_keyvault" {
  source = "../../modules/keyvault"

  org          = "dey"
  env          = "plt"
  region_short = "neu"
  location     = "northeurope"
  tags         = var.tags
  purpose      = "platform"

  private_endpoint_subnet_id   = azurerm_subnet.mgmt_pe.id
  keyvault_private_dns_zone_id = var.keyvault_private_dns_zone_id
  log_analytics_workspace_id   = module.monitoring.log_analytics_workspace_id

  platform_sp_object_id      = var.alz_platform_sp_object_id
  platform_admin_object_ids  = var.platform_admin_object_ids
}

# ── Outputs ───────────────────────────────────────────────────────────────────
output "log_analytics_workspace_id"   { value = module.monitoring.log_analytics_workspace_id }
output "log_analytics_workspace_name" { value = module.monitoring.log_analytics_workspace_name }
output "log_analytics_workspace_guid" { value = module.monitoring.log_analytics_workspace_guid }
output "platform_keyvault_id"         { value = module.platform_keyvault.key_vault_id }
output "platform_keyvault_uri"        { value = module.platform_keyvault.key_vault_uri }
output "mgmt_vnet_id"                 { value = azurerm_virtual_network.mgmt.id }
output "mgmt_pe_subnet_id"            { value = azurerm_subnet.mgmt_pe.id }
