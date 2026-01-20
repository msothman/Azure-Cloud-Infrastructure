# =============================================================================
# Local Values
# =============================================================================

locals {
  # Naming convention: <type>-<workload>-<environment>-<region>-<instance>
  name_prefix = "${var.project}-${var.environment}-${var.location}"

  # Resource names
  resource_group_name = "rg-${var.project}-${var.environment}-${var.location}-001"
  vnet_name           = "vnet-${var.project}-${var.environment}-${var.location}-001"
  nsg_web_name        = "nsg-web-${var.environment}-${var.location}-001"
  nsg_app_name        = "nsg-app-${var.environment}-${var.location}-001"
  nsg_data_name       = "nsg-data-${var.environment}-${var.location}-001"
  nsg_mgmt_name       = "nsg-mgmt-${var.environment}-${var.location}-001"
  lb_name             = "lb-${var.project}-${var.environment}-${var.location}-001"
  vmss_name           = "vmss-web-${var.environment}-${var.location}"
  vm_app_name         = "vm-app-${var.environment}-${var.location}-001"
  sql_server_name     = "sql-${var.project}-${var.environment}-${var.location}"
  sql_database_name   = "sqldb-${var.project}-${var.environment}"
  recovery_vault_name = "rsv-${var.project}-${var.environment}-${var.location}"
  log_analytics_name  = "log-${var.project}-${var.environment}-${var.location}"
  key_vault_name      = "kv-${var.project}-${var.environment}-${var.location_short}"
  action_group_name   = "ag-${var.project}-${var.environment}-${var.location}"

  # Storage account name (no hyphens, max 24 chars) - uses short location code
  storage_account_name = "st${var.project}${var.environment}${var.location_short}001"

  # Common tags applied to all resources
  common_tags = {
    Project     = "cloud-infrastructure"
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "Terraform"
    CostCenter  = "Learning"
    Application = "WebApp"
    CreatedDate = formatdate("YYYY-MM-DD", timestamp())
  }

  # Environment-specific configurations
  is_production = var.environment == "prod"

  # Auto-scaling thresholds
  scale_out_cpu_threshold = 75
  scale_in_cpu_threshold  = 25

  # Subnet configurations
  subnets = {
    web = {
      name             = "snet-web-${var.environment}-${var.location}-001"
      address_prefixes = [var.subnet_web_cidr]
    }
    app = {
      name             = "snet-app-${var.environment}-${var.location}-001"
      address_prefixes = [var.subnet_app_cidr]
    }
    data = {
      name             = "snet-data-${var.environment}-${var.location}-001"
      address_prefixes = [var.subnet_data_cidr]
    }
    mgmt = {
      name             = "snet-mgmt-${var.environment}-${var.location}-001"
      address_prefixes = [var.subnet_mgmt_cidr]
    }
  }
}
