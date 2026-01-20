# =============================================================================
# Virtual Network
# =============================================================================

# Use existing VNet or create new one based on configuration
data "azurerm_virtual_network" "existing" {
  count               = var.use_existing_network ? 1 : 0
  name                = var.existing_vnet_name
  resource_group_name = var.existing_vnet_resource_group
}

resource "azurerm_virtual_network" "main" {
  count               = var.use_existing_network ? 0 : 1
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = var.vnet_address_space

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

locals {
  vnet_id            = var.use_existing_network ? data.azurerm_virtual_network.existing[0].id : azurerm_virtual_network.main[0].id
  vnet_name_resolved = var.use_existing_network ? data.azurerm_virtual_network.existing[0].name : azurerm_virtual_network.main[0].name
  vnet_rg            = var.use_existing_network ? var.existing_vnet_resource_group : azurerm_resource_group.main.name
}

# =============================================================================
# Subnets
# =============================================================================

resource "azurerm_subnet" "web" {
  count                = var.use_existing_network ? 0 : 1
  name                 = local.subnets.web.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = local.subnets.web.address_prefixes

  service_endpoints = ["Microsoft.Storage", "Microsoft.Sql", "Microsoft.KeyVault"]
}

resource "azurerm_subnet" "app" {
  count                = var.use_existing_network ? 0 : 1
  name                 = local.subnets.app.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = local.subnets.app.address_prefixes

  service_endpoints = ["Microsoft.Storage", "Microsoft.Sql", "Microsoft.KeyVault"]
}

resource "azurerm_subnet" "data" {
  count                = var.use_existing_network ? 0 : 1
  name                 = local.subnets.data.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = local.subnets.data.address_prefixes

  service_endpoints = ["Microsoft.Storage", "Microsoft.Sql"]
}

resource "azurerm_subnet" "mgmt" {
  count                = var.use_existing_network ? 0 : 1
  name                 = local.subnets.mgmt.name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main[0].name
  address_prefixes     = local.subnets.mgmt.address_prefixes
}

# =============================================================================
# Network Security Groups
# =============================================================================

# Web Tier NSG
resource "azurerm_network_security_group" "web" {
  name                = local.nsg_web_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # Allow HTTP from Internet
  security_rule {
    name                       = "Allow-HTTP"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "Internet"
    destination_address_prefix = "VirtualNetwork"
  }

  # Allow HTTPS from Internet
  security_rule {
    name                       = "Allow-HTTPS"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "VirtualNetwork"
  }

  # Allow SSH from Management Subnet
  security_rule {
    name                       = "Allow-SSH-Mgmt"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.subnet_mgmt_cidr
    destination_address_prefix = "VirtualNetwork"
  }

  # Allow Azure Load Balancer
  security_rule {
    name                       = "Allow-AzureLoadBalancer"
    priority                   = 130
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }

  # Deny all other inbound
  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# App Tier NSG
resource "azurerm_network_security_group" "app" {
  name                = local.nsg_app_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # Allow traffic from Web Tier
  security_rule {
    name                       = "Allow-Web-Tier"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8080"
    source_address_prefix      = var.subnet_web_cidr
    destination_address_prefix = "VirtualNetwork"
  }

  # Allow SSH from Management Subnet
  security_rule {
    name                       = "Allow-SSH-Mgmt"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.subnet_mgmt_cidr
    destination_address_prefix = "VirtualNetwork"
  }

  # Deny all other inbound
  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# Data Tier NSG
resource "azurerm_network_security_group" "data" {
  name                = local.nsg_data_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # Allow SQL from App Tier
  security_rule {
    name                       = "Allow-SQL-App"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "1433"
    source_address_prefix      = var.subnet_app_cidr
    destination_address_prefix = "VirtualNetwork"
  }

  # Allow Storage HTTPS from App Tier
  security_rule {
    name                       = "Allow-Storage"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.subnet_app_cidr
    destination_address_prefix = "VirtualNetwork"
  }

  # Deny all other inbound
  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# Management Tier NSG
resource "azurerm_network_security_group" "mgmt" {
  name                = local.nsg_mgmt_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # Allow SSH from allowed IPs only
  dynamic "security_rule" {
    for_each = length(var.allowed_ips) > 0 ? [1] : []
    content {
      name                       = "Allow-SSH-Admin"
      priority                   = 100
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "22"
      source_address_prefixes    = var.allowed_ips
      destination_address_prefix = "VirtualNetwork"
    }
  }

  # Deny all other inbound
  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# NSG Associations
# =============================================================================

resource "azurerm_subnet_network_security_group_association" "web" {
  count                     = var.use_existing_network ? 0 : 1
  subnet_id                 = azurerm_subnet.web[0].id
  network_security_group_id = azurerm_network_security_group.web.id
}

resource "azurerm_subnet_network_security_group_association" "app" {
  count                     = var.use_existing_network ? 0 : 1
  subnet_id                 = azurerm_subnet.app[0].id
  network_security_group_id = azurerm_network_security_group.app.id
}

resource "azurerm_subnet_network_security_group_association" "data" {
  count                     = var.use_existing_network ? 0 : 1
  subnet_id                 = azurerm_subnet.data[0].id
  network_security_group_id = azurerm_network_security_group.data.id
}

resource "azurerm_subnet_network_security_group_association" "mgmt" {
  count                     = var.use_existing_network ? 0 : 1
  subnet_id                 = azurerm_subnet.mgmt[0].id
  network_security_group_id = azurerm_network_security_group.mgmt.id
}
