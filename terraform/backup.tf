# =============================================================================
# Recovery Services Vault
# =============================================================================

resource "azurerm_recovery_services_vault" "main" {
  name                = local.recovery_vault_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "Standard"
  soft_delete_enabled = true

  # Cross-region restore for production
  cross_region_restore_enabled = local.is_production

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# =============================================================================
# Backup Policy for VMs
# =============================================================================

resource "azurerm_backup_policy_vm" "daily" {
  name                = "backup-policy-daily"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name

  timezone = "UTC"

  backup {
    frequency = "Daily"
    time      = "23:00"
  }

  # Instant restore retention
  instant_restore_retention_days = local.is_production ? 5 : 2

  # Daily retention
  retention_daily {
    count = var.backup_retention_daily
  }

  # Weekly retention (Sunday backups)
  dynamic "retention_weekly" {
    for_each = var.backup_retention_weekly > 0 ? [1] : []
    content {
      count    = var.backup_retention_weekly
      weekdays = ["Sunday"]
    }
  }

  # Monthly retention (First Sunday of month)
  dynamic "retention_monthly" {
    for_each = var.backup_retention_monthly > 0 ? [1] : []
    content {
      count    = var.backup_retention_monthly
      weekdays = ["Sunday"]
      weeks    = ["First"]
    }
  }

  # Yearly retention (production only)
  dynamic "retention_yearly" {
    for_each = local.is_production ? [1] : []
    content {
      count    = 5
      weekdays = ["Sunday"]
      weeks    = ["First"]
      months   = ["January"]
    }
  }
}

# =============================================================================
# Backup Policy for VMs (Hourly - Production Only)
# =============================================================================

resource "azurerm_backup_policy_vm" "hourly" {
  count               = local.is_production ? 1 : 0
  name                = "backup-policy-hourly"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name

  timezone = "UTC"

  backup {
    frequency     = "Hourly"
    time          = "00:00"
    hour_duration = 8
    hour_interval = 4 # Every 4 hours during the 8-hour window
  }

  instant_restore_retention_days = 5

  retention_daily {
    count = 30
  }

  retention_weekly {
    count    = 12
    weekdays = ["Sunday"]
  }

  retention_monthly {
    count    = 12
    weekdays = ["Sunday"]
    weeks    = ["First"]
  }

  retention_yearly {
    count    = 5
    weekdays = ["Sunday"]
    weeks    = ["First"]
    months   = ["January"]
  }
}

# =============================================================================
# VM Backup Protection
# =============================================================================

resource "azurerm_backup_protected_vm" "app" {
  count               = var.use_existing_network ? 0 : 1
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name
  source_vm_id        = azurerm_linux_virtual_machine.app[0].id
  backup_policy_id    = azurerm_backup_policy_vm.daily.id

  depends_on = [azurerm_linux_virtual_machine.app]
}

# =============================================================================
# Diagnostic Settings for Recovery Vault
# =============================================================================

resource "azurerm_monitor_diagnostic_setting" "recovery_vault" {
  name                       = "diag-${local.recovery_vault_name}"
  target_resource_id         = azurerm_recovery_services_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "CoreAzureBackup"
  }

  enabled_log {
    category = "AddonAzureBackupJobs"
  }

  enabled_log {
    category = "AddonAzureBackupAlerts"
  }

  enabled_log {
    category = "AddonAzureBackupPolicy"
  }

  enabled_log {
    category = "AddonAzureBackupStorage"
  }

  enabled_log {
    category = "AddonAzureBackupProtectedInstance"
  }
}

# =============================================================================
# Backup Alerts
# =============================================================================

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "backup_failure" {
  count               = local.is_production ? 1 : 0
  name                = "alert-backup-failure-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  description         = "Alert when backup jobs fail"
  severity            = 1 # Error

  evaluation_frequency = "PT1H"
  window_duration      = "PT1H"
  scopes               = [azurerm_log_analytics_workspace.main.id]

  criteria {
    query                   = <<-QUERY
      AzureDiagnostics
      | where Category == "AddonAzureBackupJobs"
      | where JobOperation_s == "Backup"
      | where JobStatus_s == "Failed"
      | summarize FailedJobs = count() by bin(TimeGenerated, 1h), BackupItemFriendlyName_s
    QUERY
    time_aggregation_method = "Count"
    threshold               = 0
    operator                = "GreaterThan"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.main.id]
  }

  auto_mitigation_enabled = true

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}
