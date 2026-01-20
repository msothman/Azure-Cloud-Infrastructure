// =============================================================================
// Storage Module
// =============================================================================

@description('Azure region')
param location string

@description('Environment name')
param environment string

@description('Project name')
param project string

@description('Resource tags')
param tags object

@description('Storage replication type')
param replicationType string

@description('App subnet ID')
param subnetAppId string

@description('Data subnet ID')
param subnetDataId string

@description('Log Analytics workspace ID')
param logAnalyticsWorkspaceId string

@description('Is production environment')
param isProduction bool

@description('Log retention days')
param logRetentionDays int

// =============================================================================
// Variables
// =============================================================================

var storageAccountName = 'st${project}${environment}${location}001'

// =============================================================================
// Storage Account
// =============================================================================

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: replicationType == 'LRS' ? 'Standard_LRS' : replicationType == 'GRS' ? 'Standard_GRS' : replicationType == 'RAGRS' ? 'Standard_RAGRS' : 'Standard_ZRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: true
    publicNetworkAccess: isProduction ? 'Disabled' : 'Enabled'
    networkAcls: {
      defaultAction: isProduction ? 'Deny' : 'Allow'
      bypass: 'AzureServices, Logging, Metrics'
      virtualNetworkRules: isProduction ? [
        {
          id: subnetAppId
          action: 'Allow'
        }
        {
          id: subnetDataId
          action: 'Allow'
        }
      ] : []
    }
  }
}

// =============================================================================
// Blob Service Properties
// =============================================================================

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    deleteRetentionPolicy: {
      enabled: true
      days: 30
    }
    containerDeleteRetentionPolicy: {
      enabled: true
      days: 30
    }
    isVersioningEnabled: true
    changeFeed: {
      enabled: isProduction
    }
  }
}

// =============================================================================
// Blob Containers
// =============================================================================

resource containerData 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'data'
  properties: {
    publicAccess: 'None'
  }
}

resource containerBackups 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'backups'
  properties: {
    publicAccess: 'None'
  }
}

resource containerLogs 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'logs'
  properties: {
    publicAccess: 'None'
  }
}

// =============================================================================
// Lifecycle Management Policy
// =============================================================================

resource lifecyclePolicy 'Microsoft.Storage/storageAccounts/managementPolicies@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    policy: {
      rules: [
        {
          name: 'archive-old-data'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              prefixMatch: ['data/']
              blobTypes: ['blockBlob']
            }
            actions: {
              baseBlob: {
                tierToCool: {
                  daysAfterModificationGreaterThan: 30
                }
                tierToArchive: {
                  daysAfterModificationGreaterThan: 90
                }
                delete: {
                  daysAfterModificationGreaterThan: 365
                }
              }
              snapshot: {
                delete: {
                  daysAfterCreationGreaterThan: 90
                }
              }
              version: {
                delete: {
                  daysAfterCreationGreaterThan: 90
                }
              }
            }
          }
        }
        {
          name: 'cleanup-logs'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              prefixMatch: ['logs/']
              blobTypes: ['blockBlob']
            }
            actions: {
              baseBlob: {
                tierToCool: {
                  daysAfterModificationGreaterThan: 30
                }
                delete: {
                  daysAfterModificationGreaterThan: logRetentionDays
                }
              }
            }
          }
        }
        {
          name: 'backup-retention'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              prefixMatch: ['backups/']
              blobTypes: ['blockBlob']
            }
            actions: {
              baseBlob: {
                tierToCool: {
                  daysAfterModificationGreaterThan: 7
                }
                tierToArchive: {
                  daysAfterModificationGreaterThan: 30
                }
                delete: {
                  daysAfterModificationGreaterThan: isProduction ? 365 : 90
                }
              }
            }
          }
        }
      ]
    }
  }
}

// =============================================================================
// Diagnostic Settings
// =============================================================================

resource diagnosticSetting 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${storageAccountName}'
  scope: blobService
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'StorageRead'
        enabled: true
      }
      {
        category: 'StorageWrite'
        enabled: true
      }
      {
        category: 'StorageDelete'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Transaction'
        enabled: true
      }
      {
        category: 'Capacity'
        enabled: true
      }
    ]
  }
}

// =============================================================================
// Outputs
// =============================================================================

output storageAccountName string = storageAccount.name
output storageAccountId string = storageAccount.id
output primaryBlobEndpoint string = storageAccount.properties.primaryEndpoints.blob
output primaryAccessKey string = storageAccount.listKeys().keys[0].value
