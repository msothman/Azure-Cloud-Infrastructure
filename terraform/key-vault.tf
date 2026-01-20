# =============================================================================
# Key Vault for Secrets Management
# =============================================================================
# Enterprise-grade secrets management for:
# - SQL connection strings
# - Storage account keys
# - SSL certificates
# - Application secrets
# =============================================================================

resource "azurerm_key_vault" "main" {
  name                            = local.key_vault_name
  location                        = azurerm_resource_group.main.location
  resource_group_name             = azurerm_resource_group.main.name
  enabled_for_deployment          = true
  enabled_for_disk_encryption     = true
  enabled_for_template_deployment = true
  tenant_id                       = data.azurerm_client_config.current.tenant_id
  soft_delete_retention_days      = 90
  purge_protection_enabled        = local.is_production
  sku_name                        = "standard"

  # Network rules - restrict access in production
  network_acls {
    default_action = local.is_production ? "Deny" : "Allow"
    bypass         = "AzureServices"
    ip_rules       = var.allowed_ips
    virtual_network_subnet_ids = var.use_existing_network ? [] : [
      azurerm_subnet.app[0].id,
      azurerm_subnet.web[0].id
    ]
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# Access Policies
# =============================================================================

# Current user/service principal access
resource "azurerm_key_vault_access_policy" "current" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  key_permissions = [
    "Get", "List", "Create", "Delete", "Update", "Recover", "Backup", "Restore", "Purge"
  ]

  secret_permissions = [
    "Get", "List", "Set", "Delete", "Recover", "Backup", "Restore", "Purge"
  ]

  certificate_permissions = [
    "Get", "List", "Create", "Delete", "Update", "Import", "Recover", "Backup", "Restore", "Purge"
  ]
}

# VMSS Managed Identity access
resource "azurerm_key_vault_access_policy" "vmss" {
  count        = var.use_existing_network ? 0 : 1
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_linux_virtual_machine_scale_set.web[0].identity[0].principal_id

  secret_permissions = [
    "Get", "List"
  ]

  depends_on = [azurerm_linux_virtual_machine_scale_set.web]
}

# App VM Managed Identity access
resource "azurerm_key_vault_access_policy" "vm_app" {
  count        = var.use_existing_network ? 0 : 1
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_linux_virtual_machine.app[0].identity[0].principal_id

  secret_permissions = [
    "Get", "List"
  ]

  depends_on = [azurerm_linux_virtual_machine.app]
}

# =============================================================================
# Secrets
# =============================================================================

# SQL Admin Password
resource "azurerm_key_vault_secret" "sql_password" {
  name         = "sql-admin-password"
  value        = local.sql_password
  key_vault_id = azurerm_key_vault.main.id
  content_type = "password"

  tags = local.common_tags

  depends_on = [azurerm_key_vault_access_policy.current]

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# SQL Connection String
resource "azurerm_key_vault_secret" "sql_connection_string" {
  name         = "sql-connection-string"
  value        = "Server=tcp:${azurerm_mssql_server.main.fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.main.name};Persist Security Info=False;User ID=${var.sql_admin_username};Password=${local.sql_password};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.main.id
  content_type = "connection-string"

  tags = local.common_tags

  depends_on = [azurerm_key_vault_access_policy.current]

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# Storage Account Key
resource "azurerm_key_vault_secret" "storage_key" {
  name         = "storage-account-key"
  value        = azurerm_storage_account.main.primary_access_key
  key_vault_id = azurerm_key_vault.main.id
  content_type = "storage-key"

  tags = local.common_tags

  depends_on = [azurerm_key_vault_access_policy.current]

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# Storage Connection String
resource "azurerm_key_vault_secret" "storage_connection_string" {
  name         = "storage-connection-string"
  value        = azurerm_storage_account.main.primary_connection_string
  key_vault_id = azurerm_key_vault.main.id
  content_type = "connection-string"

  tags = local.common_tags

  depends_on = [azurerm_key_vault_access_policy.current]

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# SSH Private Key (if generated)
resource "azurerm_key_vault_secret" "ssh_private_key" {
  count        = var.generate_ssh_key ? 1 : 0
  name         = "ssh-private-key"
  value        = tls_private_key.ssh[0].private_key_pem
  key_vault_id = azurerm_key_vault.main.id
  content_type = "ssh-private-key"

  tags = local.common_tags

  depends_on = [azurerm_key_vault_access_policy.current]

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# Diagnostic Settings
# =============================================================================

resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "diag-${local.key_vault_name}"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AuditEvent"
  }

  enabled_log {
    category = "AzurePolicyEvaluationDetails"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
