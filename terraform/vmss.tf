# =============================================================================
# VM Scale Set (Web Tier)
# =============================================================================

resource "azurerm_linux_virtual_machine_scale_set" "web" {
  count               = var.use_existing_network ? 0 : 1
  name                = local.vmss_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.vmss_sku
  instances           = var.vmss_instance_count
  admin_username      = var.admin_username
  overprovision       = false
  upgrade_mode        = "Automatic"

  # Zone configuration for production
  zones        = local.is_production ? ["1", "2", "3"] : null
  zone_balance = local.is_production

  admin_ssh_key {
    username   = var.admin_username
    public_key = local.ssh_public_key
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    storage_account_type = "Premium_LRS"
    caching              = "ReadWrite"
    disk_size_gb         = 128
  }

  network_interface {
    name    = "nic-vmss-web"
    primary = true

    ip_configuration {
      name                                   = "internal"
      primary                                = true
      subnet_id                              = azurerm_subnet.web[0].id
      load_balancer_backend_address_pool_ids = [azurerm_lb_backend_address_pool.web.id]
    }
  }

  identity {
    type = "SystemAssigned"
  }

  # Automatic instance repair
  automatic_instance_repair {
    enabled      = true
    grace_period = "PT30M"
  }

  # Health probe for automatic repairs
  health_probe_id = azurerm_lb_probe.http.id

  # Custom data (cloud-init)
  custom_data = base64encode(file("${path.module}/../configuration/cloud-init.yaml"))

  boot_diagnostics {
    storage_account_uri = null # Use managed storage
  }

  # Termination notification
  termination_notification {
    enabled = true
    timeout = "PT5M"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],
      instances, # Managed by autoscaler
      custom_data
    ]
  }

  depends_on = [
    azurerm_subnet_network_security_group_association.web,
    azurerm_lb_rule.http
  ]
}

# =============================================================================
# Auto-Scale Settings
# =============================================================================

resource "azurerm_monitor_autoscale_setting" "web" {
  count               = var.use_existing_network ? 0 : 1
  name                = "autoscale-${local.vmss_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  target_resource_id  = azurerm_linux_virtual_machine_scale_set.web[0].id

  profile {
    name = "default"

    capacity {
      default = var.vmss_instance_count
      minimum = var.vmss_min_instances
      maximum = var.vmss_max_instances
    }

    # Scale Out Rule (CPU > 75%)
    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.web[0].id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "GreaterThan"
        threshold          = local.scale_out_cpu_threshold
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }

    # Scale In Rule (CPU < 25%)
    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.web[0].id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = local.scale_in_cpu_threshold
      }

      scale_action {
        direction = "Decrease"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }

    # Scale Out Rule (Memory > 80%)
    rule {
      metric_trigger {
        metric_name        = "Available Memory Bytes"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.web[0].id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = var.vmss_memory_threshold_bytes
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }
  }

  notification {
    email {
      send_to_subscription_administrator    = false
      send_to_subscription_co_administrator = false
      custom_emails                         = var.alert_email != "" ? [var.alert_email] : []
    }
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# VMSS Extension for Monitoring Agent
# =============================================================================

resource "azurerm_virtual_machine_scale_set_extension" "monitoring" {
  count                        = var.use_existing_network ? 0 : 1
  name                         = "AzureMonitorLinuxAgent"
  virtual_machine_scale_set_id = azurerm_linux_virtual_machine_scale_set.web[0].id
  publisher                    = "Microsoft.Azure.Monitor"
  type                         = "AzureMonitorLinuxAgent"
  type_handler_version         = "1.0"
  auto_upgrade_minor_version   = true
  automatic_upgrade_enabled    = true

  depends_on = [azurerm_log_analytics_workspace.main]
}
