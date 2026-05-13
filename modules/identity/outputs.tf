output "vnet_id"                  { value = azurerm_virtual_network.identity.id }
output "vnet_name"                { value = azurerm_virtual_network.identity.name }
output "pe_subnet_id"             { value = azurerm_subnet.pe.id }
output "dns_inbound_subnet_id"    { value = azurerm_subnet.dns_inbound.id }
output "dns_outbound_subnet_id"   { value = azurerm_subnet.dns_outbound.id }
output "resource_group_name"      { value = azurerm_resource_group.identity.name }
output "resource_group_id"        { value = azurerm_resource_group.identity.id }
