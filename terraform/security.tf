# =============================================================================
# Security Configuration
# =============================================================================
# Enterprise security controls including:
# - Microsoft Defender for Cloud
# - Security alerts
# - Compliance policies
# - Role assignments
# =============================================================================

# =============================================================================
# Role Assignments for Managed Identities
# =============================================================================

# VMSS - Storage Blob Data Contributor
resource "azurerm_role_assignment" "vmss_storage" {
  count                = var.use_existing_network ? 0 : 1
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_virtual_machine_scale_set.web[0].identity[0].principal_id

  depends_on = [azurerm_linux_virtual_machine_scale_set.web]
}

# App VM - Storage Blob Data Contributor
resource "azurerm_role_assignment" "vm_app_storage" {
  count                = var.use_existing_network ? 0 : 1
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_virtual_machine.app[0].identity[0].principal_id

  depends_on = [azurerm_linux_virtual_machine.app]
}

# VMSS - Monitoring Metrics Publisher
resource "azurerm_role_assignment" "vmss_monitoring" {
  count                = var.use_existing_network ? 0 : 1
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Monitoring Metrics Publisher"
  principal_id         = azurerm_linux_virtual_machine_scale_set.web[0].identity[0].principal_id

  depends_on = [azurerm_linux_virtual_machine_scale_set.web]
}

# App VM - Monitoring Metrics Publisher
resource "azurerm_role_assignment" "vm_app_monitoring" {
  count                = var.use_existing_network ? 0 : 1
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Monitoring Metrics Publisher"
  principal_id         = azurerm_linux_virtual_machine.app[0].identity[0].principal_id

  depends_on = [azurerm_linux_virtual_machine.app]
}

# =============================================================================
# Security Alerts
# =============================================================================

# Unauthorized Access Alert
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "unauthorized_access" {
  name                = "alert-unauthorized-access-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  description         = "Alert on potential unauthorized access attempts"
  severity            = 0 # Critical

  evaluation_frequency = "PT5M"
  window_duration      = "PT5M"
  scopes               = [azurerm_log_analytics_workspace.main.id]

  criteria {
    query                   = <<-QUERY
      AzureActivity
      | where CategoryValue == "Administrative"
      | where ActivityStatusValue == "Failure"
      | where OperationNameValue contains "delete" or OperationNameValue contains "write"
      | summarize FailedAttempts = count() by Caller, bin(TimeGenerated, 5m)
      | where FailedAttempts > 3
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

# Key Vault Access Alert
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "keyvault_access" {
  name                = "alert-keyvault-access-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  description         = "Alert on unusual Key Vault access patterns"
  severity            = 1 # Error

  evaluation_frequency = "PT5M"
  window_duration      = "PT5M"
  scopes               = [azurerm_log_analytics_workspace.main.id]

  criteria {
    query                   = <<-QUERY
      AzureDiagnostics
      | where ResourceProvider == "MICROSOFT.KEYVAULT"
      | where ResultType != "Success"
      | summarize FailedAttempts = count() by CallerIPAddress, bin(TimeGenerated, 5m)
      | where FailedAttempts > 5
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

# Resource Deletion Alert
resource "azurerm_monitor_activity_log_alert" "resource_deletion" {
  name                = "alert-resource-deletion-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_resource_group.main.id]
  description         = "Alert when critical resources are deleted"

  criteria {
    operation_name = "Microsoft.Resources/subscriptions/resourceGroups/delete"
    category       = "Administrative"
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# NSG Rule Change Alert
resource "azurerm_monitor_activity_log_alert" "nsg_change" {
  name                = "alert-nsg-change-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_resource_group.main.id]
  description         = "Alert when NSG rules are modified"

  criteria {
    operation_name = "Microsoft.Network/networkSecurityGroups/securityRules/write"
    category       = "Administrative"
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# NOTE: NSG Flow Logs are deprecated (retired September 2027)
# New creations blocked after June 2025. Use VNet Flow Logs instead.
# See: https://learn.microsoft.com/en-us/azure/network-watcher/nsg-flow-logs-migrate
