variable "identity_subscription_id"     { type = string }
variable "tfstate_storage_account_name"  { type = string }
variable "root_mg_id"                    { type = string }
variable "alz_platform_sp_object_id"     { type = string }
variable "platform_admin_object_ids"     { type = list(string) }
variable "platform_reader_object_ids"    { type = list(string); default = [] }
variable "pim_approver_group_id"         { type = string }

variable "break_glass_object_ids" {
  type      = map(string)
  sensitive = true
}

variable "on_premises_dns_domains" {
  description = "Map of on-premises DNS domain suffix → list of DNS server IPs."
  type        = map(list(string))
  default     = {}
}

variable "tags" {
  type = map(string)
  default = {
    ManagedBy          = "Terraform"
    CostCenter         = "PLATFORM"
    Owner              = "platform-team"
    Environment        = "platform"
    DataClassification = "Restricted"
    Repo               = "https://github.com/sateeshway02/alz"
  }
}
