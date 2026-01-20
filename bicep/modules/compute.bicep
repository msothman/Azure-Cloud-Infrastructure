// =============================================================================
// Compute Module
// =============================================================================

@description('Azure region')
param location string

@description('Environment name')
param environment string

@description('Project name')
param project string

@description('Resource tags')
param tags object

@description('Web subnet ID')
param subnetWebId string

@description('App subnet ID')
param subnetAppId string

@description('VM size')
param vmSize string

@description('VMSS SKU')
param vmssSku string

@description('VMSS instance count')
param vmssInstanceCount int

@description('VMSS minimum instances')
param vmssMinInstances int

@description('VMSS maximum instances')
param vmssMaxInstances int

@description('Admin username')
param adminUsername string

@description('SSH public key')
@secure()
param sshPublicKey string

@description('Load balancer backend pool ID')
param loadBalancerBackendPoolId string

@description('Load balancer probe ID')
param loadBalancerProbeId string

@description('Log Analytics workspace ID')
param logAnalyticsWorkspaceId string

@description('Is production environment')
param isProduction bool

// =============================================================================
// Variables
// =============================================================================

var vmssName = 'vmss-web-${environment}-${location}'
var vmAppName = 'vm-app-${environment}-${location}-001'
var nicAppName = 'nic-${vmAppName}'

// Cloud-init configuration
var cloudInitConfig = '''
#cloud-config
package_update: true
package_upgrade: true

packages:
  - nginx
  - htop
  - curl
  - jq

write_files:
  - path: /var/www/html/health
    content: |
      OK
    permissions: '0644'

runcmd:
  - systemctl enable nginx
  - systemctl start nginx
  - echo "Cloud-init completed successfully" > /var/log/cloud-init-complete.log
'''

// =============================================================================
// Application VM NIC
// =============================================================================

resource nicApp 'Microsoft.Network/networkInterfaces@2023-09-01' = {
  name: nicAppName
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'internal'
        properties: {
          subnet: {
            id: subnetAppId
          }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}

// =============================================================================
// Application VM
// =============================================================================

resource vmApp 'Microsoft.Compute/virtualMachines@2023-09-01' = {
  name: vmAppName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
      }
      osDisk: {
        name: 'osdisk-${vmAppName}'
        createOption: 'FromImage'
        caching: 'ReadWrite'
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
        diskSizeGB: 128
      }
    }
    osProfile: {
      computerName: vmAppName
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: sshPublicKey
            }
          ]
        }
      }
      customData: base64(cloudInitConfig)
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nicApp.id
        }
      ]
    }
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
      }
    }
  }
}

// =============================================================================
// VM Scale Set (Web Tier)
// =============================================================================

resource vmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' = {
  name: vmssName
  location: location
  tags: tags
  sku: {
    name: vmssSku
    tier: 'Standard'
    capacity: vmssInstanceCount
  }
  zones: isProduction ? ['1', '2', '3'] : null
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    overprovision: false
    upgradePolicy: {
      mode: 'Automatic'
    }
    automaticRepairsPolicy: {
      enabled: true
      gracePeriod: 'PT30M'
    }
    virtualMachineProfile: {
      storageProfile: {
        imageReference: {
          publisher: 'Canonical'
          offer: '0001-com-ubuntu-server-jammy'
          sku: '22_04-lts-gen2'
          version: 'latest'
        }
        osDisk: {
          createOption: 'FromImage'
          caching: 'ReadWrite'
          managedDisk: {
            storageAccountType: 'Premium_LRS'
          }
          diskSizeGB: 128
        }
      }
      osProfile: {
        computerNamePrefix: 'vmss-web'
        adminUsername: adminUsername
        linuxConfiguration: {
          disablePasswordAuthentication: true
          ssh: {
            publicKeys: [
              {
                path: '/home/${adminUsername}/.ssh/authorized_keys'
                keyData: sshPublicKey
              }
            ]
          }
        }
        customData: base64(cloudInitConfig)
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: 'nic-vmss-web'
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: 'internal'
                  properties: {
                    primary: true
                    subnet: {
                      id: subnetWebId
                    }
                    loadBalancerBackendAddressPools: [
                      {
                        id: loadBalancerBackendPoolId
                      }
                    ]
                  }
                }
              ]
            }
          }
        ]
        healthProbe: {
          id: loadBalancerProbeId
        }
      }
      diagnosticsProfile: {
        bootDiagnostics: {
          enabled: true
        }
      }
      extensionProfile: {
        extensions: [
          {
            name: 'AzureMonitorLinuxAgent'
            properties: {
              publisher: 'Microsoft.Azure.Monitor'
              type: 'AzureMonitorLinuxAgent'
              typeHandlerVersion: '1.0'
              autoUpgradeMinorVersion: true
              enableAutomaticUpgrade: true
            }
          }
        ]
      }
    }
  }
}

// =============================================================================
// Auto-Scale Settings
// =============================================================================

resource autoscale 'Microsoft.Insights/autoscalesettings@2022-10-01' = {
  name: 'autoscale-${vmssName}'
  location: location
  tags: tags
  properties: {
    enabled: true
    targetResourceUri: vmss.id
    profiles: [
      {
        name: 'default'
        capacity: {
          default: string(vmssInstanceCount)
          minimum: string(vmssMinInstances)
          maximum: string(vmssMaxInstances)
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: vmss.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: 75
            }
            scaleAction: {
              direction: 'Increase'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT5M'
            }
          }
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: vmss.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'LessThan'
              threshold: 25
            }
            scaleAction: {
              direction: 'Decrease'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT5M'
            }
          }
        ]
      }
    ]
  }
}

// =============================================================================
// Outputs
// =============================================================================

output vmssId string = vmss.id
output vmssName string = vmss.name
output vmssPrincipalId string = vmss.identity.principalId
output vmAppId string = vmApp.id
output vmAppPrivateIp string = nicApp.properties.ipConfigurations[0].properties.privateIPAddress
