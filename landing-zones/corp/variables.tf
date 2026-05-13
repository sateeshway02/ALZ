variable "workload_subscription_id"   { type = string }
variable "tfstate_storage_account_name" { type = string }
variable "alz_platform_sp_object_id"    { type = string }

variable "workload_name" {
  description = "Short workload identifier (e.g. finance, hr, education-portal)."
  type        = string
}

variable "environment" {
  description = "Environment tier: prd, qa, uat, stg, dev, tst, sbx."
  type        = string
  validation {
    condition     = contains(["prd", "qa", "uat", "stg", "dev", "tst", "sbx"], var.environment)
    error_message = "Environment must be one of: prd, qa, uat, stg, dev, tst, sbx."
  }
}

variable "location" {
  type    = string
  default = "northeurope"
  validation {
    condition     = contains(["northeurope", "westeurope"], var.location)
    error_message = "Only northeurope and westeurope are permitted (GDPR)."
  }
}

variable "spoke_address_space" {
  description = "CIDR for this spoke VNet."
  type        = string
}

variable "subnets" {
  description = "Map of subnet name → config."
  type = map(object({
    cidr                    = string
    private_endpoint_subnet = bool
    delegation = optional(object({
      name                    = string
      service_delegation_name = string
      actions                 = list(string)
    }))
  }))
  default = {
    AppSubnet = {
      cidr                    = "" # Override in tfvars
      private_endpoint_subnet = false
      delegation              = null
    }
    PrivateEndpointSubnet = {
      cidr                    = "" # Override in tfvars
      private_endpoint_subnet = true
      delegation              = null
    }
  }
}

variable "workload_admin_object_ids"       { type = list(string); default = [] }
variable "workload_contributor_object_ids" { type = list(string); default = [] }
variable "workload_reader_object_ids"      { type = list(string); default = [] }

variable "monthly_budget_eur" {
  description = "Monthly Azure spend budget in EUR."
  type        = number
  default     = 5000
}

variable "budget_alert_emails" {
  type    = map(string)
  default = { "platform-team" = "platform@education.gov.ie" }
}

variable "tags" {
  type = map(string)
  default = {
    ManagedBy          = "Terraform"
    CostCenter         = "WORKLOAD"
    Owner              = "workload-team"
    DataClassification = "Internal"
    Repo               = "https://github.com/sateeshway02/alz"
  }
}
