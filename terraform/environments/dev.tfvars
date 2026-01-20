# =============================================================================
# Development Environment Configuration
# =============================================================================

# Project Settings
project        = "infra"
environment    = "dev"
location       = "northeurope"
location_short = "neu"
owner          = "Mohammad Othman"

# Integration (set to true to use existing VNet from Cloud Architecture project)
use_existing_network         = false
existing_vnet_name           = ""
existing_vnet_resource_group = ""

# Network Configuration
vnet_address_space = ["10.0.0.0/16"]
subnet_web_cidr    = "10.0.1.0/24"
subnet_app_cidr    = "10.0.2.0/24"
subnet_data_cidr   = "10.0.3.0/24"
subnet_mgmt_cidr   = "10.0.4.0/24"

# Compute Configuration (1-core VM to fit within 4-core quota)
vm_size             = "Standard_DS1_v2"
vmss_sku            = "Standard_D2s_v3"
vmss_instance_count = 1
vmss_min_instances  = 1
vmss_max_instances  = 2
admin_username      = "azureadmin"
generate_ssh_key    = true

# Database Configuration (Basic tier for development)
sql_admin_username = "sqladmin"
sql_sku_name       = "Basic"
sql_max_size_gb    = 2
sql_zone_redundant = false

# Storage Configuration (Local redundancy for development)
storage_replication_type = "LRS"

# Monitoring Configuration
log_retention_days = 30
alert_email        = ""

# Backup Configuration (Minimal for development)
backup_retention_daily   = 7
backup_retention_weekly  = 0
backup_retention_monthly = 0

# Security Configuration
allowed_ips                  = []
enable_public_network_access = true  # Enabled for development only
