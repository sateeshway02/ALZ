################################################################################
# Module: monitoring
# Central Log Analytics Workspace, Azure Monitor, Automation Account.
# GDPR: 90-day retention, data stays in EU regions.
################################################################################

resource "azurerm_resource_group" "monitoring" {
  name     = "${var.org}-${var.env}-${var.region_short}-rg-monitoring-01"
  location = var.location
  tags     = var.tags
}

# ── Log Analytics Workspace ───────────────────────────────────────────────────
resource "azurerm_log_analytics_workspace" "main" {
  name                            = "${var.org}-${var.env}-${var.region_short}-law-01"
  resource_group_name             = azurerm_resource_group.monitoring.name
  location                        = azurerm_resource_group.monitoring.location
  sku                             = "PerGB2018"
  retention_in_days               = 90
  internet_ingestion_enabled      = false # Private Link only
  internet_query_enabled          = false

  identity { type = "SystemAssigned" }
  tags = var.tags
}

# ── Log Analytics solutions ───────────────────────────────────────────────────
resource "azurerm_log_analytics_solution" "solutions" {
  for_each = toset([
    "SecurityInsights",  # Microsoft Sentinel
    "AgentHealthAssessment",
    "AntiMalware",
    "ChangeTracking",
    "Updates",
    "VMInsights",
    "ContainerInsights",
  ])

  solution_name         = each.key
  location              = azurerm_resource_group.monitoring.location
  resource_group_name   = azurerm_resource_group.monitoring.name
  workspace_resource_id = azurerm_log_analytics_workspace.main.id
  workspace_name        = azurerm_log_analytics_workspace.main.name

  plan {
    publisher = "Microsoft"
    product   = "OMSGallery/${each.key}"
  }
}

# ── Automation Account (for Update Management, runbooks) ──────────────────────
resource "azurerm_automation_account" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-aa-01"
  resource_group_name = azurerm_resource_group.monitoring.name
  location            = azurerm_resource_group.monitoring.location
  sku_name            = "Basic"
  public_network_access_enabled = false

  identity { type = "SystemAssigned" }
  tags = var.tags
}

resource "azurerm_log_analytics_linked_service" "automation" {
  resource_group_name = azurerm_resource_group.monitoring.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  read_access_id      = azurerm_automation_account.main.id
}

# ── Action group for security alerts ──────────────────────────────────────────
resource "azurerm_monitor_action_group" "security" {
  name                = "${var.org}-${var.env}-${var.region_short}-ag-security-01"
  resource_group_name = azurerm_resource_group.monitoring.name
  short_name          = "sec-alerts"
  tags                = var.tags

  dynamic "email_receiver" {
    for_each = var.security_alert_emails
    content {
      name                    = "email-${email_receiver.key}"
      email_address           = email_receiver.value
      use_common_alert_schema = true
    }
  }
}

# ── Activity log alert — privileged role assignment ───────────────────────────
resource "azurerm_monitor_activity_log_alert" "role_assignment" {
  name                = "${var.org}-${var.env}-${var.region_short}-ala-role-assignment-01"
  resource_group_name = azurerm_resource_group.monitoring.name
  scopes              = [var.root_mg_id]
  description         = "Alert on Owner/User Access Administrator role assignments."
  tags                = var.tags

  criteria {
    category       = "Administrative"
    operation_name = "Microsoft.Authorization/roleAssignments/write"
  }

  action {
    action_group_id = azurerm_monitor_action_group.security.id
  }
}

# ── Alert: Policy compliance degradation ──────────────────────────────────────
resource "azurerm_monitor_activity_log_alert" "policy_write" {
  name                = "${var.org}-${var.env}-${var.region_short}-ala-policy-write-01"
  resource_group_name = azurerm_resource_group.monitoring.name
  scopes              = [var.root_mg_id]
  description         = "Alert when policy definitions or assignments are modified."
  tags                = var.tags

  criteria {
    category       = "Administrative"
    operation_name = "Microsoft.Authorization/policyAssignments/write"
  }

  action {
    action_group_id = azurerm_monitor_action_group.security.id
  }
}

# ── Private endpoint for Log Analytics ───────────────────────────────────────
resource "azurerm_monitor_private_link_scope" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-ampls-01"
  resource_group_name = azurerm_resource_group.monitoring.name
  tags                = var.tags
}

resource "azurerm_monitor_private_link_scoped_service" "law" {
  name                = "law-scoped-service"
  resource_group_name = azurerm_resource_group.monitoring.name
  scope_name          = azurerm_monitor_private_link_scope.main.name
  linked_resource_id  = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_private_endpoint" "ampls" {
  name                = "${var.org}-${var.env}-${var.region_short}-pe-ampls-01"
  resource_group_name = azurerm_resource_group.monitoring.name
  location            = azurerm_resource_group.monitoring.location
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "ampls-psc"
    private_connection_resource_id = azurerm_monitor_private_link_scope.main.id
    is_manual_connection           = false
    subresource_names              = ["azuremonitor"]
  }

  dynamic "private_dns_zone_group" {
    for_each = length(var.monitor_private_dns_zone_ids) > 0 ? [1] : []
    content {
      name                 = "ampls-dns-zone-group"
      private_dns_zone_ids = var.monitor_private_dns_zone_ids
    }
  }
}
