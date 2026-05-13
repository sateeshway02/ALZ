variable "org"          { type = string }
variable "env"          { type = string }
variable "region_short" { type = string }
variable "location"     { type = string }
variable "tags"         { type = map(string) }

variable "hub_address_prefix" {
  description = "CIDR for the vWAN virtual hub (e.g. 10.0.0.0/23)."
  type        = string
}

variable "bastion_vnet_cidr"   { type = string }
variable "bastion_subnet_cidr" { type = string }

variable "log_analytics_workspace_id" {
  description = "Resource ID of the central Log Analytics workspace."
  type        = string
}

variable "firewall_tls_cert_secret_id" {
  description = "Key Vault secret ID for the Firewall TLS inspection certificate."
  type        = string
}

variable "vpn_bgp_asn" {
  description = "BGP ASN for the VPN Gateway (IPsec-over-ExpressRoute)."
  type        = number
  default     = 65515
}

variable "vpn_bgp_peer_ip_0" {
  description = "Custom BGP peer IP for VPN Gateway instance 0."
  type        = string
  default     = "169.254.21.1"
}

variable "vpn_bgp_peer_ip_1" {
  description = "Custom BGP peer IP for VPN Gateway instance 1."
  type        = string
  default     = "169.254.21.5"
}
