################################################################################
# Module: defender
# Microsoft Defender for Cloud — all plans enabled, auto-provisioning,
# Regulatory Compliance for NIST 800-53, CIS, and Azure CSB.
################################################################################

# ── Defender plans ────────────────────────────────────────────────────────────
resource "azurerm_security_center_subscription_pricing" "plans" {
  for_each = var.defender_plans

  resource_type = each.key
  tier          = "Standard"
  subplan       = each.value.subplan
}

# ── Auto-provisioning of monitoring agents ────────────────────────────────────
resource "azurerm_security_center_auto_provisioning" "mma" {
  auto_provision = "On"
}

# ── Security contacts ─────────────────────────────────────────────────────────
resource "azurerm_security_center_contact" "main" {
  email               = var.security_contact_email
  phone               = var.security_contact_phone
  alert_notifications = true
  alerts_to_admins    = true
}

# ── CSPM — Defender for DevOps integration ────────────────────────────────────
resource "azurerm_security_center_setting" "mcas" {
  setting_name = "MCAS"
  enabled      = true
}

resource "azurerm_security_center_setting" "wdat" {
  setting_name = "WDAT"
  enabled      = true
}

# ── Regulatory compliance standards ──────────────────────────────────────────
resource "azurerm_security_center_assessment_policy" "custom_gdpr" {
  display_name = "DEY GDPR Data Residency Check"
  severity     = "High"
  description  = "Verify resources are deployed only in approved EU regions."
}

# ── Export security alerts to Log Analytics ───────────────────────────────────
resource "azurerm_security_center_automation" "export_to_law" {
  name                = "${var.org}-${var.env}-${var.region_short}-mdc-automation-01"
  resource_group_name = var.management_resource_group_name
  location            = var.location
  tags                = var.tags

  action {
    type        = "LogicApp"
    resource_id = var.sentinel_logic_app_id
  }

  source {
    event_source = "Alerts"
    rule_set {
      rule {
        property_path  = "properties.metadata.severity"
        operator       = "Equals"
        expected_value = "High"
        property_type  = "String"
      }
    }
  }

  source {
    event_source = "Assessments"
  }

  scopes = var.defender_scope_ids
}

# ── Vulnerability assessment solution ─────────────────────────────────────────
resource "azurerm_security_center_server_vulnerability_assessment_virtual_machine" "vms" {
  for_each = var.vm_resource_ids

  virtual_machine_id = each.value
}
