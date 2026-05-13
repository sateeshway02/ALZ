variable "org"        { type = string }
variable "root_mg_id" { type = string }

variable "platform_admin_object_ids" {
  description = "Object IDs of users who get PIM-eligible Owner access."
  type        = list(string)
}

variable "platform_reader_object_ids" {
  description = "Object IDs of users who get permanent Reader access."
  type        = list(string)
  default     = []
}

variable "break_glass_object_ids" {
  description = "Map of break-glass key → Entra ID object ID (permanent Owner, no PIM)."
  type        = map(string)
}

variable "pim_approver_group_id" {
  description = "Entra ID Group object ID whose members can approve PIM activations."
  type        = string
}

variable "pim_schedule_start" {
  description = "ISO 8601 datetime for PIM eligibility start."
  type        = string
  default     = "2025-01-01T00:00:00Z"
}

variable "security_notification_emails" {
  description = "Additional email recipients for PIM alert notifications."
  type        = list(string)
  default     = ["security@education.gov.ie"]
}
