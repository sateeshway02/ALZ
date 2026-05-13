output "vnet_id"           { value = azurerm_virtual_network.spoke.id }
output "vnet_name"         { value = azurerm_virtual_network.spoke.name }
output "subnet_ids"        { value = { for k, v in azurerm_subnet.subnets : k => v.id } }
output "nsg_ids"           { value = { for k, v in azurerm_network_security_group.subnets : k => v.id } }
output "resource_group_name" { value = azurerm_resource_group.spoke.name }
output "resource_group_id"   { value = azurerm_resource_group.spoke.id }
