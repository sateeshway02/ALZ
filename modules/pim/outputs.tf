output "platform_admins_group_id"  { value = azuread_group.platform_admins.object_id }
output "platform_readers_group_id" { value = azuread_group.platform_readers.object_id }
