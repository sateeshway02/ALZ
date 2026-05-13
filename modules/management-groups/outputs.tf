output "root_mg_id"            { value = azurerm_management_group.root.id }
output "platform_mg_id"        { value = azurerm_management_group.platform.id }
output "connectivity_mg_id"    { value = azurerm_management_group.connectivity.id }
output "identity_mg_id"        { value = azurerm_management_group.identity.id }
output "management_mg_id"      { value = azurerm_management_group.management.id }
output "landingzones_mg_id"    { value = azurerm_management_group.landingzones.id }
output "corp_mg_id"            { value = azurerm_management_group.corp.id }
output "online_mg_id"          { value = azurerm_management_group.online.id }
output "sandbox_mg_id"         { value = azurerm_management_group.sandbox.id }
output "decommissioned_mg_id"  { value = azurerm_management_group.decommissioned.id }
output "env_mg_ids"            { value = { for k, v in azurerm_management_group.env : k => v.id } }
