variable "management_subscription_id"   { type = string }
variable "tfstate_storage_account_name"  { type = string }
variable "alz_platform_sp_object_id"     { type = string }
variable "platform_admin_object_ids"     { type = list(string); default = [] }
variable "keyvault_private_dns_zone_id"  { type = string; default = "" }
variable "monitor_private_dns_zone_ids"  { type = list(string); default = [] }

variable "security_alert_emails" {
  type    = map(string)
  default = { "security-team" = "security@education.gov.ie" }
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
