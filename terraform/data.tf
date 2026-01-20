# =============================================================================
# Data Sources
# =============================================================================

# Current Azure client configuration
data "azurerm_client_config" "current" {}

# Get current subscription
data "azurerm_subscription" "current" {}

# Random suffix for globally unique names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

# Random password for SQL admin (if not provided)
resource "random_password" "sql_admin" {
  length           = 24
  special          = true
  override_special = "!@#$%^&*"
  min_lower        = 2
  min_upper        = 2
  min_numeric      = 2
  min_special      = 2
}

# SSH Key Generation (optional)
resource "tls_private_key" "ssh" {
  count     = var.generate_ssh_key ? 1 : 0
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Local for resolved SSH public key
locals {
  ssh_public_key = var.generate_ssh_key ? tls_private_key.ssh[0].public_key_openssh : file(var.ssh_public_key_path)
  sql_password   = var.sql_admin_password != "" ? var.sql_admin_password : random_password.sql_admin.result
}
