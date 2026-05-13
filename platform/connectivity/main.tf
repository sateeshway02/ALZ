################################################################################
# Platform Layer: Connectivity  (North Europe primary + West Europe secondary)
# Deploy order: 3 — after management groups.
# Manages: vWAN, Virtual Hubs, Azure Firewall, ExpressRoute GW, VPN GW, Bastion.
# Active-Active: both regions deployed from the same root module.
################################################################################

terraform {
  required_version = ">= 1.9.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.14" }
  }

  backend "azurerm" {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = ""
    container_name       = "connectivity-neu"
    key                  = "connectivity.tfstate"
    use_oidc             = true
  }
}

# Primary region provider
provider "azurerm" {
  alias           = "neu"
  features        { key_vault { purge_soft_delete_on_destroy = false } }
  use_oidc        = true
  subscription_id = var.connectivity_subscription_id
}

# Secondary region provider
provider "azurerm" {
  alias           = "weu"
  features        { key_vault { purge_soft_delete_on_destroy = false } }
  use_oidc        = true
  subscription_id = var.connectivity_subscription_id
}

# Default provider (required for non-aliased resources)
provider "azurerm" {
  features {}
  use_oidc        = true
  subscription_id = var.connectivity_subscription_id
}

# ── Remote state ──────────────────────────────────────────────────────────────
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

# ── North Europe vWAN ─────────────────────────────────────────────────────────
module "connectivity_neu" {
  source = "../../modules/networking/vwan"
  providers = { azurerm = azurerm.neu }

  org          = "dey"
  env          = "plt"
  region_short = "neu"
  location     = "northeurope"
  tags         = merge(var.tags, { Region = "northeurope" })

  hub_address_prefix          = "10.0.0.0/23"
  bastion_vnet_cidr           = "10.0.2.0/24"
  bastion_subnet_cidr         = "10.0.2.0/27"
  log_analytics_workspace_id  = data.terraform_remote_state.management.outputs.log_analytics_workspace_id
  firewall_tls_cert_secret_id = var.firewall_tls_cert_secret_id_neu
}

# ── West Europe vWAN ──────────────────────────────────────────────────────────
module "connectivity_weu" {
  source = "../../modules/networking/vwan"
  providers = { azurerm = azurerm.weu }

  org          = "dey"
  env          = "plt"
  region_short = "weu"
  location     = "westeurope"
  tags         = merge(var.tags, { Region = "westeurope" })

  hub_address_prefix          = "10.1.0.0/23"
  bastion_vnet_cidr           = "10.1.2.0/24"
  bastion_subnet_cidr         = "10.1.2.0/27"
  log_analytics_workspace_id  = data.terraform_remote_state.management.outputs.log_analytics_workspace_id
  firewall_tls_cert_secret_id = var.firewall_tls_cert_secret_id_weu
}

# ── Outputs ───────────────────────────────────────────────────────────────────
output "neu_vwan_id"              { value = module.connectivity_neu.vwan_id }
output "neu_virtual_hub_id"       { value = module.connectivity_neu.virtual_hub_id }
output "neu_firewall_id"          { value = module.connectivity_neu.firewall_id }
output "neu_firewall_private_ip"  { value = module.connectivity_neu.firewall_private_ip }
output "weu_vwan_id"              { value = module.connectivity_weu.vwan_id }
output "weu_virtual_hub_id"       { value = module.connectivity_weu.virtual_hub_id }
output "weu_firewall_id"          { value = module.connectivity_weu.firewall_id }
output "weu_firewall_private_ip"  { value = module.connectivity_weu.firewall_private_ip }
