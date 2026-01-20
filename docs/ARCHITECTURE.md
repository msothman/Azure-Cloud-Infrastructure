# Azure Cloud Infrastructure Architecture

Enterprise-grade scalable cloud infrastructure deployed on Microsoft Azure, featuring VM Scale Sets, auto-scaling, and comprehensive monitoring. Designed to meet NOS TECDT90342 standards for deploying and configuring cloud infrastructure.

## Table of Contents

- [Overview](#overview)
- [High-Level Architecture](#high-level-architecture)
- [Network Topology](#network-topology)
- [Data Flow](#data-flow)
- [Compute Architecture](#compute-architecture)
- [Storage Architecture](#storage-architecture)
- [Security Architecture](#security-architecture)
- [Monitoring Architecture](#monitoring-architecture)
- [Backup Architecture](#backup-architecture)
- [Deployed Resources](#deployed-resources)
- [Access Information](#access-information)

---

## Overview

### Deployment Summary

| Property | Value |
|----------|-------|
| **Region** | North Europe |
| **Resource Group** | rg-infra-{env}-neu-001 |
| **Architecture** | 4-Tier (Web, App, Data, Mgmt) |
| **IaC Tools** | Terraform + Bicep (Dual Support) |
| **OS** | Ubuntu 22.04 LTS |
| **Compute** | VM Scale Set (Web) + VM (App) |

### Architecture Principles

| Principle | Implementation |
|-----------|----------------|
| Scalability | VM Scale Set with auto-scaling (1-10 instances) |
| Security | Defence-in-depth with NSGs, Key Vault, managed identities |
| Reliability | Zone-redundant (prod), automatic instance repair, health probes |
| Cost Optimisation | Environment-specific sizing, storage lifecycle policies |
| Observability | Centralised logging with Log Analytics, VM Insights |
| Automation | Infrastructure as Code (Terraform + Bicep) |

### Well-Architected Framework Alignment

| Pillar | Implementation |
|--------|----------------|
| **Reliability** | VMSS automatic repair, health probes, Recovery Services Vault |
| **Security** | NSG micro-segmentation, Key Vault, TLS 1.2, encryption at rest |
| **Cost Optimization** | Right-sized VMs, auto-scaling, storage lifecycle management |
| **Operational Excellence** | IaC, monitoring alerts, automated deployments, PowerShell scripts |
| **Performance Efficiency** | Standard Load Balancer, Premium storage, CPU/memory-based scaling |

---

## High-Level Architecture

### System Diagram

```mermaid
flowchart TB
    subgraph INTERNET
        Users([Users/Clients])
    end

    subgraph AZURE["AZURE CLOUD"]
        subgraph RG[Resource Group]

            subgraph SECURITY[Security & Monitoring]
                KV[(Key Vault)]
                LA[(Log Analytics)]
                MON[Azure Monitor]
                RSV[(Recovery Vault)]
            end

            subgraph VNET[Virtual Network - 10.0.0.0/16]

                subgraph WEB[Web Tier - 10.0.1.0/24]
                    LB{{Load Balancer}}
                    VMSS[VM Scale Set<br/>1-10 instances]
                end

                subgraph APP[App Tier - 10.0.2.0/24]
                    APPVM[Application VM]
                end

                subgraph DATA[Data Tier - 10.0.3.0/24]
                    SQL[(SQL Database)]
                    BLOB[(Blob Storage)]
                end

                subgraph MGMT[Management - 10.0.4.0/24]
                    BASTION[Bastion/Admin]
                end

            end
        end
    end

    Users -->|HTTPS 443| LB
    LB -->|HTTP 80| VMSS
    VMSS -->|TCP 8080| APPVM
    APPVM -->|TCP 1433| SQL
    APPVM -->|HTTPS 443| BLOB

    VMSS -.->|logs| LA
    APPVM -.->|logs| LA
    SQL -.->|diagnostics| LA
    LA --> MON

    VMSS -.->|secrets| KV
    APPVM -.->|secrets| KV
    APPVM -.->|backup| RSV

    style INTERNET fill:#E3F2FD,stroke:#1565C0,stroke-width:2px,color:#000
    style AZURE fill:#F3E5F5,stroke:#7B1FA2,stroke-width:2px,color:#000
    style SECURITY fill:#FFEBEE,stroke:#C62828,stroke-width:2px,color:#000
    style VNET fill:#E8F5E9,stroke:#2E7D32,stroke-width:2px,color:#000
    style WEB fill:#E1F5FE,stroke:#0277BD,stroke-width:1px,color:#000
    style APP fill:#FFF3E0,stroke:#EF6C00,stroke-width:1px,color:#000
    style DATA fill:#F1F8E9,stroke:#558B2F,stroke-width:1px,color:#000
    style MGMT fill:#E1BEE7,stroke:#7B1FA2,stroke-width:1px,color:#000
```

### Component Summary

| Component | Azure Service | Specification | Purpose |
|-----------|--------------|---------------|---------|
| Load Balancer | Standard SKU | Public IP, health probes | Traffic distribution |
| Web VMSS | Standard_D2s_v3 | 2 vCPU, 8 GB, auto-scale | Web server cluster |
| App VM | Standard_D2s_v3 | 2 vCPU, 8 GB | Application processing |
| SQL Database | Basic/S1 | TDE encryption | Relational data |
| Blob Storage | Standard LRS/GRS | Lifecycle policies | Unstructured data |
| Key Vault | Standard | RBAC enabled | Secrets management |
| Log Analytics | Per-GB | 30-90 day retention | Centralised logging |
| Recovery Vault | Standard | Daily backups | VM backup protection |

### Traffic Flow Summary

```
REQUEST FLOW
============

[User] --HTTPS--> [Load Balancer] --HTTP--> [VMSS Instance] --API--> [App VM] --SQL--> [Database]
                                                                         |
                                                                         +--HTTPS--> [Blob Storage]

MANAGEMENT FLOW
===============

[Admin] --SSH--> [Bastion/NAT] --SSH--> [VMSS/App VM]
```

---

## Network Topology

### Network Diagram

```mermaid
flowchart TB
    subgraph INTERNET
        USERS([External Users])
        ADMIN([Administrators])
    end

    subgraph AZURE["AZURE CLOUD"]
        PIP[Public IP<br/>Standard SKU]

        subgraph VNET[VNET - 10.0.0.0/16]

            subgraph WEBSUB[Web Subnet - 10.0.1.0/24]
                NSG1{{NSG-Web}}
                LB[Load Balancer]
                VMSS[VM Scale Set]
            end

            subgraph APPSUB[App Subnet - 10.0.2.0/24]
                NSG2{{NSG-App}}
                APPVM[vm-app]
            end

            subgraph DATASUB[Data Subnet - 10.0.3.0/24]
                NSG3{{NSG-Data}}
                SQLEP[SQL VNet Rule]
                STOREP[Storage Endpoint]
            end

            subgraph MGMTSUB[Mgmt Subnet - 10.0.4.0/24]
                NSG4{{NSG-Mgmt}}
                JUMP[Jump Box/Bastion]
            end

        end

        SQLSRV[(SQL Server)]
        STORAGE[(Storage Account)]
    end

    USERS -->|443| PIP
    PIP --> LB
    LB -->|80| VMSS
    VMSS -->|8080| APPVM
    APPVM -->|1433| SQLEP
    APPVM -->|443| STOREP
    SQLEP -.-> SQLSRV
    STOREP -.-> STORAGE
    ADMIN -->|22| PIP
    PIP -->|NAT| VMSS
    PIP -->|NAT 2222| APPVM

    style INTERNET fill:#ECEFF1,stroke:#546E7A,stroke-width:2px,color:#000
    style AZURE fill:#E3F2FD,stroke:#1565C0,stroke-width:2px,color:#000
    style VNET fill:#FFFFFF,stroke:#424242,stroke-width:2px,color:#000
    style WEBSUB fill:#C8E6C9,stroke:#388E3C,stroke-width:1px,color:#000
    style APPSUB fill:#FFE0B2,stroke:#F57C00,stroke-width:1px,color:#000
    style DATASUB fill:#F8BBD9,stroke:#C2185B,stroke-width:1px,color:#000
    style MGMTSUB fill:#E1BEE7,stroke:#7B1FA2,stroke-width:1px,color:#000
```

### IP Address Allocation

| Resource | CIDR | Usable IPs | Purpose |
|----------|------|------------|---------|
| VNet | 10.0.0.0/16 | 65,534 | Main network |
| Web Subnet | 10.0.1.0/24 | 251 | Web tier (VMSS) |
| App Subnet | 10.0.2.0/24 | 251 | Application tier |
| Data Subnet | 10.0.3.0/24 | 251 | Database/Storage |
| Mgmt Subnet | 10.0.4.0/24 | 251 | Management/Bastion |

### Azure Reserved Addresses (per subnet)

| Address | Purpose |
|---------|---------|
| x.x.x.0 | Network address |
| x.x.x.1 | Default gateway |
| x.x.x.2 | Azure DNS (primary) |
| x.x.x.3 | Azure DNS (secondary) |
| x.x.x.255 | Broadcast |

### Network Security Groups

#### NSG-Web (Web Tier)

| Priority | Name | Direction | Source | Port | Action |
|----------|------|-----------|--------|------|--------|
| 100 | Allow-HTTP | Inbound | Internet | 80 | Allow |
| 110 | Allow-HTTPS | Inbound | Internet | 443 | Allow |
| 120 | Allow-LB-Probe | Inbound | AzureLB | * | Allow |
| 4096 | Deny-All | Inbound | * | * | Deny |

#### NSG-App (Application Tier)

| Priority | Name | Direction | Source | Port | Action |
|----------|------|-----------|--------|------|--------|
| 100 | Allow-From-Web | Inbound | 10.0.1.0/24 | 8080 | Allow |
| 110 | Allow-SSH-Mgmt | Inbound | 10.0.4.0/24 | 22 | Allow |
| 4096 | Deny-All | Inbound | * | * | Deny |

#### NSG-Data (Data Tier)

| Priority | Name | Direction | Source | Port | Action |
|----------|------|-----------|--------|------|--------|
| 100 | Allow-SQL-App | Inbound | 10.0.2.0/24 | 1433 | Allow |
| 110 | Allow-SQL-Web | Inbound | 10.0.1.0/24 | 1433 | Allow |
| 4096 | Deny-All | Inbound | * | * | Deny |

### Connectivity Matrix

| Source | Destination | Protocol | Port | Status |
|--------|-------------|----------|------|--------|
| Internet | Load Balancer | HTTPS | 443 | **Allowed** |
| Load Balancer | Web VMSS | HTTP | 80 | **Allowed** |
| Web Subnet | App Subnet | TCP | 8080 | **Allowed** |
| App Subnet | Data Subnet | TCP | 1433 | **Allowed** |
| App Subnet | Storage | HTTPS | 443 | **Allowed** |
| Mgmt Subnet | All Subnets | SSH | 22 | **Allowed** |
| Any | Any | Any | Any | **Denied** |

---

## Data Flow

### Application Data Flow

```mermaid
flowchart LR
    subgraph CLIENT
        USER([User])
    end

    subgraph WEBTIER[Web Tier]
        LB{{Load Balancer}}
        VMSS[VMSS Instance]
    end

    subgraph APPTIER[App Tier]
        APP[App Server]
    end

    subgraph DATATIER[Data Tier]
        DB[(SQL Database)]
        BLOB[(Blob Storage)]
    end

    subgraph SEC[Security]
        KV[(Key Vault)]
    end

    USER -->|1. HTTPS| LB
    LB -->|2. HTTP| VMSS
    VMSS -->|3. API| APP
    APP <-->|4. Query| DB
    APP <-->|5. Files| BLOB
    APP <-->|6. Secrets| KV

    style CLIENT fill:#ECEFF1,stroke:#546E7A,color:#000
    style WEBTIER fill:#E3F2FD,stroke:#1565C0,color:#000
    style APPTIER fill:#FFF3E0,stroke:#EF6C00,color:#000
    style DATATIER fill:#E8F5E9,stroke:#2E7D32,color:#000
    style SEC fill:#FCE4EC,stroke:#C2185B,color:#000
```

### Request-Response Sequence

```mermaid
sequenceDiagram
    autonumber
    participant C as Client
    participant LB as Load Balancer
    participant W as Web (VMSS)
    participant A as App Server
    participant D as SQL Database
    participant S as Blob Storage

    C->>+LB: HTTPS Request
    LB->>LB: Health Check
    LB->>+W: Forward to healthy instance
    W->>W: Process request
    W->>+A: API Call (port 8080)
    A->>+D: Query data
    D-->>-A: Return results
    A->>+S: Fetch files (if needed)
    S-->>-A: Return files
    A-->>-W: JSON Response
    W-->>-LB: HTTP Response
    LB-->>-C: HTTPS Response

    Note over C,S: Typical latency: 50-200ms
```

### Data Classification

| Data Type | Classification | Location | Encryption | Retention |
|-----------|---------------|----------|------------|-----------|
| Credentials | Confidential | Key Vault | AES-256 | Indefinite |
| App Data | Internal | SQL Database | TDE | Per policy |
| User Files | Internal | Blob Storage | AES-256 | Lifecycle |
| Audit Logs | Compliance | Log Analytics | Platform | 30-90 days |
| Backups | Confidential | Recovery Vault | AES-256 | 7-30 days |

---

## Compute Architecture

### VM Scale Set Architecture

```mermaid
flowchart TB
    subgraph VMSS[VM Scale Set]
        direction LR
        subgraph INSTANCES[Instances]
            VM1[Instance 0]
            VM2[Instance 1]
            VM3[Instance N...]
        end

        subgraph CONFIG[Configuration]
            IMG[Ubuntu 22.04 LTS]
            SIZE[Standard_D2s_v3]
            DISK[128GB Premium SSD]
        end

        subgraph SCALE[Auto-Scale Rules]
            SCALEOUT[Scale Out: CPU > 75%]
            SCALEIN[Scale In: CPU < 25%]
            MEMORY[Scale Out: Memory < 20%]
        end
    end

    subgraph LB[Load Balancer]
        PROBE[Health Probe]
        BACKEND[Backend Pool]
        RULES[LB Rules]
    end

    LB --> VMSS
    PROBE --> VM1
    PROBE --> VM2
    PROBE --> VM3

    style VMSS fill:#E3F2FD,stroke:#1565C0,color:#000
    style LB fill:#FFF3E0,stroke:#EF6C00,color:#000
```

### Auto-Scaling Configuration

| Metric | Threshold | Action | Cooldown |
|--------|-----------|--------|----------|
| CPU > 75% | 5 min avg | Scale Out (+1) | 5 min |
| CPU < 25% | 5 min avg | Scale In (-1) | 5 min |
| Memory < 20% available | 5 min avg | Scale Out (+1) | 5 min |

### Instance Configuration

| Setting | Development | Production |
|---------|-------------|------------|
| Min Instances | 1 | 2 |
| Max Instances | 2 | 10 |
| Default Instances | 1 | 2 |
| VM Size | Standard_D2s_v3 | Standard_D2s_v3 |
| OS Disk | 128 GB Premium | 128 GB Premium |
| Boot Diagnostics | Enabled | Enabled |

---

## Storage Architecture

### Blob Storage Structure

```
storage-account/
├── data/
│   ├── uploads/
│   │   └── {year}/{month}/{file}
│   └── processed/
│       └── {year}/{month}/{file}
├── backups/
│   ├── database/
│   │   └── {date}/backup.sql
│   └── config/
│       └── {date}/config.tar.gz
└── logs/
    └── archive/
        └── {year}/{month}/logs.gz
```

### Data Lifecycle Management

```mermaid
stateDiagram-v2
    [*] --> Hot : Data Created
    Hot --> Cool : 30 days inactive
    Cool --> Archive : 90 days inactive
    Archive --> Deleted : 365 days

    Hot --> Deleted : Manual delete
    Cool --> Hot : Data accessed
    Archive --> Cool : Data restored
```

| Tier | Access Frequency | Cost | Transition Trigger |
|------|------------------|------|-------------------|
| Hot | Frequent | $$$ | Default |
| Cool | Monthly | $$ | 30 days inactive |
| Archive | Yearly | $ | 90 days inactive |
| Delete | N/A | - | 365 days |

### SQL Database Architecture

| Feature | Development | Production |
|---------|-------------|------------|
| SKU | Basic (5 DTU) | S1 (20 DTU) |
| Max Size | 2 GB | 250 GB |
| Zone Redundant | No | Yes |
| Backup Retention | 7 days | 35 days |
| TDE | Enabled | Enabled |
| Auditing | Enabled | Enabled |

---

## Security Architecture

### Defence-in-Depth Model

```mermaid
flowchart TB
    subgraph LAYERS[Security Layers]
        L1[Layer 1: Perimeter<br/>DDoS, Firewall]
        L2[Layer 2: Network<br/>NSGs, VNet isolation]
        L3[Layer 3: Identity<br/>Managed Identity, RBAC]
        L4[Layer 4: Application<br/>Fail2ban, Updates]
        L5[Layer 5: Data<br/>Encryption, Key Vault]
    end

    L1 --> L2
    L2 --> L3
    L3 --> L4
    L4 --> L5

    style L1 fill:#FFCDD2,stroke:#C62828,color:#000
    style L2 fill:#FFE0B2,stroke:#EF6C00,color:#000
    style L3 fill:#FFF9C4,stroke:#F9A825,color:#000
    style L4 fill:#C8E6C9,stroke:#388E3C,color:#000
    style L5 fill:#BBDEFB,stroke:#1565C0,color:#000
```

### Encryption Architecture

```mermaid
flowchart LR
    subgraph APPLICATION
        DATA[Plain Data]
    end

    subgraph ENCRYPTION
        AES[AES-256 Encryption]
    end

    subgraph KEYS[Key Management]
        KEK[KEK - Azure Managed]
        DEK[DEK - Data Key]
    end

    subgraph STORAGE
        ENCRYPTED[Encrypted Data]
    end

    DATA --> AES
    AES --> ENCRYPTED
    KEK --> DEK
    DEK --> AES

    style ENCRYPTION fill:#FCE4EC,stroke:#C2185B,color:#000
    style KEYS fill:#FFF3E0,stroke:#EF6C00,color:#000
```

### Encryption Summary

| Layer | Method | Key Management |
|-------|--------|----------------|
| Data at Rest (Storage) | AES-256 | Azure Managed |
| Data at Rest (SQL) | TDE | Azure Managed |
| Data at Rest (Disks) | Platform Encryption | Azure Managed |
| Data in Transit | TLS 1.2+ | Azure Managed Certs |
| Secrets | Key Vault | Customer Managed |

### Backup Architecture

```mermaid
flowchart TB
    subgraph SOURCES[Data Sources]
        VM[VM Disks]
        SQL[SQL Database]
        BLOB[Blob Storage]
    end

    subgraph BACKUP[Recovery Services Vault]
        POLICY[Backup Policies]
        VAULT[Backup Storage]
    end

    subgraph RETENTION[Retention Policies]
        DAILY[Daily: 7-30 days]
        WEEKLY[Weekly: 4-12 weeks]
        MONTHLY[Monthly: 6-12 months]
    end

    VM -->|Daily| VAULT
    SQL -->|Continuous PITR| SQL
    BLOB -->|Soft Delete| BLOB

    POLICY --> VAULT
    VAULT --> DAILY
    VAULT --> WEEKLY
    VAULT --> MONTHLY

    style BACKUP fill:#E8F5E9,stroke:#2E7D32,color:#000
    style RETENTION fill:#FFF3E0,stroke:#EF6C00,color:#000
```

| Resource | Frequency | Retention | Recovery Type |
|----------|-----------|-----------|---------------|
| VM Disks | Daily 2 AM | 7-30 days | Full VM restore |
| SQL Database | Continuous | 7-35 days | Point-in-time |
| Blob Storage | Soft delete | 30 days | File recovery |
| Key Vault | Auto | 90 days | Soft delete |

---

## Monitoring Architecture

### Monitoring Flow

```mermaid
flowchart TB
    subgraph SOURCES[Data Sources]
        VM[VMs/VMSS]
        SQL[SQL Database]
        LB[Load Balancer]
        STOR[Storage]
        KV[Key Vault]
    end

    subgraph COLLECTION[Log Analytics Workspace]
        LOGS[Logs]
        METRICS[Metrics]
        INSIGHTS[VM Insights]
    end

    subgraph ALERTING[Azure Monitor]
        ALERTS[Alert Rules]
        ACTIONS[Action Groups]
    end

    subgraph RESPONSE[Response]
        EMAIL[Email Notifications]
        AUTO[Auto-remediation]
    end

    VM -->|Diagnostics| LOGS
    SQL -->|Diagnostics| LOGS
    LB -->|Diagnostics| LOGS
    STOR -->|Diagnostics| LOGS
    KV -->|Diagnostics| LOGS

    LOGS --> ALERTS
    METRICS --> ALERTS
    ALERTS --> ACTIONS
    ACTIONS --> EMAIL
    ACTIONS --> AUTO

    style COLLECTION fill:#E3F2FD,stroke:#1565C0,color:#000
    style ALERTING fill:#FFEBEE,stroke:#C62828,color:#000
```

### Alert Rules

| Alert | Metric | Threshold | Severity |
|-------|--------|-----------|----------|
| High CPU (VMSS) | Percentage CPU | > 90% for 15 min | Warning |
| SQL DTU | DTU Percentage | > 80% | Warning |
| Storage Capacity | Used Capacity | > 80% | Warning |
| VM Unavailable | Heartbeat | Missing 5 min | Critical |
| Unauthorised Access | Security Events | Any | Critical |
| Key Vault Access | Access Denied | > 5/hour | Warning |
| NSG Changes | Activity Log | Any change | Information |
| Resource Deletion | Activity Log | Any deletion | Critical |

---

## Deployed Resources

### Resource Inventory

| Type | Name Pattern | Count |
|------|--------------|-------|
| Resource Group | rg-infra-{env}-{location}-001 | 1 |
| Virtual Network | vnet-infra-{env}-{location}-001 | 1 |
| Subnets | snet-{tier}-{env}-{location}-001 | 4 |
| NSGs | nsg-{tier}-{env}-{location}-001 | 4 |
| Load Balancer | lb-infra-{env}-{location}-001 | 1 |
| Public IP | pip-lb-{env}-{location}-001 | 1 |
| VM Scale Set | vmss-web-{env}-{location} | 1 |
| Virtual Machine | vm-app-{env}-{location}-001 | 1 |
| SQL Server | sql-infra-{env}-{location} | 1 |
| SQL Database | sqldb-infra-{env} | 1 |
| Storage Account | st{project}{env}{location}001 | 1 |
| Key Vault | kv-infra-{env}-{location_short} | 1 |
| Recovery Vault | rsv-infra-{env}-{location} | 1 |
| Log Analytics | log-infra-{env}-{location} | 1 |
| Action Group | ag-infra-{env}-{location} | 1 |

### Service Endpoints

| Service | Endpoint |
|---------|----------|
| Web Application | `http://{load-balancer-ip}` |
| SQL Server | `sql-infra-{env}-{location}.database.windows.net` |
| Key Vault | `https://kv-infra-{env}-{location_short}.vault.azure.net/` |
| Storage | `https://st{project}{env}{location}001.blob.core.windows.net/` |

---

## Access Information

### SSH Access

| Target | Method | Command |
|--------|--------|---------|
| VMSS Instances | Via LB NAT | `ssh azureadmin@{lb-ip}` |
| App VM | Via LB NAT | `ssh -p 2222 azureadmin@{lb-ip}` |

### Key Vault Secrets

| Secret Name | Purpose |
|-------------|---------|
| sql-admin-password | SQL Server admin password |
| sql-connection-string | Full SQL connection string |
| storage-account-key | Storage access key |
| storage-connection-string | Full storage connection string |
| ssh-private-key | SSH private key for VMs |

### Azure CLI Commands

```bash
# List all resources
az resource list --resource-group rg-infra-{env}-{location}-001 --output table

# Check VMSS status
az vmss list-instances --resource-group rg-infra-{env}-{location}-001 \
  --name vmss-web-{env}-{location} --output table

# Test web endpoint
curl -s -o /dev/null -w "%{http_code}" http://{lb-ip}

# View Key Vault secrets
az keyvault secret list --vault-name kv-infra-{env}-{location_short} --output table
```

---

## Document Information

| Property | Value |
|----------|-------|
| Author | Mohammad Othman |
| Standard | NOS TECDT90342 |
| Last Updated | January 2026 |
| Terraform | >= 1.5 |
| Provider | azurerm 3.x |
| Bicep | Azure CLI 2.50+ |

---

## References

### Microsoft Documentation

- [Azure Well-Architected Framework](https://docs.microsoft.com/azure/architecture/framework/)
- [VM Scale Sets Documentation](https://docs.microsoft.com/azure/virtual-machine-scale-sets/)
- [Azure SQL Database](https://docs.microsoft.com/azure/azure-sql/)
- [Azure Key Vault](https://docs.microsoft.com/azure/key-vault/)
- [Azure Monitor](https://docs.microsoft.com/azure/azure-monitor/)
- [Recovery Services Vault](https://docs.microsoft.com/azure/backup/)

### Infrastructure as Code

- [Terraform AzureRM Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Azure Bicep Documentation](https://docs.microsoft.com/azure/azure-resource-manager/bicep/)

### Standards

- [NOS TECDT90342 - Deploy and configure cloud infrastructure](https://www.ukstandards.org.uk/NOS/TECDT90342)
