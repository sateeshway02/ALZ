################################################################################
# Module: policy-assignments
# Assigns Azure Policy initiatives and custom deny policies across the MG tree.
# Frameworks: NIST SP 800-53 Rev.5, CIS Azure Foundations v2.0, Azure CSB
################################################################################

# ── Custom policy definitions ─────────────────────────────────────────────────

resource "azurerm_policy_definition" "deny_public_ip" {
  name         = "deny-public-ip-creation"
  display_name = "DEY - Deny creation of Public IP addresses"
  description  = "Blocks creation of Public IP resources. Zero Trust: all ingress via Azure Firewall / Application Gateway in hub."
  mode         = "All"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Zero Trust Network" })

  policy_rule = jsonencode({
    if = {
      field  = "type"
      equals = "Microsoft.Network/publicIPAddresses"
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "deny_public_storage" {
  name         = "deny-storage-public-access"
  display_name = "DEY - Deny public access on Storage Accounts"
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Data Protection" })

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.Storage/storageAccounts" },
        { field = "Microsoft.Storage/storageAccounts/allowBlobPublicAccess", equals = "true" }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "require_https_storage" {
  name         = "require-https-storage"
  display_name = "DEY - Storage Accounts must enforce HTTPS-only"
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Data Protection" })

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.Storage/storageAccounts" },
        { field = "Microsoft.Storage/storageAccounts/supportsHttpsTrafficOnly", equals = "false" }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "require_tls12_storage" {
  name         = "require-tls12-storage"
  display_name = "DEY - Storage Accounts minimum TLS 1.2"
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Data Protection" })

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.Storage/storageAccounts" },
        {
          field    = "Microsoft.Storage/storageAccounts/minimumTlsVersion"
          notEquals = "TLS1_2"
        }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "deny_non_approved_regions" {
  name         = "deny-non-approved-regions"
  display_name = "DEY - Deny resources outside approved regions (GDPR)"
  description  = "GDPR data residency: only northeurope and westeurope permitted."
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Compliance" })

  parameters = jsonencode({
    allowedLocations = {
      type = "Array"
      metadata = {
        displayName = "Allowed locations"
        description = "List of permitted Azure regions."
        strongType  = "location"
      }
      defaultValue = ["northeurope", "westeurope", "global"]
    }
  })

  policy_rule = jsonencode({
    if = {
      allOf = [
        {
          field  = "location"
          notIn  = "[parameters('allowedLocations')]"
        },
        {
          field  = "location"
          notEquals = "global"
        }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "require_tags" {
  name         = "require-mandatory-tags"
  display_name = "DEY - Require mandatory resource tags"
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Governance" })

  parameters = jsonencode({
    tagName = {
      type     = "String"
      metadata = { displayName = "Tag name", description = "Mandatory tag key." }
    }
  })

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "[concat('tags[', parameters('tagName'), ']')]", exists = "false" }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "deny_unencrypted_vm_disk" {
  name         = "deny-unencrypted-vm-disk"
  display_name = "DEY - Deny VM disks without encryption at host"
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Compute Security" })

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.Compute/virtualMachines" },
        {
          field    = "Microsoft.Compute/virtualMachines/securityProfile.encryptionAtHost"
          notEquals = "true"
        }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "deny_aks_without_rbac" {
  name         = "deny-aks-without-rbac"
  display_name = "DEY - Deny AKS clusters without Entra ID RBAC"
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Container Security" })

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.ContainerService/managedClusters" },
        {
          field    = "Microsoft.ContainerService/managedClusters/aadProfile.enableAzureRBAC"
          notEquals = "true"
        }
      ]
    }
    then = { effect = "Deny" }
  })
}

resource "azurerm_policy_definition" "deny_kv_without_soft_delete" {
  name         = "deny-kv-no-soft-delete"
  display_name = "DEY - Deny Key Vaults without soft delete and purge protection"
  mode         = "Indexed"
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Data Protection" })

  policy_rule = jsonencode({
    if = {
      allOf = [
        { field = "type", equals = "Microsoft.KeyVault/vaults" },
        {
          anyOf = [
            { field = "Microsoft.KeyVault/vaults/enableSoftDelete", notEquals = "true" },
            { field = "Microsoft.KeyVault/vaults/enablePurgeProtection", notEquals = "true" }
          ]
        }
      ]
    }
    then = { effect = "Deny" }
  })
}

# ── DEY custom initiative ─────────────────────────────────────────────────────
resource "azurerm_policy_set_definition" "dey_baseline" {
  name         = "dey-alz-baseline"
  display_name = "DEY ALZ Baseline Security Controls"
  description  = "Custom initiative bundling all DEY deny/enforce policies."
  policy_type  = "Custom"
  management_group_id = var.root_mg_id

  metadata = jsonencode({ category = "DEY - Baseline" })

  # Region
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.deny_non_approved_regions.id
    reference_id         = "deny-non-approved-regions"
    parameters = {
      allowedLocations = { value = "[parameters('allowedLocations')]" }
    }
  }

  # Network
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.deny_public_ip.id
    reference_id         = "deny-public-ip"
  }
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.deny_public_storage.id
    reference_id         = "deny-public-storage"
  }
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.require_https_storage.id
    reference_id         = "require-https-storage"
  }
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.require_tls12_storage.id
    reference_id         = "require-tls12-storage"
  }

  # Compute
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.deny_unencrypted_vm_disk.id
    reference_id         = "deny-unencrypted-vm-disk"
  }

  # Containers
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.deny_aks_without_rbac.id
    reference_id         = "deny-aks-without-rbac"
  }

  # Key Vault
  policy_definition_reference {
    policy_definition_id = azurerm_policy_definition.deny_kv_without_soft_delete.id
    reference_id         = "deny-kv-soft-delete"
  }

  parameters = jsonencode({
    allowedLocations = {
      type         = "Array"
      defaultValue = ["northeurope", "westeurope", "global"]
      metadata     = { displayName = "Allowed locations" }
    }
  })
}

# ── Assign DEY baseline at root ───────────────────────────────────────────────
resource "azurerm_management_group_policy_assignment" "dey_baseline" {
  name                 = "dey-alz-baseline"
  display_name         = "DEY ALZ Baseline Security Controls"
  management_group_id  = var.root_mg_id
  policy_definition_id = azurerm_policy_set_definition.dey_baseline.id
  enforce              = true

  parameters = jsonencode({
    allowedLocations = { value = ["northeurope", "westeurope", "global"] }
  })

  identity {
    type = "SystemAssigned"
  }

  location = "northeurope"
  metadata = jsonencode({ assignedBy = "ALZ Platform Team" })
}

# ── NIST SP 800-53 Rev.5 ──────────────────────────────────────────────────────
resource "azurerm_management_group_policy_assignment" "nist_800_53" {
  name                 = "nist-800-53-rev5"
  display_name         = "NIST SP 800-53 Rev. 5"
  management_group_id  = var.root_mg_id
  policy_definition_id = "/providers/Microsoft.Authorization/policySetDefinitions/179d1daa-458f-4e47-8086-2a68d0d6c38f"
  enforce              = false # Audit mode for built-in compliance initiatives

  identity {
    type = "SystemAssigned"
  }
  location = "northeurope"
}

# ── CIS Azure Foundations Benchmark v2.0.0 ────────────────────────────────────
resource "azurerm_management_group_policy_assignment" "cis_azure" {
  name                 = "cis-azure-benchmark-v2"
  display_name         = "CIS Microsoft Azure Foundations Benchmark v2.0.0"
  management_group_id  = var.root_mg_id
  policy_definition_id = "/providers/Microsoft.Authorization/policySetDefinitions/06f19060-9e68-4070-92ca-f15cc126059e"
  enforce              = false

  identity {
    type = "SystemAssigned"
  }
  location = "northeurope"
}

# ── Microsoft Cloud Security Benchmark (CSB) ──────────────────────────────────
resource "azurerm_management_group_policy_assignment" "csb" {
  name                 = "ms-cloud-security-benchmark"
  display_name         = "Microsoft Cloud Security Benchmark"
  management_group_id  = var.root_mg_id
  policy_definition_id = "/providers/Microsoft.Authorization/policySetDefinitions/1f3afdf9-d0c9-4c3d-847f-89da613e70a8"
  enforce              = false

  identity {
    type = "SystemAssigned"
  }
  location = "northeurope"
}

# ── Mandatory tag assignments (one per required tag) ──────────────────────────
resource "azurerm_management_group_policy_assignment" "require_tag" {
  for_each = toset(var.mandatory_tag_names)

  name                 = "require-tag-${replace(lower(each.key), "/[^a-z0-9]/", "-")}"
  display_name         = "DEY - Require tag: ${each.key}"
  management_group_id  = var.landingzones_mg_id
  policy_definition_id = azurerm_policy_definition.require_tags.id
  enforce              = true

  parameters = jsonencode({
    tagName = { value = each.key }
  })

  identity {
    type = "SystemAssigned"
  }
  location = "northeurope"
}

# ── Sandbox: allow but audit non-compliant resources ─────────────────────────
resource "azurerm_management_group_policy_assignment" "sandbox_audit_public_ip" {
  name                 = "audit-public-ip-sbx"
  display_name         = "DEY Sandbox - Audit Public IP (not Deny)"
  management_group_id  = var.sandbox_mg_id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/9daedab3-fb2d-461e-b861-71790eead4f6"
  enforce              = false

  identity {
    type = "SystemAssigned"
  }
  location = "northeurope"
}

# ── RBAC: Policy Contributor to ALZ SP for remediation ───────────────────────
resource "azurerm_role_assignment" "alz_sp_policy_contributor" {
  scope                = var.root_mg_id
  role_definition_name = "Resource Policy Contributor"
  principal_id         = var.alz_platform_sp_object_id
}
