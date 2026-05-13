variable "org"          { type = string }
variable "env"          { type = string }
variable "region_short" { type = string }
variable "location"     { type = string }
variable "workload"     { type = string; description = "Short workload identifier (e.g. corp, identity)." }
variable "tags"         { type = map(string) }
variable "address_space" { type = string; description = "Spoke VNet CIDR." }

variable "custom_dns_servers" {
  type    = list(string)
  default = []
  description = "DNS server IPs (Private DNS Resolver inbound endpoint IPs)."
}

variable "subnets" {
  description = "Map of subnet name to config."
  type = map(object({
    cidr                    = string
    private_endpoint_subnet = bool
    delegation = optional(object({
      name                    = string
      service_delegation_name = string
      actions                 = list(string)
    }))
  }))
}

variable "firewall_private_ip"  { type = string }
variable "virtual_hub_id"        { type = string }

variable "network_watcher_name"         { type = string }
variable "network_watcher_rg"           { type = string }
variable "flow_log_storage_account_id"  { type = string }
variable "log_analytics_workspace_id"   { type = string }
variable "log_analytics_workspace_guid" { type = string }
