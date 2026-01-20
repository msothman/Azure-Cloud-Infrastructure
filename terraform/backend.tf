# =============================================================================
# Terraform Backend Configuration
# =============================================================================
# Remote state storage using Azure Storage Account
#
# IMPORTANT: Before using remote state, create the storage account:
#
#   az group create --name rg-tfstate-uksouth --location uksouth
#   az storage account create \
#     --name sttfstateuksouth001 \
#     --resource-group rg-tfstate-uksouth \
#     --location uksouth \
#     --sku Standard_LRS \
#     --encryption-services blob
#   az storage container create \
#     --name tfstate \
#     --account-name sttfstateuksouth001
#
# Then uncomment the backend block below.
# =============================================================================

# Uncomment for remote state (recommended for team environments)
# terraform {
#   backend "azurerm" {
#     resource_group_name  = "rg-tfstate-uksouth"
#     storage_account_name = "sttfstateuksouth001"
#     container_name       = "tfstate"
#     key                  = "cloud-infrastructure.tfstate"
#
#     # Optional: Use Azure AD authentication instead of storage key
#     # use_azuread_auth     = true
#   }
# }

# =============================================================================
# State Locking
# =============================================================================
# When using Azure Storage backend, state locking is automatic via blob leases.
# This prevents concurrent modifications to the state file.
#
# For local development, use local state (default)
# For production/team environments, use remote state with the backend above
# =============================================================================
