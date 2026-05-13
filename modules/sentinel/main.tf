################################################################################
# Module: sentinel
# Microsoft Sentinel — enabled on central LAW, data connectors, analytics rules,
# SOAR playbooks, and watchlists for Zero Trust incident response.
################################################################################

data "azurerm_log_analytics_workspace" "main" {
  name                = var.log_analytics_workspace_name
  resource_group_name = var.log_analytics_resource_group_name
}

# ── Enable Sentinel on the workspace ─────────────────────────────────────────
resource "azurerm_sentinel_log_analytics_workspace_onboarding" "main" {
  workspace_id                 = data.azurerm_log_analytics_workspace.main.id
  customer_managed_key_enabled = false
}

# ── Data connectors ───────────────────────────────────────────────────────────

resource "azurerm_sentinel_data_connector_azure_active_directory" "entra" {
  name                       = "EntraID-connector"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  tenant_id                  = var.tenant_id
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_data_connector_azure_advanced_threat_protection" "mdatp" {
  name                       = "MDA-connector"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  tenant_id                  = var.tenant_id
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_data_connector_microsoft_defender_advanced_threat_protection" "mde" {
  name                       = "MDE-connector"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  tenant_id                  = var.tenant_id
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_data_connector_azure_security_center" "mdc" {
  name                       = "MDC-connector"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  subscription_id            = var.management_subscription_id
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_data_connector_office_365" "o365" {
  name                       = "Office365-connector"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  tenant_id                  = var.tenant_id
  exchange_enabled           = true
  sharepoint_enabled         = true
  teams_enabled              = true
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_data_connector_threat_intelligence_taxii" "taxii" {
  name                       = "TAXII-ThreatIntel"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  display_name               = "DEY Threat Intelligence TAXII Feed"
  api_root_url               = var.taxii_api_root_url
  collection_id              = var.taxii_collection_id
  polling_frequency          = "OnceADay"
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

# ── Analytics rules (OOTB scheduled) ─────────────────────────────────────────

resource "azurerm_sentinel_alert_rule_scheduled" "impossible_travel" {
  name                       = "impossible-travel-detection"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  display_name               = "DEY - Impossible Travel / Suspicious Sign-in"
  severity                   = "High"
  enabled                    = true

  query = <<-KQL
    SigninLogs
    | where ResultType == 0
    | summarize
        Locations = make_set(Location),
        IPAddresses = make_set(IPAddress),
        count() by UserPrincipalName, bin(TimeGenerated, 1h)
    | where array_length(Locations) > 2
  KQL

  query_frequency = "PT1H"
  query_period    = "PT1H"
  trigger_operator  = "GreaterThan"
  trigger_threshold = 0

  incident_configuration {
    create_incident = true
    grouping {
      enabled                 = true
      lookback_duration       = "PT5H"
      reopen_closed_incidents = false
      entity_matching_method  = "Selected"
      by_entities             = ["Account"]
    }
  }

  entity_mapping {
    entity_type = "Account"
    field_mapping {
      identifier  = "FullName"
      column_name = "UserPrincipalName"
    }
  }

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_alert_rule_scheduled" "brute_force" {
  name                       = "brute-force-detection"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  display_name               = "DEY - Brute Force / Password Spray Detection"
  severity                   = "High"
  enabled                    = true

  query = <<-KQL
    SigninLogs
    | where ResultType != 0
    | summarize
        FailureCount = count(),
        IPAddresses  = make_set(IPAddress)
        by UserPrincipalName, bin(TimeGenerated, 30m)
    | where FailureCount > 10
  KQL

  query_frequency   = "PT30M"
  query_period      = "PT30M"
  trigger_operator  = "GreaterThan"
  trigger_threshold = 0

  incident_configuration {
    create_incident = true
    grouping {
      enabled                 = true
      lookback_duration       = "PT1H"
      reopen_closed_incidents = false
      entity_matching_method  = "Selected"
      by_entities             = ["Account"]
    }
  }

  entity_mapping {
    entity_type = "Account"
    field_mapping {
      identifier  = "FullName"
      column_name = "UserPrincipalName"
    }
  }

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

resource "azurerm_sentinel_alert_rule_scheduled" "privileged_role_assignment" {
  name                       = "privileged-role-assignment"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  display_name               = "DEY - Privileged Role Assignment Outside PIM"
  severity                   = "High"
  enabled                    = true

  query = <<-KQL
    AuditLogs
    | where OperationName == "Add member to role"
    | where TargetResources[0].modifiedProperties
      | mv-expand modifiedProperties = TargetResources[0].modifiedProperties
      | where modifiedProperties.displayName == "Role.DisplayName"
      | where modifiedProperties.newValue in ("Global Administrator","Privileged Role Administrator","User Access Administrator")
    | project TimeGenerated, InitiatedBy, TargetResources
  KQL

  query_frequency   = "PT5M"
  query_period      = "PT5M"
  trigger_operator  = "GreaterThan"
  trigger_threshold = 0

  incident_configuration {
    create_incident = true
    grouping {
      enabled                 = false
      lookback_duration       = "PT5M"
      reopen_closed_incidents = false
      entity_matching_method  = "AllEntities"
    }
  }

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}

# ── Watchlist — Break glass accounts ─────────────────────────────────────────
resource "azurerm_sentinel_watchlist" "break_glass" {
  name                       = "BreakGlassAccounts"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.main.id
  display_name               = "Break Glass Accounts"
  item_search_key            = "UPN"
  description                = "Break glass accounts — activity must be investigated immediately."
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.main]
}
