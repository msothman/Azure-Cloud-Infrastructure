// =============================================================================
// Azure Cloud Infrastructure - Main Bicep Template
// =============================================================================
//
// Deploys complete Azure infrastructure including:
//   - Virtual Network with segmented subnets
//   - Network Security Groups
//   - VM Scale Set with auto-scaling
//   - Application VMs
//   - Azure SQL Database
//   - Azure Storage Account
//   - Load Balancer
//   - Monitoring and Backup
//
// Usage:
//   az deployment group create \
//     --resource-group rg-infra-dev-uksouth-001 \
//     --template-file main.bicep \
//     --parameters parameters/dev.parameters.json
//
// =============================================================================

targetScope = 'resourceGroup'

// =============================================================================
// Parameters
// =============================================================================

@description('Project name for resource naming')
@minLength(2)
@maxLength(10)
param project string = 'infra'

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Owner of the resources')
param owner string = 'Mohammad Othman'

@description('Address space for the virtual network')
param vnetAddressSpace string = '10.0.0.0/16'

@description('CIDR for web subnet')
param subnetWebCidr string = '10.0.1.0/24'

@description('CIDR for app subnet')
param subnetAppCidr string = '10.0.2.0/24'

@description('CIDR for data subnet')
param subnetDataCidr string = '10.0.3.0/24'

@description('CIDR for management subnet')
param subnetMgmtCidr string = '10.0.4.0/24'

@description('VM size')
param vmSize string = 'Standard_B2s'

@description('VMSS SKU')
param vmssSku string = 'Standard_B2s'

@description('Initial VMSS instance count')
@minValue(1)
@maxValue(10)
param vmssInstanceCount int = 1

@description('Minimum VMSS instances')
param vmssMinInstances int = 1

@description('Maximum VMSS instances')
param vmssMaxInstances int = 2

@description('Admin username for VMs')
param adminUsername string = 'azureadmin'

@description('SSH public key for VMs')
@secure()
param sshPublicKey string

@description('SQL admin username')
param sqlAdminUsername string = 'sqladmin'

@description('SQL admin password')
@secure()
param sqlAdminPassword string

@description('SQL Database SKU')
param sqlSkuName string = 'Basic'

@description('SQL Database max size in GB')
param sqlMaxSizeGb int = 2

@description('Enable zone redundancy for SQL')
param sqlZoneRedundant bool = false

@description('Storage replication type')
@allowed(['LRS', 'GRS', 'RAGRS', 'ZRS'])
param storageReplicationType string = 'LRS'

@description('Log retention days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Alert email address')
param alertEmail string = ''

// =============================================================================
// Variables
// =============================================================================

var namePrefix = '${project}-${environment}-${location}'
var isProduction = environment == 'prod'

var tags = {
  Project: 'cloud-infrastructure'
  Environment: environment
  Owner: owner
  ManagedBy: 'Bicep'
  CostCenter: 'Learning'
  Application: 'WebApp'
}

// =============================================================================
// Modules
// =============================================================================

// Compute Module (VMs and VMSS)
module compute 'modules/compute.bicep' = {
  name: 'compute-deployment'
  params: {
    location: location
    environment: environment
    project: project
    tags: tags
    subnetWebId: networking.outputs.subnetWebId
    subnetAppId: networking.outputs.subnetAppId
    vmSize: vmSize
    vmssSku: vmssSku
    vmssInstanceCount: vmssInstanceCount
    vmssMinInstances: vmssMinInstances
    vmssMaxInstances: vmssMaxInstances
    adminUsername: adminUsername
    sshPublicKey: sshPublicKey
    loadBalancerBackendPoolId: networking.outputs.loadBalancerBackendPoolId
    loadBalancerProbeId: networking.outputs.loadBalancerHttpProbeId
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    isProduction: isProduction
  }
}

// Storage Module
module storage 'modules/storage.bicep' = {
  name: 'storage-deployment'
  params: {
    location: location
    environment: environment
    project: project
    tags: tags
    replicationType: storageReplicationType
    subnetAppId: networking.outputs.subnetAppId
    subnetDataId: networking.outputs.subnetDataId
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    isProduction: isProduction
    logRetentionDays: logRetentionDays
  }
}

// Database Module
module database 'modules/database.bicep' = {
  name: 'database-deployment'
  params: {
    location: location
    environment: environment
    project: project
    tags: tags
    sqlAdminUsername: sqlAdminUsername
    sqlAdminPassword: sqlAdminPassword
    sqlSkuName: sqlSkuName
    sqlMaxSizeGb: sqlMaxSizeGb
    sqlZoneRedundant: sqlZoneRedundant
    subnetAppId: networking.outputs.subnetAppId
    subnetDataId: networking.outputs.subnetDataId
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    storageAccountEndpoint: storage.outputs.primaryBlobEndpoint
    storageAccountKey: storage.outputs.primaryAccessKey
    isProduction: isProduction
    logRetentionDays: logRetentionDays
    alertEmail: alertEmail
  }
}

// Monitoring Module (deployed first as other modules depend on it)
module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring-deployment'
  params: {
    location: location
    environment: environment
    project: project
    tags: tags
    logRetentionDays: logRetentionDays
    alertEmail: alertEmail
    isProduction: isProduction
  }
}

// Networking Module
module networking 'modules/networking.bicep' = {
  name: 'networking-deployment'
  params: {
    location: location
    environment: environment
    project: project
    tags: tags
    vnetAddressSpace: vnetAddressSpace
    subnetWebCidr: subnetWebCidr
    subnetAppCidr: subnetAppCidr
    subnetDataCidr: subnetDataCidr
    subnetMgmtCidr: subnetMgmtCidr
    isProduction: isProduction
  }
}

// =============================================================================
// Outputs
// =============================================================================

output resourceGroupName string = resourceGroup().name
output vnetId string = networking.outputs.vnetId
output vnetName string = networking.outputs.vnetName
output loadBalancerPublicIp string = networking.outputs.loadBalancerPublicIp
output vmssId string = compute.outputs.vmssId
output vmssName string = compute.outputs.vmssName
output storageAccountName string = storage.outputs.storageAccountName
output sqlServerFqdn string = database.outputs.sqlServerFqdn
output sqlDatabaseName string = database.outputs.sqlDatabaseName
output logAnalyticsWorkspaceId string = monitoring.outputs.logAnalyticsWorkspaceId
