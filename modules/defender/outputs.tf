output "defender_plan_ids" { value = { for k, v in azurerm_security_center_subscription_pricing.plans : k => v.id } }
