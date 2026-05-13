################################################################################
# Landing Zone: Corp (Internal-facing)
# Deploys a spoke VNet for a corp workload subscription.
# Inherits policies from landingzones-mg → corp-mg → <env>-mg.
# Terraform is called once per subscription/environment combination.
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
    container_name       = "landingzones"
    key                  = "" # Set per workload: e.g. "corp-prd-01.tfstate"
    use_oidc             = true
  }
}

provider "azurerm" {
  features {
    key_vault { purge_soft_delete_on_destroy = false }
    resource_group { prevent_deletion_if_contains_resources = true }
  }
  use_oidc        = true
  subscription_id = var.workload_subscription_id
}

provider "azuread" { use_oidc = true }

data "azurerm_client_config" "current" {}

# ── Remote state — platform outputs ──────────────────────────────────────────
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

data "terraform_remote_state" "identity" {
  backend = "azurerm"
  config = {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = var.tfstate_storage_account_name
    container_name       = "identity-neu"
    key                  = "identity.tfstate"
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

locals {
  env_short    = var.environment
  region_short = var.location == "northeurope" ? "neu" : "weu"
  workload_key = "${var.workload_name}-${local.env_short}"

  tags = merge(var.tags, {
    Environment = var.environment
    Workload    = var.workload_name
    Region      = var.location
  })
}

# ── Network Watcher (must exist in subscription) ──────────────────────────────
resource "azurerm_resource_group" "network_watcher" {
  name     = "NetworkWatcherRG"
  location = var.location
  tags     = local.tags
}

resource "azurerm_network_watcher" "main" {
  name                = "dey-${local.env_short}-${local.region_short}-nw-01"
  resource_group_name = azurerm_resource_group.network_watcher.name
  location            = var.location
  tags                = local.tags
}

# ── Flow log storage account ──────────────────────────────────────────────────
resource "azurerm_resource_group" "flowlogs" {
  name     = "dey-${local.env_short}-${local.region_short}-rg-flowlogs-01"
  location = var.location
  tags     = local.tags
}

resource "azurerm_storage_account" "flowlogs" {
  name                            = "dey${local.env_short}${local.region_short}flow${substr(var.workload_name, 0, 5)}"
  resource_group_name             = azurerm_resource_group.flowlogs.name
  location                        = azurerm_resource_group.flowlogs.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  https_traffic_only_enabled      = true
  shared_access_key_enabled       = false

  tags = local.tags
}

# ── Spoke network ─────────────────────────────────────────────────────────────
module "spoke" {
  source = "../../modules/networking/spoke"

  org          = "dey"
  env          = local.env_short
  region_short = local.region_short
  location     = var.location
  workload     = var.workload_name
  tags         = local.tags

  address_space       = var.spoke_address_space
  custom_dns_servers  = [data.terraform_remote_state.identity.outputs.dns_resolver_inbound_ip]
  firewall_private_ip = data.terraform_remote_state.connectivity.outputs.neu_firewall_private_ip
  virtual_hub_id      = data.terraform_remote_state.connectivity.outputs.neu_virtual_hub_id

  subnets = var.subnets

  network_watcher_name         = azurerm_network_watcher.main.name
  network_watcher_rg           = azurerm_resource_group.network_watcher.name
  flow_log_storage_account_id  = azurerm_storage_account.flowlogs.id
  log_analytics_workspace_id   = data.terraform_remote_state.management.outputs.log_analytics_workspace_id
  log_analytics_workspace_guid = data.terraform_remote_state.management.outputs.log_analytics_workspace_guid

  depends_on = [azurerm_network_watcher.main]
}

# ── Workload Key Vault ────────────────────────────────────────────────────────
module "workload_keyvault" {
  source = "../../modules/keyvault"

  org          = "dey"
  env          = local.env_short
  region_short = local.region_short
  location     = var.location
  tags         = local.tags
  purpose      = var.workload_name

  private_endpoint_subnet_id   = module.spoke.subnet_ids["PrivateEndpointSubnet"]
  keyvault_private_dns_zone_id = data.terraform_remote_state.identity.outputs.private_dns_zone_ids["privatelink.vaultcore.azure.net"]
  log_analytics_workspace_id   = data.terraform_remote_state.management.outputs.log_analytics_workspace_id

  platform_sp_object_id     = var.alz_platform_sp_object_id
  platform_admin_object_ids = var.workload_admin_object_ids
  workload_reader_object_ids = var.workload_reader_object_ids

  depends_on = [module.spoke]
}

# ── Workload RBAC groups ──────────────────────────────────────────────────────
resource "azuread_group" "workload_owners" {
  display_name     = "DEY-${upper(var.workload_name)}-${upper(local.env_short)}-Owners"
  security_enabled = true
  mail_enabled     = false
  members          = var.workload_admin_object_ids
}

resource "azuread_group" "workload_contributors" {
  display_name     = "DEY-${upper(var.workload_name)}-${upper(local.env_short)}-Contributors"
  security_enabled = true
  mail_enabled     = false
  members          = var.workload_contributor_object_ids
}

resource "azurerm_role_assignment" "workload_owners" {
  scope                = "/subscriptions/${var.workload_subscription_id}"
  role_definition_name = "Owner"
  principal_id         = azuread_group.workload_owners.object_id
}

resource "azurerm_role_assignment" "workload_contributors" {
  scope                = "/subscriptions/${var.workload_subscription_id}"
  role_definition_name = "Contributor"
  principal_id         = azuread_group.workload_contributors.object_id
}

# ── Budget alert ──────────────────────────────────────────────────────────────
resource "azurerm_consumption_budget_subscription" "workload" {
  name            = "dey-${local.env_short}-${var.workload_name}-budget"
  subscription_id = "/subscriptions/${var.workload_subscription_id}"
  amount          = var.monthly_budget_eur
  time_grain      = "Monthly"

  time_period {
    start_date = "${formatdate("YYYY-MM", timestamp())}−01T00:00:00Z"
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThan"
    threshold_type = "Forecasted"
    contact_emails = values(var.budget_alert_emails)
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = values(var.budget_alert_emails)
  }
}

# ── Outputs ───────────────────────────────────────────────────────────────────
output "spoke_vnet_id"            { value = module.spoke.vnet_id }
output "spoke_subnet_ids"         { value = module.spoke.subnet_ids }
output "workload_keyvault_id"     { value = module.workload_keyvault.key_vault_id }
output "workload_owners_group_id" { value = azuread_group.workload_owners.object_id }
