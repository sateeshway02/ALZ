################################################################################
# Module: identity
# Identity subscription resources: Identity VNet, Key Vault, DNS Private Resolver.
# Hosts Private DNS Zones for the entire ALZ.
################################################################################

resource "azurerm_resource_group" "identity" {
  name     = "${var.org}-${var.env}-${var.region_short}-rg-identity-01"
  location = var.location
  tags     = var.tags
}

# ── Identity VNet ─────────────────────────────────────────────────────────────
resource "azurerm_virtual_network" "identity" {
  name                = "${var.org}-${var.env}-${var.region_short}-vnet-identity-01"
  resource_group_name = azurerm_resource_group.identity.name
  location            = azurerm_resource_group.identity.location
  address_space       = [var.address_space]
  tags                = var.tags
}

resource "azurerm_subnet" "pe" {
  name                 = "PrivateEndpointSubnet"
  resource_group_name  = azurerm_resource_group.identity.name
  virtual_network_name = azurerm_virtual_network.identity.name
  address_prefixes     = [var.pe_subnet_cidr]
  private_endpoint_network_policies = "Disabled"
}

resource "azurerm_subnet" "dns_inbound" {
  name                 = "DnsResolverInbound"
  resource_group_name  = azurerm_resource_group.identity.name
  virtual_network_name = azurerm_virtual_network.identity.name
  address_prefixes     = [var.dns_inbound_subnet_cidr]

  delegation {
    name = "dns-resolver-delegation"
    service_delegation {
      name    = "Microsoft.Network/dnsResolvers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

resource "azurerm_subnet" "dns_outbound" {
  name                 = "DnsResolverOutbound"
  resource_group_name  = azurerm_resource_group.identity.name
  virtual_network_name = azurerm_virtual_network.identity.name
  address_prefixes     = [var.dns_outbound_subnet_cidr]

  delegation {
    name = "dns-resolver-delegation"
    service_delegation {
      name    = "Microsoft.Network/dnsResolvers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

# ── Connect Identity VNet to vWAN hub ─────────────────────────────────────────
resource "azurerm_virtual_hub_connection" "identity" {
  name                      = "identity-vnet-connection"
  virtual_hub_id            = var.virtual_hub_id
  remote_virtual_network_id = azurerm_virtual_network.identity.id

  routing {
    associated_route_table_id = "${var.virtual_hub_id}/hubRouteTables/defaultRouteTable"
    propagated_route_table {
      route_table_ids = ["${var.virtual_hub_id}/hubRouteTables/defaultRouteTable"]
    }
  }
}

# ── NSG for PE subnet ─────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "pe" {
  name                = "${var.org}-${var.env}-${var.region_short}-nsg-pe-01"
  resource_group_name = azurerm_resource_group.identity.name
  location            = azurerm_resource_group.identity.location
  tags                = var.tags
}

resource "azurerm_network_security_rule" "deny_internet_pe" {
  name                        = "Deny-Internet-Inbound"
  priority                    = 4096
  direction                   = "Inbound"
  access                      = "Deny"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = "Internet"
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.identity.name
  network_security_group_name = azurerm_network_security_group.pe.name
}

resource "azurerm_subnet_network_security_group_association" "pe" {
  subnet_id                 = azurerm_subnet.pe.id
  network_security_group_id = azurerm_network_security_group.pe.id
}
