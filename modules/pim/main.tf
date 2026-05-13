################################################################################
# Module: pim
# Privileged Identity Management — Just-In-Time RBAC for platform roles.
# Break-glass accounts are excluded from MFA/CA but monitored via Sentinel.
################################################################################

data "azurerm_client_config" "current" {}

# ── PIM eligibility for Global Admin / Owner ──────────────────────────────────
resource "azurerm_pim_eligible_role_assignment" "platform_owner" {
  for_each = toset(var.platform_admin_object_ids)

  scope              = var.root_mg_id
  role_definition_id = data.azurerm_role_definition.owner.id
  principal_id       = each.value
  justification      = "Platform administrator — JIT Owner access via PIM"

  schedule {
    start_date_time = var.pim_schedule_start
    expiration {
      duration_hours = 8
    }
  }

  ticket {
    number = "PLATFORM-BOOTSTRAP"
    system = "ServiceNow"
  }
}

data "azurerm_role_definition" "owner" {
  name  = "Owner"
  scope = var.root_mg_id
}

data "azurerm_role_definition" "contributor" {
  name  = "Contributor"
  scope = var.root_mg_id
}

# ── PIM policy — require MFA + justification + approval ──────────────────────
resource "azurerm_role_management_policy" "owner_policy" {
  scope              = var.root_mg_id
  role_definition_id = data.azurerm_role_definition.owner.id

  active_assignment_rules {
    require_multifactor_authentication = true
    require_justification              = true
    expiration_required                = true
    expire_after                       = "P180D"
  }

  eligible_assignment_rules {
    require_multifactor_authentication = false
    require_justification              = false
    expiration_required                = true
    expire_after                       = "P365D"
  }

  activation_rules {
    maximum_duration                   = "PT8H"
    require_approval                   = true
    require_justification              = true
    require_multifactor_authentication = true
    require_ticket_info                = true

    approval_stage {
      primary_approver {
        object_id = var.pim_approver_group_id
        type      = "group"
      }
    }
  }

  notification_rules {
    active_assignments {
      admin_notifications {
        notification_level    = "All"
        default_recipients    = true
        additional_recipients = var.security_notification_emails
      }
    }
    eligible_assignments {
      admin_notifications {
        notification_level    = "All"
        default_recipients    = true
        additional_recipients = var.security_notification_emails
      }
    }
    eligible_activations {
      admin_notifications {
        notification_level    = "All"
        default_recipients    = true
        additional_recipients = var.security_notification_emails
      }
      approver_notifications {
        notification_level    = "All"
        default_recipients    = true
        additional_recipients = var.security_notification_emails
      }
    }
  }
}

# ── Break-glass — permanent Owner (no PIM), monitored via Sentinel ────────────
resource "azurerm_role_assignment" "break_glass_owner" {
  for_each = var.break_glass_object_ids

  scope                = var.root_mg_id
  role_definition_name = "Owner"
  principal_id         = each.value
  description          = "Break glass account — permanent Owner, monitored by Sentinel watchlist."
}

# ── Entra ID group for platform administrators ─────────────────────────────────
resource "azuread_group" "platform_admins" {
  display_name     = "${upper(var.org)}-Platform-Administrators"
  security_enabled = true
  mail_enabled     = false
  description      = "Members receive JIT Owner access via PIM."

  members = var.platform_admin_object_ids
}

resource "azuread_group" "platform_readers" {
  display_name     = "${upper(var.org)}-Platform-Readers"
  security_enabled = true
  mail_enabled     = false
  description      = "Read-only access to platform resources."

  members = var.platform_reader_object_ids
}
