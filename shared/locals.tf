# Centralised naming and tagging standards for the DEY ALZ
# Naming: <org>-<env>-<region_short>-<resource_type>-<seq>

locals {
  # ── Organisation ───────────────────────────────────────────────────────────
  org = "dey"

  # ── Region short codes ─────────────────────────────────────────────────────
  region_short = {
    "northeurope" = "neu"
    "westeurope"  = "weu"
  }

  # ── Environment codes ──────────────────────────────────────────────────────
  env_codes = {
    production  = "prd"
    qa          = "qa"
    uat         = "uat"
    staging     = "stg"
    development = "dev"
    test        = "tst"
    sandbox     = "sbx"
  }

  # ── Address space allocation (RFC 1918 / 10.0.0.0/8 supernet) ─────────────
  address_space = {
    supernet = "10.0.0.0/8"

    # Platform – North Europe
    connectivity_neu = "10.0.0.0/22"
    identity_neu     = "10.0.4.0/24"
    management_neu   = "10.0.5.0/24"

    # Platform – West Europe
    connectivity_weu = "10.1.0.0/22"
    identity_weu     = "10.1.4.0/24"
    management_weu   = "10.1.5.0/24"

    # Landing zones – Production
    lz_prd_neu = "10.10.0.0/16"
    lz_prd_weu = "10.11.0.0/16"

    # Landing zones – QA / UAT
    lz_nonprod_neu = "10.20.0.0/16"
    lz_nonprod_weu = "10.21.0.0/16"

    # Landing zones – Dev / Test
    lz_dev_neu = "10.30.0.0/16"
    lz_dev_weu = "10.31.0.0/16"

    # Sandbox
    lz_sbx_neu = "10.40.0.0/16"
    lz_sbx_weu = "10.41.0.0/16"
  }

  # ── Subnet layout inside connectivity hub VNets ────────────────────────────
  hub_subnets_neu = {
    GatewaySubnet              = "10.0.0.0/27"
    AzureFirewallSubnet        = "10.0.0.64/26"
    AzureFirewallManagementSubnet = "10.0.0.128/26"
    AzureBastionSubnet         = "10.0.1.0/27"
    RouteServerSubnet          = "10.0.1.32/27"
    NvaSubnet                  = "10.0.1.64/26"
  }

  hub_subnets_weu = {
    GatewaySubnet              = "10.1.0.0/27"
    AzureFirewallSubnet        = "10.1.0.64/26"
    AzureFirewallManagementSubnet = "10.1.0.128/26"
    AzureBastionSubnet         = "10.1.1.0/27"
    RouteServerSubnet          = "10.1.1.32/27"
    NvaSubnet                  = "10.1.1.64/26"
  }

  # ── Mandatory tags applied to every resource ───────────────────────────────
  mandatory_tags = {
    ManagedBy          = "Terraform"
    Organisation       = "Department of Education and Youth Ireland"
    SecurityContact    = "security@education.gov.ie"
    DataClassification = "Internal"   # overridden per workload
    CostCenter         = "PLATFORM"   # overridden per workload
    Owner              = "platform-team"
    Repo               = "https://github.com/sateeshway02/alz"
  }

  # ── Private DNS zones required for PaaS private endpoints ─────────────────
  private_dns_zones = [
    "privatelink.blob.core.windows.net",
    "privatelink.file.core.windows.net",
    "privatelink.queue.core.windows.net",
    "privatelink.table.core.windows.net",
    "privatelink.dfs.core.windows.net",
    "privatelink.vaultcore.azure.net",
    "privatelink.database.windows.net",
    "privatelink.documents.azure.com",
    "privatelink.azurecr.io",
    "privatelink.azurewebsites.net",
    "privatelink.servicebus.windows.net",
    "privatelink.eventhub.windows.net",
    "privatelink.azure-automation.net",
    "privatelink.monitor.azure.com",
    "privatelink.ods.opinsights.azure.com",
    "privatelink.oms.opinsights.azure.com",
    "privatelink.agentsvc.azure-automation.net",
    "privatelink.search.windows.net",
    "privatelink.cognitiveservices.azure.com",
    "privatelink.openai.azure.com",
  ]
}
