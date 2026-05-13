variable "org"          { type = string }
variable "env"          { type = string }
variable "region_short" { type = string }
variable "location"     { type = string }
variable "tags"         { type = map(string) }
variable "root_mg_id"   { type = string }

variable "private_endpoint_subnet_id"      { type = string }
variable "monitor_private_dns_zone_ids"    { type = list(string); default = [] }

variable "security_alert_emails" {
  description = "Map of label → email address for security alert notifications."
  type        = map(string)
  default     = { "security-team" = "security@education.gov.ie" }
}
