variable "org"          { type = string }
variable "env"          { type = string }
variable "region_short" { type = string }
variable "location"     { type = string }
variable "tags"         { type = map(string) }

variable "private_dns_zones" {
  description = "List of Private DNS zone names to create."
  type        = list(string)
}

variable "identity_vnet_id" {
  description = "Resource ID of the Identity VNet where DNS zones are linked."
  type        = string
}

variable "spoke_vnet_ids" {
  description = "Map of spoke key → VNet resource ID to link DNS zones to."
  type        = map(string)
  default     = {}
}

variable "dns_inbound_subnet_id" {
  description = "Subnet ID for the DNS Private Resolver inbound endpoint."
  type        = string
}

variable "dns_outbound_subnet_id" {
  description = "Subnet ID for the DNS Private Resolver outbound endpoint."
  type        = string
}

variable "on_premises_dns_domains" {
  description = "Map of on-premises DNS domain → list of DNS server IPs to forward to."
  type        = map(list(string))
  default     = {}
}
