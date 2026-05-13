################################################################################
# ALZ Bootstrap — one-time execution under a Global Admin / Owner account
# Creates: state storage, ALZ service principal, break-glass accounts
# Run ONCE manually: terraform -chdir=bootstrap apply
################################################################################

terraform {
  required_version = ">= 1.9.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.14" }
    azuread = { source = "hashicorp/azuread", version = "~> 3.0" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
  }
  # Bootstrap uses local state — after apply, migrate to the created backend
  backend "local" {}
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy               = false
      recover_soft_deleted_key_vaults            = true
      purge_soft_deleted_secrets_on_destroy      = false
    }
    resource_group { prevent_deletion_if_contains_resources = true }
  }
  subscription_id = var.management_subscription_id
}

provider "azuread" {}

# ── Data sources ──────────────────────────────────────────────────────────────
data "azurerm_client_config" "current" {}
data "azuread_client_config" "current" {}

# ── Random suffix for globally unique names ───────────────────────────────────
resource "random_id" "suffix" {
  byte_length = 3
}

locals {
  suffix    = lower(random_id.suffix.hex)
  org       = "dey"
  env       = "plt"
  tags = {
    ManagedBy       = "Terraform"
    CostCenter      = "PLATFORM"
    Owner           = "platform-team"
    Environment     = "platform"
    DataClassification = "Restricted"
    Repo            = "https://github.com/sateeshway02/alz"
  }
}

# ── Resource group for platform state ─────────────────────────────────────────
resource "azurerm_resource_group" "tfstate" {
  name     = "${local.org}-${local.env}-neu-rg-tfstate-01"
  location = "northeurope"
  tags     = local.tags
}

# ── Storage account for Terraform remote state ────────────────────────────────
resource "azurerm_storage_account" "tfstate" {
  name                            = "${local.org}${local.env}neutfstate${local.suffix}"
  resource_group_name             = azurerm_resource_group.tfstate.name
  location                        = azurerm_resource_group.tfstate.location
  account_tier                    = "Standard"
  account_replication_type        = "GRS" # Geo-redundant for DR
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  https_traffic_only_enabled      = true
  shared_access_key_enabled       = false # Entra ID auth only

  blob_properties {
    versioning_enabled  = true
    change_feed_enabled = true
    delete_retention_policy { days = 90 }
    container_delete_retention_policy { days = 90 }
  }

  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
    # Add pipeline runner IPs / private endpoint in production
    ip_rules       = var.pipeline_runner_ips
  }

  identity { type = "SystemAssigned" }
  tags = local.tags
}

# Diagnostic lock — prevent accidental deletion
resource "azurerm_management_lock" "tfstate_storage" {
  name       = "lock-tfstate-storage"
  scope      = azurerm_storage_account.tfstate.id
  lock_level = "CanNotDelete"
  notes      = "Terraform state — deletion blocked by ALZ bootstrap lock"
}

# ── Containers per platform layer ─────────────────────────────────────────────
resource "azurerm_storage_container" "layers" {
  for_each = toset([
    "management-groups",
    "policy",
    "connectivity-neu",
    "connectivity-weu",
    "identity-neu",
    "identity-weu",
    "management",
    "landingzones",
  ])

  name                  = each.key
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"
}

# ── ALZ platform service principal ────────────────────────────────────────────
resource "azuread_application" "alz_platform" {
  display_name = "${upper(local.org)}-ALZ-Platform-SP"
  owners       = [data.azuread_client_config.current.object_id]
}

resource "azuread_service_principal" "alz_platform" {
  client_id = azuread_application.alz_platform.client_id
  owners    = [data.azuread_client_config.current.object_id]
}

resource "azuread_application_federated_identity_credential" "github" {
  application_id = azuread_application.alz_platform.id
  display_name   = "github-actions-alz"
  description    = "Workload Identity Federation — GitHub Actions ALZ pipeline"
  audiences      = ["api://AzureADTokenExchange"]
  issuer         = "https://token.actions.githubusercontent.com"
  subject        = "repo:sateeshway02/alz:ref:refs/heads/main"
}

# ── Break-glass accounts ──────────────────────────────────────────────────────
resource "azuread_user" "break_glass" {
  for_each = {
    "bg-01" = "breakglass-01@${var.tenant_domain}"
    "bg-02" = "breakglass-02@${var.tenant_domain}"
  }

  user_principal_name   = each.value
  display_name          = "Break Glass Account ${each.key}"
  mail_nickname         = "breakglass-${each.key}"
  password              = var.break_glass_passwords[each.key]
  force_password_change = false

  # Excluded from Conditional Access — managed via named location policy
}

# ── Outputs consumed by all downstream layers ─────────────────────────────────
output "tfstate_storage_account_name" {
  value = azurerm_storage_account.tfstate.name
}
output "tfstate_resource_group_name" {
  value = azurerm_resource_group.tfstate.name
}
output "alz_platform_sp_client_id" {
  value = azuread_application.alz_platform.client_id
}
output "alz_platform_sp_object_id" {
  value = azuread_service_principal.alz_platform.object_id
}
output "break_glass_object_ids" {
  value     = { for k, v in azuread_user.break_glass : k => v.object_id }
  sensitive = true
}
