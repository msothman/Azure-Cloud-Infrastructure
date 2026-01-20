# =============================================================================
# Azure Cloud Infrastructure - Main Configuration
# =============================================================================
#
# This Terraform configuration deploys a complete Azure infrastructure for a
# scalable web application, including:
#
#   - Virtual Network with segmented subnets (Web, App, Data, Management)
#   - Network Security Groups with defence-in-depth rules
#   - VM Scale Set with auto-scaling for the web tier
#   - Application VMs for the application tier
#   - Azure SQL Database with backup and security
#   - Azure Storage Account with lifecycle management
#   - Azure Load Balancer for traffic distribution
#   - Azure Monitor with Log Analytics and alerting
#   - Azure Backup with Recovery Services Vault
#
# Usage:
#   terraform init
#   terraform plan -var-file="environments/dev.tfvars"
#   terraform apply -var-file="environments/dev.tfvars"
#
# =============================================================================

# This file serves as the main entry point and documentation for the
# Terraform configuration. All resources are organised into separate files
# by component type for maintainability.
#
# File Structure:
#   - versions.tf      : Terraform and provider version constraints
#   - providers.tf     : Provider configurations
#   - variables.tf     : Input variable definitions
#   - locals.tf        : Local values and naming conventions
#   - data.tf          : Data sources and random generators
#   - resource-group.tf: Resource group
#   - networking.tf    : VNet, subnets, NSGs
#   - load-balancer.tf : Load balancer and public IP
#   - virtual-machines.tf: Application tier VMs
#   - vmss.tf          : VM Scale Set with auto-scaling
#   - storage.tf       : Storage account and lifecycle policies
#   - database.tf      : SQL Server and database
#   - monitoring.tf    : Log Analytics, alerts, diagnostics
#   - backup.tf        : Recovery Services Vault and policies
#   - outputs.tf       : Output values
#
# Environments:
#   - environments/dev.tfvars  : Development environment
#   - environments/prod.tfvars : Production environment
#
# =============================================================================
