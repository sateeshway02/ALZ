variable "management_subscription_id"    { type = string }
variable "tfstate_storage_account_name"  { type = string }
variable "alz_platform_sp_object_id"     { type = string }

variable "mandatory_tag_names" {
  type    = list(string)
  default = ["CostCenter", "Owner", "Environment", "DataClassification", "Repo"]
}
