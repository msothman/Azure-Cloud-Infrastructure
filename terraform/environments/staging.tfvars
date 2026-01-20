# =============================================================================
# Staging Environment Configuration
# =============================================================================
# Staging environment mirrors production configuration at reduced scale
# Use for pre-production testing and validation
# =============================================================================

# Project Settings
project        = "infra"
environment    = "staging"
location       = "uksouth"
location_short = "uks"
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

# Compute Configuration (Production-like but smaller scale)
vm_size             = "Standard_B2ms"
vmss_sku            = "Standard_B2ms"
vmss_instance_count = 2
vmss_min_instances  = 2
vmss_max_instances  = 4
admin_username      = "azureadmin"
generate_ssh_key    = true

# Database Configuration (Standard tier like production)
sql_admin_username = "sqladmin"
sql_sku_name       = "S0"
sql_max_size_gb    = 50
sql_zone_redundant = false

# Storage Configuration (Same as production for testing)
storage_replication_type = "GRS"

# Monitoring Configuration
log_retention_days = 60
alert_email        = ""

# Backup Configuration (Production-like retention)
backup_retention_daily   = 14
backup_retention_weekly  = 8
backup_retention_monthly = 6

# Security Configuration
allowed_ips                  = []
enable_public_network_access = false  # Disabled for staging - mirrors production
