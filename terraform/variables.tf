# =============================================================================
# Project Configuration
# =============================================================================

variable "project" {
  description = "Project name used in resource naming"
  type        = string
  default     = "infra"

  validation {
    condition     = can(regex("^[a-z0-9]{2,10}$", var.project))
    error_message = "Project name must be 2-10 lowercase alphanumeric characters."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "uksouth"
}

variable "location_short" {
  description = "Short location code for resources with name length limits"
  type        = string
  default     = "uks"
}

variable "owner" {
  description = "Owner of the resources"
  type        = string
  default     = "Mohammad Othman"
}

# =============================================================================
# Integration Configuration (Optional - for Cloud Architecture integration)
# =============================================================================

variable "use_existing_network" {
  description = "Set to true to use existing VNet from Cloud Architecture project"
  type        = bool
  default     = false
}

variable "existing_vnet_name" {
  description = "Name of existing VNet (if use_existing_network is true)"
  type        = string
  default     = ""
}

variable "existing_vnet_resource_group" {
  description = "Resource group of existing VNet (if use_existing_network is true)"
  type        = string
  default     = ""
}

# =============================================================================
# Network Configuration
# =============================================================================

variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "subnet_web_cidr" {
  description = "CIDR block for web subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "subnet_app_cidr" {
  description = "CIDR block for application subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "subnet_data_cidr" {
  description = "CIDR block for data subnet"
  type        = string
  default     = "10.0.3.0/24"
}

variable "subnet_mgmt_cidr" {
  description = "CIDR block for management subnet"
  type        = string
  default     = "10.0.4.0/24"
}

# =============================================================================
# Compute Configuration
# =============================================================================

variable "vm_size" {
  description = "Size of virtual machines"
  type        = string
  default     = "Standard_B2s"
}

variable "vmss_sku" {
  description = "Size of VM Scale Set instances"
  type        = string
  default     = "Standard_B2s"
}

variable "vmss_instance_count" {
  description = "Initial number of VMSS instances"
  type        = number
  default     = 1

  validation {
    condition     = var.vmss_instance_count >= 1 && var.vmss_instance_count <= 10
    error_message = "VMSS instance count must be between 1 and 10."
  }
}

variable "vmss_min_instances" {
  description = "Minimum number of VMSS instances for auto-scaling"
  type        = number
  default     = 1
}

variable "vmss_max_instances" {
  description = "Maximum number of VMSS instances for auto-scaling"
  type        = number
  default     = 2
}

variable "admin_username" {
  description = "Administrator username for VMs"
  type        = string
  default     = "azureadmin"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key file"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "generate_ssh_key" {
  description = "Generate SSH key pair if true, use existing if false"
  type        = bool
  default     = true
}

# =============================================================================
# Database Configuration
# =============================================================================

variable "sql_admin_username" {
  description = "SQL Server administrator username"
  type        = string
  default     = "sqladmin"
  sensitive   = true
}

variable "sql_admin_password" {
  description = "SQL Server administrator password (auto-generated if empty)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "sql_sku_name" {
  description = "SQL Database SKU name"
  type        = string
  default     = "Basic"
}

variable "sql_max_size_gb" {
  description = "Maximum size of SQL Database in GB"
  type        = number
  default     = 2
}

variable "sql_zone_redundant" {
  description = "Enable zone redundancy for SQL Database"
  type        = bool
  default     = false
}

variable "aad_admin_username" {
  description = "Azure AD administrator username for SQL"
  type        = string
  default     = ""
}

variable "aad_admin_object_id" {
  description = "Azure AD administrator object ID for SQL"
  type        = string
  default     = ""
}

# =============================================================================
# Storage Configuration
# =============================================================================

variable "storage_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS"], var.storage_replication_type)
    error_message = "Storage replication must be LRS, GRS, RAGRS, or ZRS."
  }
}

# =============================================================================
# Monitoring Configuration
# =============================================================================

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}

variable "alert_email" {
  description = "Email address for alert notifications"
  type        = string
  default     = ""
}

# =============================================================================
# Backup Configuration
# =============================================================================

variable "backup_retention_daily" {
  description = "Number of daily backups to retain"
  type        = number
  default     = 7
}

variable "backup_retention_weekly" {
  description = "Number of weekly backups to retain"
  type        = number
  default     = 4
}

variable "backup_retention_monthly" {
  description = "Number of monthly backups to retain"
  type        = number
  default     = 6
}

# =============================================================================
# Security Configuration
# =============================================================================

variable "allowed_ips" {
  description = "List of IP addresses allowed to access resources"
  type        = list(string)
  default     = []
}

variable "enable_public_network_access" {
  description = "Enable public network access for SQL and Storage (should be false for production)"
  type        = bool
  default     = false
}

# =============================================================================
# Auto-scaling Thresholds
# =============================================================================

variable "vmss_memory_threshold_bytes" {
  description = "Memory threshold in bytes for VMSS scale-out (scale when available memory below this)"
  type        = number
  default     = 858993459  # ~20% of 4GB = 0.8GB available = 80% used triggers scale-out
}

variable "storage_capacity_threshold_bytes" {
  description = "Storage capacity threshold in bytes for alerting"
  type        = number
  default     = 85899345920  # 80GB threshold for storage alerts
}
