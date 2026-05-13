output "resource_group_name"        { value = azurerm_resource_group.dns.name }
output "private_dns_zone_ids"       { value = { for k, v in azurerm_private_dns_zone.zones : k => v.id } }
output "dns_resolver_id"            { value = azurerm_private_dns_resolver.main.id }
output "dns_resolver_inbound_ip"    { value = azurerm_private_dns_resolver_inbound_endpoint.main.ip_configurations[0].private_ip_address }
output "dns_forwarding_ruleset_id"  { value = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id }
