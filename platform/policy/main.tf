################################################################################
# Platform Layer: Policy
# Deploy order: 2 — after management groups.
# Assigns NIST 800-53, CIS, CSB initiatives + all custom DEY deny policies.
################################################################################

terraform {
  required_version = ">= 1.9.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.14" }
  }

  backend "azurerm" {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = ""
    container_name       = "policy"
    key                  = "policy.tfstate"
    use_oidc             = true
  }
}

provider "azurerm" {
  features {}
  use_oidc        = true
  subscription_id = var.management_subscription_id
}

# ── Remote state — management groups layer ────────────────────────────────────
data "terraform_remote_state" "management_groups" {
  backend = "azurerm"
  config = {
    resource_group_name  = "dey-plt-neu-rg-tfstate-01"
    storage_account_name = var.tfstate_storage_account_name
    container_name       = "management-groups"
    key                  = "management-groups.tfstate"
    use_oidc             = true
  }
}

module "policy" {
  source = "../../modules/policy-assignments"

  root_mg_id                = data.terraform_remote_state.management_groups.outputs.root_mg_id
  landingzones_mg_id        = data.terraform_remote_state.management_groups.outputs.landingzones_mg_id
  sandbox_mg_id             = data.terraform_remote_state.management_groups.outputs.sandbox_mg_id
  alz_platform_sp_object_id = var.alz_platform_sp_object_id
  mandatory_tag_names       = var.mandatory_tag_names
}

output "dey_baseline_assignment_id" { value = module.policy.dey_baseline_assignment_id }
output "nist_assignment_id"         { value = module.policy.nist_assignment_id }
output "cis_assignment_id"          { value = module.policy.cis_assignment_id }
