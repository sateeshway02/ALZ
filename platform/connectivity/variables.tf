variable "connectivity_subscription_id"  { type = string }
variable "tfstate_storage_account_name"   { type = string }
variable "firewall_tls_cert_secret_id_neu"{ type = string }
variable "firewall_tls_cert_secret_id_weu"{ type = string }

variable "tags" {
  type = map(string)
  default = {
    ManagedBy          = "Terraform"
    CostCenter         = "PLATFORM"
    Owner              = "platform-team"
    Environment        = "platform"
    DataClassification = "Internal"
    Repo               = "https://github.com/sateeshway02/alz"
  }
}
