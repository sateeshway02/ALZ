################################################################################
# Module: networking/spoke
# Provisions a spoke VNet and connects it to the vWAN hub.
# All traffic routes via Azure Firewall (routing intent enforcement).
################################################################################

resource "azurerm_resource_group" "spoke" {
  name     = "${var.org}-${var.env}-${var.region_short}-rg-network-${var.workload}-01"
  location = var.location
  tags     = var.tags
}

# ── Spoke VNet ────────────────────────────────────────────────────────────────
resource "azurerm_virtual_network" "spoke" {
  name                = "${var.org}-${var.env}-${var.region_short}-vnet-${var.workload}-01"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  address_space       = [var.address_space]

  # DNS via Private DNS Resolver in Identity subscription
  dns_servers = var.custom_dns_servers

  tags = var.tags
}

# ── Subnets ───────────────────────────────────────────────────────────────────
resource "azurerm_subnet" "subnets" {
  for_each = var.subnets

  name                 = each.key
  resource_group_name  = azurerm_resource_group.spoke.name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [each.value.cidr]

  # Private endpoint network policies
  private_endpoint_network_policies = each.value.private_endpoint_subnet ? "Disabled" : "Enabled"

  dynamic "delegation" {
    for_each = each.value.delegation != null ? [each.value.delegation] : []
    content {
      name = delegation.value.name
      service_delegation {
        name    = delegation.value.service_delegation_name
        actions = delegation.value.actions
      }
    }
  }
}

# ── NSG per subnet ────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "subnets" {
  for_each = {
    for k, v in var.subnets : k => v
    if !contains(["GatewaySubnet", "AzureFirewallSubnet", "AzureBastionSubnet", "RouteServerSubnet"], k)
  }

  name                = "${var.org}-${var.env}-${var.region_short}-nsg-${lower(each.key)}-01"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  tags                = var.tags
}

# Default NSG rules — deny all inbound from internet, allow VNet internal
resource "azurerm_network_security_rule" "deny_internet_inbound" {
  for_each = azurerm_network_security_group.subnets

  name                        = "Deny-Internet-Inbound"
  priority                    = 4096
  direction                   = "Inbound"
  access                      = "Deny"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = "Internet"
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.spoke.name
  network_security_group_name = each.value.name
}

resource "azurerm_subnet_network_security_group_association" "subnets" {
  for_each = azurerm_network_security_group.subnets

  subnet_id                 = azurerm_subnet.subnets[each.key].id
  network_security_group_id = each.value.id
}

# ── Route table — force all traffic via vWAN Firewall ─────────────────────────
resource "azurerm_route_table" "spoke" {
  name                          = "${var.org}-${var.env}-${var.region_short}-rt-${var.workload}-01"
  resource_group_name           = azurerm_resource_group.spoke.name
  location                      = azurerm_resource_group.spoke.location
  bgp_route_propagation_enabled = false # Prevent on-prem routes bypassing firewall
  tags                          = var.tags
}

resource "azurerm_route" "default_via_firewall" {
  name                   = "default-via-firewall"
  resource_group_name    = azurerm_resource_group.spoke.name
  route_table_name       = azurerm_route_table.spoke.name
  address_prefix         = "0.0.0.0/0"
  next_hop_type          = "VirtualAppliance"
  next_hop_in_ip_address = var.firewall_private_ip
}

resource "azurerm_route" "rfc1918_via_firewall" {
  for_each = {
    "10.0.0.0-8"   = "10.0.0.0/8"
    "172.16.0.0-12" = "172.16.0.0/12"
    "192.168.0.0-16" = "192.168.0.0/16"
  }

  name                   = "rfc1918-${each.key}"
  resource_group_name    = azurerm_resource_group.spoke.name
  route_table_name       = azurerm_route_table.spoke.name
  address_prefix         = each.value
  next_hop_type          = "VirtualAppliance"
  next_hop_in_ip_address = var.firewall_private_ip
}

resource "azurerm_subnet_route_table_association" "subnets" {
  for_each = {
    for k, v in var.subnets : k => v
    if !contains(["GatewaySubnet", "AzureFirewallSubnet", "AzureBastionSubnet", "RouteServerSubnet"], k)
  }

  subnet_id      = azurerm_subnet.subnets[each.key].id
  route_table_id = azurerm_route_table.spoke.id
}

# ── Connect spoke to vWAN hub ─────────────────────────────────────────────────
resource "azurerm_virtual_hub_connection" "spoke" {
  name                      = "${var.workload}-spoke-connection"
  virtual_hub_id            = var.virtual_hub_id
  remote_virtual_network_id = azurerm_virtual_network.spoke.id

  routing {
    associated_route_table_id = "${var.virtual_hub_id}/hubRouteTables/defaultRouteTable"

    propagated_route_table {
      labels          = ["default"]
      route_table_ids = ["${var.virtual_hub_id}/hubRouteTables/defaultRouteTable"]
    }
  }
}

# ── Flow logs on each NSG ─────────────────────────────────────────────────────
resource "azurerm_network_watcher_flow_log" "subnets" {
  for_each = azurerm_network_security_group.subnets

  name                      = "flowlog-${each.key}"
  network_watcher_name      = var.network_watcher_name
  resource_group_name       = var.network_watcher_rg
  network_security_group_id = each.value.id
  storage_account_id        = var.flow_log_storage_account_id
  enabled                   = true
  version                   = 2

  retention_policy {
    enabled = true
    days    = 90
  }

  traffic_analytics {
    enabled               = true
    workspace_id          = var.log_analytics_workspace_guid
    workspace_region      = var.location
    workspace_resource_id = var.log_analytics_workspace_id
    interval_in_minutes   = 10
  }
}
