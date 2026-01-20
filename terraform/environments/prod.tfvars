# =============================================================================
# Production Environment Configuration
# =============================================================================

# Project Settings
project        = "infra"
environment    = "prod"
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

# Compute Configuration (Production-grade sizing)
vm_size             = "Standard_D2s_v3"
vmss_sku            = "Standard_D2s_v3"
vmss_instance_count = 2
vmss_min_instances  = 2
vmss_max_instances  = 10
admin_username      = "azureadmin"
generate_ssh_key    = true

# Database Configuration (Standard tier with zone redundancy)
sql_admin_username = "sqladmin"
sql_sku_name       = "S1"
sql_max_size_gb    = 250
sql_zone_redundant = true

# Storage Configuration (Geo-redundant for production)
storage_replication_type = "GRS"

# Monitoring Configuration (Extended retention)
log_retention_days = 90
alert_email        = ""

# Backup Configuration (Comprehensive for production)
backup_retention_daily   = 30
backup_retention_weekly  = 12
backup_retention_monthly = 12

# Security Configuration
allowed_ips                  = []
enable_public_network_access = false  # Disabled for production - use private endpoints
