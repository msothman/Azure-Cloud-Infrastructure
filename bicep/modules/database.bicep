// =============================================================================
// Database Module
// =============================================================================

@description('Azure region')
param location string

@description('Environment name')
param environment string

@description('Project name')
param project string

@description('Resource tags')
param tags object

@description('SQL admin username')
param sqlAdminUsername string

@description('SQL admin password')
@secure()
param sqlAdminPassword string

@description('SQL Database SKU')
param sqlSkuName string

@description('SQL Database max size in GB')
param sqlMaxSizeGb int

@description('Enable zone redundancy')
param sqlZoneRedundant bool

@description('App subnet ID')
param subnetAppId string

@description('Data subnet ID')
param subnetDataId string

@description('Log Analytics workspace ID')
param logAnalyticsWorkspaceId string

@description('Storage account endpoint for auditing')
param storageAccountEndpoint string

@description('Storage account key for auditing')
@secure()
param storageAccountKey string

@description('Is production environment')
param isProduction bool

@description('Log retention days')
param logRetentionDays int

@description('Alert email')
param alertEmail string

// =============================================================================
// Variables
// =============================================================================

var sqlServerName = 'sql-${project}-${environment}-${location}'
var sqlDatabaseName = 'sqldb-${project}-${environment}'

// =============================================================================
// SQL Server
// =============================================================================

resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: sqlServerName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
    publicNetworkAccess: isProduction ? 'Disabled' : 'Enabled'
  }
}

// =============================================================================
// SQL Database
// =============================================================================

resource sqlDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' = {
  parent: sqlServer
  name: sqlDatabaseName
  location: location
  tags: tags
  sku: {
    name: sqlSkuName
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: sqlMaxSizeGb * 1073741824 // Convert GB to bytes
    zoneRedundant: sqlZoneRedundant
    readScale: isProduction && sqlSkuName != 'Basic' ? 'Enabled' : 'Disabled'
    requestedBackupStorageRedundancy: isProduction ? 'Geo' : 'Local'
  }
}

// =============================================================================
// SQL Firewall Rules
// =============================================================================

resource firewallAzureServices 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// =============================================================================
// SQL VNet Rules
// =============================================================================

resource vnetRuleApp 'Microsoft.Sql/servers/virtualNetworkRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'vnet-rule-app'
  properties: {
    virtualNetworkSubnetId: subnetAppId
    ignoreMissingVnetServiceEndpoint: false
  }
}

resource vnetRuleData 'Microsoft.Sql/servers/virtualNetworkRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'vnet-rule-data'
  properties: {
    virtualNetworkSubnetId: subnetDataId
    ignoreMissingVnetServiceEndpoint: false
  }
}

// =============================================================================
// SQL Auditing
// =============================================================================

resource sqlAudit 'Microsoft.Sql/servers/auditingSettings@2023-05-01-preview' = {
  parent: sqlServer
  name: 'default'
  properties: {
    state: 'Enabled'
    storageEndpoint: storageAccountEndpoint
    storageAccountAccessKey: storageAccountKey
    retentionDays: logRetentionDays
    isAzureMonitorTargetEnabled: true
  }
}

// =============================================================================
// Short-Term Retention Policy
// =============================================================================

resource shortTermRetention 'Microsoft.Sql/servers/databases/backupShortTermRetentionPolicies@2023-05-01-preview' = {
  parent: sqlDatabase
  name: 'default'
  properties: {
    retentionDays: isProduction ? 35 : 7
    diffBackupIntervalInHours: isProduction ? 12 : 24
  }
}

// =============================================================================
// Long-Term Retention Policy (Production Only)
// =============================================================================

resource longTermRetention 'Microsoft.Sql/servers/databases/backupLongTermRetentionPolicies@2023-05-01-preview' = if (isProduction) {
  parent: sqlDatabase
  name: 'default'
  properties: {
    weeklyRetention: 'P4W'
    monthlyRetention: 'P12M'
    yearlyRetention: 'P5Y'
    weekOfYear: 1
  }
}

// =============================================================================
// Diagnostic Settings
// =============================================================================

resource diagnosticSetting 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${sqlDatabaseName}'
  scope: sqlDatabase
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'SQLInsights'
        enabled: true
      }
      {
        category: 'AutomaticTuning'
        enabled: true
      }
      {
        category: 'QueryStoreRuntimeStatistics'
        enabled: true
      }
      {
        category: 'QueryStoreWaitStatistics'
        enabled: true
      }
      {
        category: 'Errors'
        enabled: true
      }
      {
        category: 'DatabaseWaitStatistics'
        enabled: true
      }
      {
        category: 'Timeouts'
        enabled: true
      }
      {
        category: 'Blocks'
        enabled: true
      }
      {
        category: 'Deadlocks'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Basic'
        enabled: true
      }
      {
        category: 'InstanceAndAppAdvanced'
        enabled: true
      }
      {
        category: 'WorkloadManagement'
        enabled: true
      }
    ]
  }
}

// =============================================================================
// Outputs
// =============================================================================

output sqlServerName string = sqlServer.name
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output sqlDatabaseName string = sqlDatabase.name
output sqlServerId string = sqlServer.id
