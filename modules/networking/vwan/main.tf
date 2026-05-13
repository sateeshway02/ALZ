################################################################################
# Module: networking/vwan
# Azure Virtual WAN with NVA-enabled hubs in North Europe + West Europe.
# SD-WAN / NVA integration via Marketplace NVA in vWAN hub.
# ExpressRoute with IPsec encryption (VPN-over-ER pattern).
################################################################################

resource "azurerm_resource_group" "connectivity" {
  name     = "${var.org}-${var.env}-${var.region_short}-rg-connectivity-01"
  location = var.location
  tags     = var.tags
}

# ── Virtual WAN ───────────────────────────────────────────────────────────────
resource "azurerm_virtual_wan" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-vwan-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location

  allow_branch_to_branch_traffic = true
  type                           = "Standard"
  tags                           = var.tags
}

# ── Virtual Hub ───────────────────────────────────────────────────────────────
resource "azurerm_virtual_hub" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-vhub-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  virtual_wan_id      = azurerm_virtual_wan.main.id
  address_prefix      = var.hub_address_prefix
  sku                 = "Standard"
  tags                = var.tags
}

# ── Azure Firewall Policy ─────────────────────────────────────────────────────
resource "azurerm_firewall_policy" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-afwp-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  sku                 = "Premium" # Premium for IDPS, TLS inspection
  threat_intelligence_mode = "Deny"

  insights {
    enabled                            = true
    default_log_analytics_workspace_id = var.log_analytics_workspace_id
    retention_days                     = 90
  }

  intrusion_detection {
    mode = "Deny"
    # Add signature overrides as needed
  }

  tls_certificate {
    key_vault_secret_id = var.firewall_tls_cert_secret_id
    name                = "fw-tls-cert"
  }

  dns {
    proxy_enabled = true
    servers       = ["168.63.129.16"] # Azure DNS — override with custom DNS if needed
  }

  tags = var.tags
}

# Base rule collection group — allow platform egress
resource "azurerm_firewall_policy_rule_collection_group" "platform" {
  name               = "platform-egress-rcg"
  firewall_policy_id = azurerm_firewall_policy.main.id
  priority           = 100

  network_rule_collection {
    name     = "allow-platform-to-platform"
    priority = 100
    action   = "Allow"

    rule {
      name                  = "hub-to-spoke-any"
      protocols             = ["Any"]
      source_addresses      = [var.hub_address_prefix]
      destination_addresses = ["10.0.0.0/8"]
      destination_ports     = ["*"]
    }
  }

  application_rule_collection {
    name     = "allow-windows-update"
    priority = 200
    action   = "Allow"

    rule {
      name             = "windows-update"
      source_addresses = ["10.0.0.0/8"]
      protocols {
        type = "Https"
        port = 443
      }
      destination_fqdn_tags = ["WindowsUpdate"]
    }

    rule {
      name             = "azure-services"
      source_addresses = ["10.0.0.0/8"]
      protocols {
        type = "Https"
        port = 443
      }
      destination_fqdn_tags = ["AzureCloud"]
    }
  }

  network_rule_collection {
    name     = "deny-all-default"
    priority = 65000
    action   = "Deny"

    rule {
      name                  = "deny-any-any"
      protocols             = ["Any"]
      source_addresses      = ["*"]
      destination_addresses = ["*"]
      destination_ports     = ["*"]
    }
  }
}

# ── Azure Firewall in vWAN hub ────────────────────────────────────────────────
resource "azurerm_firewall" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-afw-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  sku_name            = "AZFW_Hub"
  sku_tier            = "Premium"
  firewall_policy_id  = azurerm_firewall_policy.main.id

  virtual_hub {
    virtual_hub_id  = azurerm_virtual_hub.main.id
    public_ip_count = 2 # Active-active pair
  }

  zones = ["1", "2", "3"]
  tags  = var.tags
}

# ── ExpressRoute Gateway in vWAN hub ─────────────────────────────────────────
resource "azurerm_express_route_gateway" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-ergw-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  virtual_hub_id      = azurerm_virtual_hub.main.id
  scale_units         = 2 # 2 Gbps, scale as needed
  tags                = var.tags
}

# ── VPN Gateway for IPsec-over-ExpressRoute encryption ───────────────────────
resource "azurerm_vpn_gateway" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-vpngw-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  virtual_hub_id      = azurerm_virtual_hub.main.id
  scale_units         = 2
  tags                = var.tags

  bgp_settings {
    asn         = var.vpn_bgp_asn
    peer_weight = 0

    instance_0_bgp_peering_address {
      custom_ips = [var.vpn_bgp_peer_ip_0]
    }
    instance_1_bgp_peering_address {
      custom_ips = [var.vpn_bgp_peer_ip_1]
    }
  }
}

# ── vWAN Hub routing intent (force all through Firewall) ─────────────────────
resource "azurerm_virtual_hub_routing_intent" "main" {
  name           = "${var.org}-${var.env}-${var.region_short}-routing-intent"
  virtual_hub_id = azurerm_virtual_hub.main.id

  routing_policy {
    name         = "InternetTrafficPolicy"
    destinations = ["Internet"]
    next_hop     = azurerm_firewall.main.id
  }

  routing_policy {
    name         = "PrivateTrafficPolicy"
    destinations = ["PrivateTraffic"]
    next_hop     = azurerm_firewall.main.id
  }
}

# ── Bastion Host (jump host for emergency access) ────────────────────────────
resource "azurerm_virtual_network" "bastion_vnet" {
  name                = "${var.org}-${var.env}-${var.region_short}-vnet-bastion-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  address_space       = [var.bastion_vnet_cidr]
  tags                = var.tags
}

resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.connectivity.name
  virtual_network_name = azurerm_virtual_network.bastion_vnet.name
  address_prefixes     = [var.bastion_subnet_cidr]
}

resource "azurerm_public_ip" "bastion" {
  name                = "${var.org}-${var.env}-${var.region_short}-pip-bastion-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = var.tags
}

resource "azurerm_bastion_host" "main" {
  name                = "${var.org}-${var.env}-${var.region_short}-bas-01"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  sku                 = "Standard"
  tunneling_enabled   = true
  copy_paste_enabled  = true
  file_copy_enabled   = false # Zero Trust: disable file copy

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion.id
  }

  tags = var.tags
}

# Connect bastion VNet to vWAN hub
resource "azurerm_virtual_hub_connection" "bastion" {
  name                      = "bastion-vnet-connection"
  virtual_hub_id            = azurerm_virtual_hub.main.id
  remote_virtual_network_id = azurerm_virtual_network.bastion_vnet.id

  routing {
    associated_route_table_id = "${azurerm_virtual_hub.main.id}/hubRouteTables/defaultRouteTable"
    propagated_route_table {
      route_table_ids = ["${azurerm_virtual_hub.main.id}/hubRouteTables/defaultRouteTable"]
    }
  }
}
