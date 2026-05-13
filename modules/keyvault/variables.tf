variable "org"          { type = string }
variable "env"          { type = string }
variable "region_short" { type = string }
variable "location"     { type = string }
variable "tags"         { type = map(string) }
variable "purpose"      { type = string; description = "Logical purpose label (e.g. platform, sentinel, app)." }

variable "private_endpoint_subnet_id"    { type = string }
variable "keyvault_private_dns_zone_id"  { type = string }
variable "log_analytics_workspace_id"    { type = string }

variable "platform_sp_object_id"         { type = string }
variable "platform_admin_object_ids"     { type = list(string); default = [] }
variable "workload_reader_object_ids"    { type = list(string); default = [] }
