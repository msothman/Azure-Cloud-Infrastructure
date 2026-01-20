# =============================================================================
# Resource Group Outputs
# =============================================================================

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

output "resource_group_location" {
  description = "Location of the resource group"
  value       = azurerm_resource_group.main.location
}

# =============================================================================
# Network Outputs
# =============================================================================

output "vnet_id" {
  description = "ID of the virtual network"
  value       = local.vnet_id
}

output "vnet_name" {
  description = "Name of the virtual network"
  value       = local.vnet_name_resolved
}

output "subnet_web_id" {
  description = "ID of the web subnet"
  value       = var.use_existing_network ? null : azurerm_subnet.web[0].id
}

output "subnet_app_id" {
  description = "ID of the application subnet"
  value       = var.use_existing_network ? null : azurerm_subnet.app[0].id
}

output "subnet_data_id" {
  description = "ID of the data subnet"
  value       = var.use_existing_network ? null : azurerm_subnet.data[0].id
}

output "load_balancer_public_ip" {
  description = "Public IP address of the load balancer"
  value       = azurerm_public_ip.lb.ip_address
}

output "load_balancer_fqdn" {
  description = "FQDN of the load balancer public IP"
  value       = azurerm_public_ip.lb.fqdn
}

# =============================================================================
# Compute Outputs
# =============================================================================

output "vmss_id" {
  description = "ID of the VM Scale Set"
  value       = var.use_existing_network ? null : azurerm_linux_virtual_machine_scale_set.web[0].id
}

output "vmss_name" {
  description = "Name of the VM Scale Set"
  value       = var.use_existing_network ? null : azurerm_linux_virtual_machine_scale_set.web[0].name
}

output "vmss_identity_principal_id" {
  description = "Principal ID of the VMSS managed identity"
  value       = var.use_existing_network ? null : azurerm_linux_virtual_machine_scale_set.web[0].identity[0].principal_id
}

output "vm_app_id" {
  description = "ID of the application VM"
  value       = var.use_existing_network ? null : azurerm_linux_virtual_machine.app[0].id
}

output "vm_app_private_ip" {
  description = "Private IP address of the application VM"
  value       = var.use_existing_network ? null : azurerm_network_interface.app[0].private_ip_address
}

# =============================================================================
# Storage Outputs
# =============================================================================

output "storage_account_name" {
  description = "Name of the storage account"
  value       = azurerm_storage_account.main.name
}

output "storage_account_id" {
  description = "ID of the storage account"
  value       = azurerm_storage_account.main.id
}

output "storage_primary_blob_endpoint" {
  description = "Primary blob endpoint of the storage account"
  value       = azurerm_storage_account.main.primary_blob_endpoint
}

output "storage_primary_connection_string" {
  description = "Primary connection string for the storage account"
  value       = azurerm_storage_account.main.primary_connection_string
  sensitive   = true
}

# =============================================================================
# Database Outputs
# =============================================================================

output "sql_server_name" {
  description = "Name of the SQL Server"
  value       = azurerm_mssql_server.main.name
}

output "sql_server_fqdn" {
  description = "Fully qualified domain name of the SQL Server"
  value       = azurerm_mssql_server.main.fully_qualified_domain_name
}

output "sql_database_name" {
  description = "Name of the SQL Database"
  value       = azurerm_mssql_database.main.name
}

output "sql_connection_string" {
  description = "ADO.NET connection string for the SQL Database"
  value       = "Server=tcp:${azurerm_mssql_server.main.fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.main.name};Persist Security Info=False;User ID=${var.sql_admin_username};Password=<password>;MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  sensitive   = true
}

# =============================================================================
# Monitoring Outputs
# =============================================================================

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.name
}

output "log_analytics_primary_shared_key" {
  description = "Primary shared key for the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.primary_shared_key
  sensitive   = true
}

# =============================================================================
# Backup Outputs
# =============================================================================

output "recovery_vault_name" {
  description = "Name of the Recovery Services vault"
  value       = azurerm_recovery_services_vault.main.name
}

output "recovery_vault_id" {
  description = "ID of the Recovery Services vault"
  value       = azurerm_recovery_services_vault.main.id
}

# =============================================================================
# SSH Key Output
# =============================================================================
# NOTE: SSH private key is stored securely in Key Vault, not exposed in outputs
# Retrieve via: az keyvault secret show --vault-name <vault-name> --name ssh-private-key

output "ssh_public_key" {
  description = "SSH public key used for VMs"
  value       = local.ssh_public_key
}

# =============================================================================
# Integration Outputs (for Cloud Architecture project)
# =============================================================================

output "integration_info" {
  description = "Information for integrating with Cloud Architecture project"
  value = {
    resource_group_name = azurerm_resource_group.main.name
    vnet_id             = local.vnet_id
    subnet_ids = var.use_existing_network ? {} : {
      web  = azurerm_subnet.web[0].id
      app  = azurerm_subnet.app[0].id
      data = azurerm_subnet.data[0].id
      mgmt = azurerm_subnet.mgmt[0].id
    }
    log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
    storage_account_id         = azurerm_storage_account.main.id
  }
}

# =============================================================================
# Key Vault Outputs
# =============================================================================

output "key_vault_id" {
  description = "ID of the Key Vault"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

# =============================================================================
# Network Security Group Outputs
# =============================================================================

output "nsg_web_id" {
  description = "ID of the web tier NSG"
  value       = azurerm_network_security_group.web.id
}

output "nsg_app_id" {
  description = "ID of the app tier NSG"
  value       = azurerm_network_security_group.app.id
}

output "nsg_data_id" {
  description = "ID of the data tier NSG"
  value       = azurerm_network_security_group.data.id
}

# =============================================================================
# Managed Identity Outputs
# =============================================================================

output "vmss_identity_tenant_id" {
  description = "Tenant ID of the VMSS managed identity"
  value       = var.use_existing_network ? null : azurerm_linux_virtual_machine_scale_set.web[0].identity[0].tenant_id
}

output "vm_app_identity_principal_id" {
  description = "Principal ID of the App VM managed identity"
  value       = var.use_existing_network ? null : azurerm_linux_virtual_machine.app[0].identity[0].principal_id
}
