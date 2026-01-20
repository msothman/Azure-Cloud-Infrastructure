// =============================================================================
// Networking Module
// =============================================================================

@description('Azure region')
param location string

@description('Environment name')
param environment string

@description('Project name')
param project string

@description('Resource tags')
param tags object

@description('VNet address space')
param vnetAddressSpace string

@description('Web subnet CIDR')
param subnetWebCidr string

@description('App subnet CIDR')
param subnetAppCidr string

@description('Data subnet CIDR')
param subnetDataCidr string

@description('Management subnet CIDR')
param subnetMgmtCidr string

@description('Is production environment')
param isProduction bool

// =============================================================================
// Variables
// =============================================================================

var vnetName = 'vnet-${project}-${environment}-${location}-001'
var nsgWebName = 'nsg-web-${environment}-${location}-001'
var nsgAppName = 'nsg-app-${environment}-${location}-001'
var nsgDataName = 'nsg-data-${environment}-${location}-001'
var nsgMgmtName = 'nsg-mgmt-${environment}-${location}-001'
var lbName = 'lb-${project}-${environment}-${location}-001'
var pipName = 'pip-lb-${environment}-${location}-001'

// =============================================================================
// Network Security Groups
// =============================================================================

resource nsgWeb 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: nsgWebName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Allow-HTTP'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'Allow-HTTPS'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'Allow-SSH-Mgmt'
        properties: {
          priority: 120
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: subnetMgmtCidr
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'Allow-AzureLoadBalancer'
        properties: {
          priority: 130
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'Deny-All-Inbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource nsgApp 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: nsgAppName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Allow-Web-Tier'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '8080'
          sourceAddressPrefix: subnetWebCidr
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'Allow-SSH-Mgmt'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: subnetMgmtCidr
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'Deny-All-Inbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource nsgData 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: nsgDataName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Allow-SQL-App'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: subnetAppCidr
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'Allow-Storage'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: subnetAppCidr
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'Deny-All-Inbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource nsgMgmt 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: nsgMgmtName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Deny-All-Inbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

// =============================================================================
// Virtual Network
// =============================================================================

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-web-${environment}-${location}-001'
        properties: {
          addressPrefix: subnetWebCidr
          networkSecurityGroup: {
            id: nsgWeb.id
          }
          serviceEndpoints: [
            { service: 'Microsoft.Storage' }
            { service: 'Microsoft.Sql' }
          ]
        }
      }
      {
        name: 'snet-app-${environment}-${location}-001'
        properties: {
          addressPrefix: subnetAppCidr
          networkSecurityGroup: {
            id: nsgApp.id
          }
          serviceEndpoints: [
            { service: 'Microsoft.Storage' }
            { service: 'Microsoft.Sql' }
          ]
        }
      }
      {
        name: 'snet-data-${environment}-${location}-001'
        properties: {
          addressPrefix: subnetDataCidr
          networkSecurityGroup: {
            id: nsgData.id
          }
          serviceEndpoints: [
            { service: 'Microsoft.Storage' }
            { service: 'Microsoft.Sql' }
          ]
        }
      }
      {
        name: 'snet-mgmt-${environment}-${location}-001'
        properties: {
          addressPrefix: subnetMgmtCidr
          networkSecurityGroup: {
            id: nsgMgmt.id
          }
        }
      }
    ]
  }
}

// =============================================================================
// Public IP for Load Balancer
// =============================================================================

resource publicIp 'Microsoft.Network/publicIPAddresses@2023-09-01' = {
  name: pipName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  zones: isProduction ? ['1', '2', '3'] : null
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// =============================================================================
// Load Balancer
// =============================================================================

resource loadBalancer 'Microsoft.Network/loadBalancers@2023-09-01' = {
  name: lbName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    frontendIPConfigurations: [
      {
        name: 'frontend-ip'
        properties: {
          publicIPAddress: {
            id: publicIp.id
          }
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'backend-pool-web'
      }
    ]
    probes: [
      {
        name: 'probe-http'
        properties: {
          protocol: 'Http'
          port: 80
          requestPath: '/health'
          intervalInSeconds: 15
          numberOfProbes: 2
        }
      }
      {
        name: 'probe-https'
        properties: {
          protocol: 'Https'
          port: 443
          requestPath: '/health'
          intervalInSeconds: 15
          numberOfProbes: 2
        }
      }
    ]
    loadBalancingRules: [
      {
        name: 'rule-http'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', lbName, 'frontend-ip')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', lbName, 'backend-pool-web')
          }
          probe: {
            id: resourceId('Microsoft.Network/loadBalancers/probes', lbName, 'probe-http')
          }
          protocol: 'Tcp'
          frontendPort: 80
          backendPort: 80
          idleTimeoutInMinutes: 4
          enableFloatingIP: false
          disableOutboundSnat: true
        }
      }
      {
        name: 'rule-https'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', lbName, 'frontend-ip')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', lbName, 'backend-pool-web')
          }
          probe: {
            id: resourceId('Microsoft.Network/loadBalancers/probes', lbName, 'probe-https')
          }
          protocol: 'Tcp'
          frontendPort: 443
          backendPort: 443
          idleTimeoutInMinutes: 4
          enableFloatingIP: false
          disableOutboundSnat: true
        }
      }
    ]
    outboundRules: [
      {
        name: 'outbound-rule-web'
        properties: {
          frontendIPConfigurations: [
            {
              id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', lbName, 'frontend-ip')
            }
          ]
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', lbName, 'backend-pool-web')
          }
          protocol: 'All'
        }
      }
    ]
  }
}

// =============================================================================
// Outputs
// =============================================================================

output vnetId string = vnet.id
output vnetName string = vnet.name
output subnetWebId string = vnet.properties.subnets[0].id
output subnetAppId string = vnet.properties.subnets[1].id
output subnetDataId string = vnet.properties.subnets[2].id
output subnetMgmtId string = vnet.properties.subnets[3].id
output loadBalancerPublicIp string = publicIp.properties.ipAddress
output loadBalancerBackendPoolId string = loadBalancer.properties.backendAddressPools[0].id
output loadBalancerHttpProbeId string = loadBalancer.properties.probes[0].id
