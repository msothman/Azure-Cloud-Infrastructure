# =============================================================================
# Application VM Network Interface
# =============================================================================

resource "azurerm_network_interface" "app" {
  count               = var.use_existing_network ? 0 : 1
  name                = "nic-${local.vm_app_name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.app[0].id
    private_ip_address_allocation = "Dynamic"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# Application VM
# =============================================================================

resource "azurerm_linux_virtual_machine" "app" {
  count               = var.use_existing_network ? 0 : 1
  name                = local.vm_app_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = var.vm_size
  admin_username      = var.admin_username

  network_interface_ids = [azurerm_network_interface.app[0].id]

  admin_ssh_key {
    username   = var.admin_username
    public_key = local.ssh_public_key
  }

  os_disk {
    name                 = "osdisk-${local.vm_app_name}"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = 128
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  identity {
    type = "SystemAssigned"
  }

  custom_data = base64encode(file("${path.module}/../configuration/cloud-init.yaml"))

  boot_diagnostics {
    storage_account_uri = null # Use managed storage
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],
      custom_data
    ]
  }

  depends_on = [azurerm_subnet_network_security_group_association.app]
}
