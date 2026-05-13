output "resource_group_name"             { value = azurerm_resource_group.monitoring.name }
output "log_analytics_workspace_id"      { value = azurerm_log_analytics_workspace.main.id }
output "log_analytics_workspace_name"    { value = azurerm_log_analytics_workspace.main.name }
output "log_analytics_workspace_guid"    { value = azurerm_log_analytics_workspace.main.workspace_id }
output "log_analytics_primary_key"       { value = azurerm_log_analytics_workspace.main.primary_shared_key; sensitive = true }
output "automation_account_id"           { value = azurerm_automation_account.main.id }
output "security_action_group_id"        { value = azurerm_monitor_action_group.security.id }
