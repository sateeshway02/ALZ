variable "org"          { type = string }
variable "env"          { type = string }
variable "region_short" { type = string }
variable "location"     { type = string }
variable "tags"         { type = map(string) }

variable "defender_plans" {
  description = "Map of Defender resource type to plan config."
  type = map(object({
    subplan = optional(string)
  }))
  default = {
    "VirtualMachines"       = { subplan = "P2" }
    "SqlServers"            = { subplan = null }
    "AppServices"           = { subplan = null }
    "StorageAccounts"       = { subplan = "DefenderForStorageV2" }
    "SqlServerVirtualMachines" = { subplan = null }
    "KubernetesService"     = { subplan = null }
    "ContainerRegistry"     = { subplan = null }
    "KeyVaults"             = { subplan = "PerKeyVault" }
    "Dns"                   = { subplan = null }
    "Arm"                   = { subplan = "PerSubscription" }
    "OpenSourceRelationalDatabases" = { subplan = null }
    "Containers"            = { subplan = null }
    "CosmosDbs"             = { subplan = null }
    "Api"                   = { subplan = "P1" }
  }
}

variable "security_contact_email" { type = string; default = "security@education.gov.ie" }
variable "security_contact_phone" { type = string; default = "+353-1-XXXXXXX" }

variable "management_resource_group_name" { type = string }
variable "sentinel_logic_app_id"          { type = string; default = "" }
variable "defender_scope_ids"             { type = list(string); default = [] }
variable "vm_resource_ids"                { type = map(string); default = {} }
