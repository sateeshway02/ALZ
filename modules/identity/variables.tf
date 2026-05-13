variable "org"          { type = string }
variable "env"          { type = string }
variable "region_short" { type = string }
variable "location"     { type = string }
variable "tags"         { type = map(string) }

variable "address_space"           { type = string }
variable "pe_subnet_cidr"          { type = string }
variable "dns_inbound_subnet_cidr" { type = string }
variable "dns_outbound_subnet_cidr"{ type = string }
variable "virtual_hub_id"          { type = string }
