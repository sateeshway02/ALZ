variable "org" {
  description = "Short organisation code used in all resource names (e.g. dey)."
  type        = string
}

variable "connectivity_subscription_id" {
  description = "Subscription ID for the Connectivity platform subscription."
  type        = string
}

variable "identity_subscription_id" {
  description = "Subscription ID for the Identity platform subscription."
  type        = string
}

variable "management_subscription_id" {
  description = "Subscription ID for the Management platform subscription."
  type        = string
}

variable "environment_management_groups" {
  description = "Map of environment key → display name for corp landing zone tiers."
  type        = map(string)
  default = {
    prd = "Production"
    qa  = "QA"
    uat = "UAT"
    stg = "Staging"
    dev = "Development"
    tst = "Test"
    sbx = "Sandbox Workloads"
  }
}
