// =============================================================================
// Monitoring Module
// =============================================================================

@description('Azure region')
param location string

@description('Environment name')
param environment string

@description('Project name')
param project string

@description('Resource tags')
param tags object

@description('Log retention days')
param logRetentionDays int

@description('Alert email')
param alertEmail string

@description('Is production environment')
param isProduction bool

// =============================================================================
// Variables
// =============================================================================

var logAnalyticsName = 'log-${project}-${environment}-${location}'
var actionGroupName = 'ag-${project}-${environment}-${location}'
var recoveryVaultName = 'rsv-${project}-${environment}-${location}'

// =============================================================================
// Log Analytics Workspace
// =============================================================================

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
    workspaceCapping: {
      dailyQuotaGb: isProduction ? -1 : 1
    }
  }
}

// =============================================================================
// Log Analytics Solutions
// =============================================================================

resource vmInsights 'Microsoft.OperationsManagement/solutions@2015-11-01-preview' = {
  name: 'VMInsights(${logAnalytics.name})'
  location: location
  tags: tags
  plan: {
    name: 'VMInsights(${logAnalytics.name})'
    publisher: 'Microsoft'
    product: 'OMSGallery/VMInsights'
    promotionCode: ''
  }
  properties: {
    workspaceResourceId: logAnalytics.id
  }
}

resource securitySolution 'Microsoft.OperationsManagement/solutions@2015-11-01-preview' = {
  name: 'Security(${logAnalytics.name})'
  location: location
  tags: tags
  plan: {
    name: 'Security(${logAnalytics.name})'
    publisher: 'Microsoft'
    product: 'OMSGallery/Security'
    promotionCode: ''
  }
  properties: {
    workspaceResourceId: logAnalytics.id
  }
}

// =============================================================================
// Action Group
// =============================================================================

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: actionGroupName
  location: 'Global'
  tags: tags
  properties: {
    groupShortName: 'alerts'
    enabled: true
    emailReceivers: alertEmail != '' ? [
      {
        name: 'admin-email'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ] : []
  }
}

// =============================================================================
// Recovery Services Vault
// =============================================================================

resource recoveryVault 'Microsoft.RecoveryServices/vaults@2023-06-01' = {
  name: recoveryVaultName
  location: location
  tags: tags
  sku: {
    name: 'RS0'
    tier: 'Standard'
  }
  properties: {
    publicNetworkAccess: 'Enabled'
  }
}

// =============================================================================
// Backup Policy
// =============================================================================

resource backupPolicy 'Microsoft.RecoveryServices/vaults/backupPolicies@2023-06-01' = {
  parent: recoveryVault
  name: 'backup-policy-daily'
  properties: {
    backupManagementType: 'AzureIaasVM'
    instantRpRetentionRangeInDays: isProduction ? 5 : 2
    schedulePolicy: {
      schedulePolicyType: 'SimpleSchedulePolicy'
      scheduleRunFrequency: 'Daily'
      scheduleRunTimes: ['2023-01-01T23:00:00Z']
    }
    retentionPolicy: {
      retentionPolicyType: 'LongTermRetentionPolicy'
      dailySchedule: {
        retentionTimes: ['2023-01-01T23:00:00Z']
        retentionDuration: {
          count: isProduction ? 30 : 7
          durationType: 'Days'
        }
      }
      weeklySchedule: isProduction ? {
        daysOfTheWeek: ['Sunday']
        retentionTimes: ['2023-01-01T23:00:00Z']
        retentionDuration: {
          count: 12
          durationType: 'Weeks'
        }
      } : null
      monthlySchedule: isProduction ? {
        retentionScheduleFormatType: 'Weekly'
        retentionScheduleWeekly: {
          daysOfTheWeek: ['Sunday']
          weeksOfTheMonth: ['First']
        }
        retentionTimes: ['2023-01-01T23:00:00Z']
        retentionDuration: {
          count: 12
          durationType: 'Months'
        }
      } : null
      yearlySchedule: isProduction ? {
        retentionScheduleFormatType: 'Weekly'
        monthsOfYear: ['January']
        retentionScheduleWeekly: {
          daysOfTheWeek: ['Sunday']
          weeksOfTheMonth: ['First']
        }
        retentionTimes: ['2023-01-01T23:00:00Z']
        retentionDuration: {
          count: 5
          durationType: 'Years'
        }
      } : null
    }
    timeZone: 'UTC'
  }
}

// =============================================================================
// Recovery Vault Diagnostic Settings
// =============================================================================

resource recoveryVaultDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${recoveryVaultName}'
  scope: recoveryVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'CoreAzureBackup'
        enabled: true
      }
      {
        category: 'AddonAzureBackupJobs'
        enabled: true
      }
      {
        category: 'AddonAzureBackupAlerts'
        enabled: true
      }
      {
        category: 'AddonAzureBackupPolicy'
        enabled: true
      }
      {
        category: 'AddonAzureBackupStorage'
        enabled: true
      }
      {
        category: 'AddonAzureBackupProtectedInstance'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Health'
        enabled: true
      }
    ]
  }
}

// =============================================================================
// Outputs
// =============================================================================

output logAnalyticsWorkspaceId string = logAnalytics.id
output logAnalyticsWorkspaceName string = logAnalytics.name
output actionGroupId string = actionGroup.id
output recoveryVaultId string = recoveryVault.id
output recoveryVaultName string = recoveryVault.name
