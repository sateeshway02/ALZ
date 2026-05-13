################################################################################
# Module: dns
# Centralised Private DNS Zones hosted in the Identity subscription.
# Azure DNS Private Resolver for hybrid DNS resolution.
################################################################################

resource "azurerm_resource_group" "dns" {
  name     = "${var.org}-${var.env}-${var.region_short}-rg-dns-01"
  location = var.location
  tags     = var.tags
}

# ── Private DNS Zones for all PaaS private endpoints ─────────────────────────
resource "azurerm_private_dns_zone" "zones" {
  for_each = toset(var.private_dns_zones)

  name                = each.value
  resource_group_name = azurerm_resource_group.dns.name
  tags                = var.tags
}

# ── Link each DNS zone to the Identity VNet ───────────────────────────────────
resource "azurerm_private_dns_zone_virtual_network_link" "identity" {
  for_each = azurerm_private_dns_zone.zones

  name                  = "link-identity-${replace(each.key, ".", "-")}"
  resource_group_name   = azurerm_resource_group.dns.name
  private_dns_zone_name = each.value.name
  virtual_network_id    = var.identity_vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

# ── Link DNS zones to each spoke VNet ─────────────────────────────────────────
resource "azurerm_private_dns_zone_virtual_network_link" "spokes" {
  for_each = {
    for pair in flatten([
      for zone_name, zone in azurerm_private_dns_zone.zones : [
        for vnet_key, vnet_id in var.spoke_vnet_ids : {
          key     = "${zone_name}__${vnet_key}"
          zone    = zone
          vnet_id = vnet_id
          vnet_key = vnet_key
        }
      ]
    ]) : pair.key => pair
  }

  name                  = "link-${replace(each.value.vnet_key, "_", "-")}-${replace(each.value.zone.name, ".", "-")}"
  resource_group_name   = azurerm_resource_group.dns.name
  private_dns_zone_name = each.value.zone.name
  virtual_network_id    = each.value.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

# ── Azure DNS Private Resolver ─────────────────────────────────────────────────
resource "azurerm_private_dns_resolver" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-dnsresolver-01"
  resource_group_name = azurerm_resource_group.dns.name
  location            = azurerm_resource_group.dns.location
  virtual_network_id  = var.identity_vnet_id
  tags                = var.tags
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  name                    = "${var.org}-${var.env}-${var.region_short}-dnsresolver-inbound-01"
  private_dns_resolver_id = azurerm_private_dns_resolver.main.id
  location                = azurerm_resource_group.dns.location
  tags                    = var.tags

  ip_configurations {
    private_ip_allocation_method = "Dynamic"
    subnet_id                    = var.dns_inbound_subnet_id
  }
}

resource "azurerm_private_dns_resolver_outbound_endpoint" "main" {
  name                    = "${var.org}-${var.env}-${var.region_short}-dnsresolver-outbound-01"
  private_dns_resolver_id = azurerm_private_dns_resolver.main.id
  location                = azurerm_resource_group.dns.location
  subnet_id               = var.dns_outbound_subnet_id
  tags                    = var.tags
}

# Forwarding ruleset — forward on-premises domains to on-prem DNS
resource "azurerm_private_dns_resolver_dns_forwarding_ruleset" "main" {
  name                                       = "${var.org}-${var.env}-${var.region_short}-fwruleset-01"
  resource_group_name                        = azurerm_resource_group.dns.name
  location                                   = azurerm_resource_group.dns.location
  private_dns_resolver_outbound_endpoint_ids = [azurerm_private_dns_resolver_outbound_endpoint.main.id]
  tags                                       = var.tags
}

resource "azurerm_private_dns_resolver_forwarding_rule" "onprem" {
  for_each = var.on_premises_dns_domains

  name                      = "forward-${replace(each.key, ".", "-")}"
  dns_forwarding_ruleset_id = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id
  domain_name               = each.key
  enabled                   = true

  dynamic "target_dns_servers" {
    for_each = each.value
    content {
      ip_address = target_dns_servers.value
      port       = 53
    }
  }
}
