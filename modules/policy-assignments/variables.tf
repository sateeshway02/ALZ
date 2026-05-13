variable "root_mg_id"         { type = string }
variable "landingzones_mg_id" { type = string }
variable "sandbox_mg_id"      { type = string }
variable "alz_platform_sp_object_id" { type = string }

variable "mandatory_tag_names" {
  type    = list(string)
  default = ["CostCenter", "Owner", "Environment", "DataClassification", "Repo"]
}
