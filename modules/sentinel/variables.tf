variable "log_analytics_workspace_name"       { type = string }
variable "log_analytics_resource_group_name"  { type = string }
variable "tenant_id"                          { type = string }
variable "management_subscription_id"         { type = string }

variable "taxii_api_root_url"  { type = string; default = "" }
variable "taxii_collection_id" { type = string; default = "" }
