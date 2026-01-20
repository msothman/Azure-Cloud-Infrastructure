# =============================================================================
# SQL Server
# =============================================================================

resource "azurerm_mssql_server" "main" {
  name                         = local.sql_server_name
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_username
  administrator_login_password = local.sql_password
  minimum_tls_version          = "1.2"

  # Azure AD Administrator (if configured)
  dynamic "azuread_administrator" {
    for_each = var.aad_admin_object_id != "" ? [1] : []
    content {
      login_username = var.aad_admin_username
      object_id      = var.aad_admin_object_id
    }
  }

  identity {
    type = "SystemAssigned"
  }

  public_network_access_enabled = var.enable_public_network_access

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# SQL Database
# =============================================================================

resource "azurerm_mssql_database" "main" {
  name                 = local.sql_database_name
  server_id            = azurerm_mssql_server.main.id
  collation            = "SQL_Latin1_General_CP1_CI_AS"
  license_type         = "LicenseIncluded"
  max_size_gb          = var.sql_max_size_gb
  sku_name             = var.sql_sku_name
  zone_redundant       = var.sql_zone_redundant
  read_scale           = local.is_production && var.sql_sku_name != "Basic"
  storage_account_type = local.is_production ? "Geo" : "Local"

  # Short-term backup retention
  short_term_retention_policy {
    retention_days           = local.is_production ? 35 : 7
    backup_interval_in_hours = local.is_production ? 12 : 24
  }

  # Long-term retention (production only)
  dynamic "long_term_retention_policy" {
    for_each = local.is_production ? [1] : []
    content {
      weekly_retention  = "P4W"
      monthly_retention = "P12M"
      yearly_retention  = "P5Y"
      week_of_year      = 1
    }
  }

  # Threat detection (production only)
  dynamic "threat_detection_policy" {
    for_each = local.is_production ? [1] : []
    content {
      state                = "Enabled"
      email_account_admins = "Enabled"
      email_addresses      = var.alert_email != "" ? [var.alert_email] : []
      retention_days       = 30
      disabled_alerts      = []
    }
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# SQL Firewall Rules
# =============================================================================

# Allow Azure Services
resource "azurerm_mssql_firewall_rule" "azure_services" {
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# Allow specified IPs
resource "azurerm_mssql_firewall_rule" "allowed_ips" {
  for_each         = toset(var.allowed_ips)
  name             = "AllowIP-${replace(each.value, ".", "-")}"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = each.value
  end_ip_address   = each.value
}

# =============================================================================
# SQL Virtual Network Rules
# =============================================================================

resource "azurerm_mssql_virtual_network_rule" "app" {
  count     = var.use_existing_network ? 0 : 1
  name      = "vnet-rule-app"
  server_id = azurerm_mssql_server.main.id
  subnet_id = azurerm_subnet.app[0].id
}

resource "azurerm_mssql_virtual_network_rule" "data" {
  count     = var.use_existing_network ? 0 : 1
  name      = "vnet-rule-data"
  server_id = azurerm_mssql_server.main.id
  subnet_id = azurerm_subnet.data[0].id
}

# =============================================================================
# SQL Server Auditing
# =============================================================================

resource "azurerm_mssql_server_extended_auditing_policy" "main" {
  server_id                               = azurerm_mssql_server.main.id
  storage_endpoint                        = azurerm_storage_account.main.primary_blob_endpoint
  storage_account_access_key              = azurerm_storage_account.main.primary_access_key
  storage_account_access_key_is_secondary = false
  retention_in_days                       = var.log_retention_days
  log_monitoring_enabled                  = true

  depends_on = [azurerm_storage_container.logs]
}

# =============================================================================
# Diagnostic Settings for SQL
# =============================================================================

resource "azurerm_monitor_diagnostic_setting" "sql" {
  name                       = "diag-${local.sql_database_name}"
  target_resource_id         = azurerm_mssql_database.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "SQLInsights"
  }

  enabled_log {
    category = "AutomaticTuning"
  }

  enabled_log {
    category = "QueryStoreRuntimeStatistics"
  }

  enabled_log {
    category = "QueryStoreWaitStatistics"
  }

  enabled_log {
    category = "Errors"
  }

  enabled_log {
    category = "DatabaseWaitStatistics"
  }

  enabled_log {
    category = "Timeouts"
  }

  enabled_log {
    category = "Blocks"
  }

  enabled_log {
    category = "Deadlocks"
  }

  metric {
    category = "Basic"
    enabled  = true
  }

  metric {
    category = "InstanceAndAppAdvanced"
    enabled  = true
  }

  metric {
    category = "WorkloadManagement"
    enabled  = true
  }
}
