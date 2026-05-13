variable "management_subscription_id" {
  description = "Subscription ID for the Management platform subscription."
  type        = string
}

variable "tenant_domain" {
  description = "Primary Entra ID tenant domain (e.g. education.gov.ie)."
  type        = string
}

variable "pipeline_runner_ips" {
  description = "List of GitHub Actions / Azure DevOps hosted runner IPs allowed to access Terraform state storage."
  type        = list(string)
  default     = []
}

variable "break_glass_passwords" {
  description = "Map of break-glass account key to initial password. Rotate immediately after bootstrap."
  type        = map(string)
  sensitive   = true
  default     = {}
}
