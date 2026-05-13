################################################################################
# Module: management-groups
# Creates the full DEY ALZ Management Group hierarchy under the Tenant Root.
# Ref: https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-management-groups
################################################################################

# ── Intermediate Root ─────────────────────────────────────────────────────────
resource "azurerm_management_group" "root" {
  name         = "${var.org}-root-mg"
  display_name = "${upper(var.org)} Landing Zone Root"
}

# ── Platform ──────────────────────────────────────────────────────────────────
resource "azurerm_management_group" "platform" {
  name                       = "${var.org}-platform-mg"
  display_name               = "${upper(var.org)} Platform"
  parent_management_group_id = azurerm_management_group.root.id
}

resource "azurerm_management_group" "connectivity" {
  name                       = "${var.org}-connectivity-mg"
  display_name               = "Connectivity"
  parent_management_group_id = azurerm_management_group.platform.id
}

resource "azurerm_management_group" "identity" {
  name                       = "${var.org}-identity-mg"
  display_name               = "Identity"
  parent_management_group_id = azurerm_management_group.platform.id
}

resource "azurerm_management_group" "management" {
  name                       = "${var.org}-management-mg"
  display_name               = "Management"
  parent_management_group_id = azurerm_management_group.platform.id
}

# ── Landing Zones ─────────────────────────────────────────────────────────────
resource "azurerm_management_group" "landingzones" {
  name                       = "${var.org}-landingzones-mg"
  display_name               = "${upper(var.org)} Landing Zones"
  parent_management_group_id = azurerm_management_group.root.id
}

resource "azurerm_management_group" "corp" {
  name                       = "${var.org}-corp-mg"
  display_name               = "Corp (Internal)"
  parent_management_group_id = azurerm_management_group.landingzones.id
}

resource "azurerm_management_group" "online" {
  name                       = "${var.org}-online-mg"
  display_name               = "Online (Internet-facing)"
  parent_management_group_id = azurerm_management_group.landingzones.id
}

# ── Corp environment tiers ────────────────────────────────────────────────────
resource "azurerm_management_group" "env" {
  for_each = var.environment_management_groups

  name                       = "${var.org}-${each.key}-mg"
  display_name               = each.value
  parent_management_group_id = azurerm_management_group.corp.id
}

# ── Sandbox ───────────────────────────────────────────────────────────────────
resource "azurerm_management_group" "sandbox" {
  name                       = "${var.org}-sandbox-mg"
  display_name               = "Sandbox"
  parent_management_group_id = azurerm_management_group.root.id
}

# ── Decommissioned ────────────────────────────────────────────────────────────
resource "azurerm_management_group" "decommissioned" {
  name                       = "${var.org}-decommissioned-mg"
  display_name               = "Decommissioned"
  parent_management_group_id = azurerm_management_group.root.id
}

# ── Subscription associations ─────────────────────────────────────────────────
resource "azurerm_management_group_subscription_association" "platform" {
  for_each = {
    connectivity = var.connectivity_subscription_id
    identity     = var.identity_subscription_id
    management   = var.management_subscription_id
  }

  management_group_id = (
    each.key == "connectivity" ? azurerm_management_group.connectivity.id :
    each.key == "identity"     ? azurerm_management_group.identity.id :
    azurerm_management_group.management.id
  )
  subscription_id = each.value
}
