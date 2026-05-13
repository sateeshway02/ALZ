################################################################################
# Module: keyvault
# Platform Key Vault — RBAC mode, private endpoint only, purge protection.
# Zero Trust: no public network access, Entra ID RBAC only (no access policies).
################################################################################

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "kv" {
  name     = "${var.org}-${var.env}-${var.region_short}-rg-keyvault-01"
  location = var.location
  tags     = var.tags
}

resource "azurerm_key_vault" "main" {
  name                            = "${var.org}-${var.env}-${var.region_short}-kv-${var.purpose}-01"
  resource_group_name             = azurerm_resource_group.kv.name
  location                        = azurerm_resource_group.kv.location
  tenant_id                       = data.azurerm_client_config.current.tenant_id
  sku_name                        = "premium" # HSM-backed for platform secrets
  enable_rbac_authorization       = true       # No legacy access policies
  enabled_for_disk_encryption     = var.purpose == "platform" ? true : false
  enabled_for_deployment          = false
  enabled_for_template_deployment = false
  purge_protection_enabled        = true
  soft_delete_retention_days      = 90
  public_network_access_enabled   = false # Private endpoint only

  network_acls {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }

  tags = var.tags
}

# ── Private endpoint for Key Vault ────────────────────────────────────────────
resource "azurerm_private_endpoint" "kv" {
  name                = "${var.org}-${var.env}-${var.region_short}-pe-kv-${var.purpose}-01"
  resource_group_name = azurerm_resource_group.kv.name
  location            = azurerm_resource_group.kv.location
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "kv-${var.purpose}-psc"
    private_connection_resource_id = azurerm_key_vault.main.id
    is_manual_connection           = false
    subresource_names              = ["vault"]
  }

  private_dns_zone_group {
    name                 = "kv-dns-zone-group"
    private_dns_zone_ids = [var.keyvault_private_dns_zone_id]
  }
}

# ── RBAC assignments ──────────────────────────────────────────────────────────

# Platform SP: Key Vault Secrets Officer (can read/write secrets, not purge)
resource "azurerm_role_assignment" "platform_sp" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.platform_sp_object_id
}

# Platform team: Key Vault Administrator
resource "azurerm_role_assignment" "platform_admins" {
  for_each = toset(var.platform_admin_object_ids)

  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = each.value
}

# Workload identities: Key Vault Secrets User (read-only)
resource "azurerm_role_assignment" "workload_readers" {
  for_each = toset(var.workload_reader_object_ids)

  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = each.value
}

# ── Diagnostic settings ───────────────────────────────────────────────────────
resource "azurerm_monitor_diagnostic_setting" "kv" {
  name                       = "kv-diag-to-law"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log { category = "AuditEvent" }
  enabled_log { category = "AzurePolicyEvaluationDetails" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ── Resource lock ─────────────────────────────────────────────────────────────
resource "azurerm_management_lock" "kv" {
  name       = "lock-keyvault-${var.purpose}"
  scope      = azurerm_key_vault.main.id
  lock_level = "CanNotDelete"
  notes      = "Platform Key Vault — deletion blocked."
}
