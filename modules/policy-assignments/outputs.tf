output "dey_baseline_assignment_id" { value = azurerm_management_group_policy_assignment.dey_baseline.id }
output "nist_assignment_id"         { value = azurerm_management_group_policy_assignment.nist_800_53.id }
output "cis_assignment_id"          { value = azurerm_management_group_policy_assignment.cis_azure.id }
output "csb_assignment_id"          { value = azurerm_management_group_policy_assignment.csb.id }
