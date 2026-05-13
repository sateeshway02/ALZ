output "key_vault_id"            { value = azurerm_key_vault.main.id }
output "key_vault_name"          { value = azurerm_key_vault.main.name }
output "key_vault_uri"           { value = azurerm_key_vault.main.vault_uri }
output "resource_group_name"     { value = azurerm_resource_group.kv.name }
output "private_endpoint_ip"     { value = azurerm_private_endpoint.kv.private_service_connection[0].private_ip_address }
