# Infrastructure Specification

## Overview

This document defines the infrastructure requirements for deploying a scalable, production-ready web application on Microsoft Azure. The design follows the Microsoft Well-Architected Framework principles and implements enterprise-grade security, reliability, and operational excellence.

## Architecture Summary

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Azure Cloud                                    │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                    Resource Group (rg-infra-<env>-uksouth-001)        │  │
│  │                                                                       │  │
│  │  ┌─────────────────────────────────────────────────────────────────┐  │  │
│  │  │              Virtual Network (10.0.0.0/16)                      │  │  │
│  │  │                                                                 │  │  │
│  │  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐              │  │  │
│  │  │  │ Web Subnet  │  │ App Subnet  │  │ Data Subnet │              │  │  │
│  │  │  │ 10.0.1.0/24 │  │ 10.0.2.0/24 │  │ 10.0.3.0/24 │              │  │  │
│  │  │  │             │  │             │  │             │              │  │  │
│  │  │  │ ┌─────────┐ │  │ ┌─────────┐ │  │ ┌─────────┐ │              │  │  │
│  │  │  │ │  VMSS   │ │  │ │   VM    │ │  │ │ SQL DB  │ │              │  │  │
│  │  │  │ │  (Web)  │ │  │ │  (App)  │ │  │ │         │ │              │  │  │
│  │  │  │ └─────────┘ │  │ └─────────┘ │  │ └─────────┘ │              │  │  │
│  │  │  │     │       │  │             │  │             │              │  │  │
│  │  │  │ ┌─────────┐ │  │             │  │ ┌─────────┐ │              │  │  │
│  │  │  │ │   LB    │ │  │             │  │ │ Storage │ │              │  │  │
│  │  │  │ └─────────┘ │  │             │  │ └─────────┘ │              │  │  │
│  │  │  └─────────────┘  └─────────────┘  └─────────────┘              │  │  │
│  │  │                                                                 │  │  │
│  │  │  ┌─────────────────────────────────────────────────────────┐    │  │  │
│  │  │  │              Management Subnet (10.0.4.0/24)            │    │  │  │
│  │  │  │                    (Azure Bastion)                      │    │  │  │
│  │  │  └─────────────────────────────────────────────────────────┘    │  │  │
│  │  └─────────────────────────────────────────────────────────────────┘  │  │
│  │                                                                       │  │
│  │  ┌───────────────┐  ┌───────────────┐  ┌───────────────┐              │  │
│  │  │ Recovery Vault│  │ Log Analytics │  │   Key Vault   │              │  │
│  │  └───────────────┘  └───────────────┘  └───────────────┘              │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Compute Requirements

### Virtual Machine Scale Set (Web Tier)

| Specification | Development | Production |
|---------------|-------------|------------|
| SKU | Standard_B2s | Standard_D2s_v3 |
| vCPUs | 2 | 2 |
| Memory | 4 GB | 8 GB |
| Instance Count | 1-2 | 2-10 |
| OS | Ubuntu 22.04 LTS | Ubuntu 22.04 LTS |
| OS Disk | Premium SSD (128 GB) | Premium SSD (128 GB) |
| Availability | Single Zone | Zone Redundant |

### Auto-Scaling Configuration

| Metric | Scale Out | Scale In |
|--------|-----------|----------|
| CPU Threshold | > 75% for 5 min | < 25% for 5 min |
| Scale Action | +1 instance | -1 instance |
| Cooldown Period | 5 minutes | 5 minutes |
| Min Instances | 2 (prod) / 1 (dev) | - |
| Max Instances | 10 (prod) / 2 (dev) | - |

### Virtual Machine (Application Tier)

| Specification | Development | Production |
|---------------|-------------|------------|
| SKU | Standard_B2s | Standard_D2s_v3 |
| vCPUs | 2 | 2 |
| Memory | 4 GB | 8 GB |
| Instance Count | 1 | 2 |
| OS | Ubuntu 22.04 LTS | Ubuntu 22.04 LTS |
| OS Disk | Premium SSD (128 GB) | Premium SSD (128 GB) |

---

## Storage Requirements

### Azure Storage Account

| Specification | Development | Production |
|---------------|-------------|------------|
| Account Type | StorageV2 | StorageV2 |
| Performance | Standard | Standard |
| Replication | LRS | GRS |
| Access Tier | Hot | Hot |
| Min TLS | 1.2 | 1.2 |
| Blob Versioning | Enabled | Enabled |
| Soft Delete | 30 days | 30 days |

### Lifecycle Management Policy

| Age | Action |
|-----|--------|
| 30 days | Move to Cool tier |
| 90 days | Move to Archive tier |
| 365 days | Delete |

### Managed Disks

| Specification | All Environments |
|---------------|------------------|
| Type | Premium SSD |
| Size | 128 GB |
| Caching | ReadWrite (OS) |
| Encryption | Platform-managed keys |

---

## Database Configuration

### Azure SQL Database

| Specification | Development | Production |
|---------------|-------------|------------|
| SKU | Basic | S1 |
| DTUs | 5 | 20 |
| Max Size | 2 GB | 250 GB |
| Zone Redundancy | No | Yes |
| Collation | SQL_Latin1_General_CP1_CI_AS | SQL_Latin1_General_CP1_CI_AS |
| Min TLS | 1.2 | 1.2 |

### Backup Configuration

| Specification | Development | Production |
|---------------|-------------|------------|
| Short-term Retention | 7 days | 35 days |
| Weekly Backup | 4 weeks | 12 weeks |
| Monthly Backup | - | 12 months |
| Yearly Backup | - | 5 years |
| Point-in-time Restore | Yes | Yes |

---

## Networking Requirements

### Virtual Network

| Component | CIDR |
|-----------|------|
| VNet Address Space | 10.0.0.0/16 |
| Web Subnet | 10.0.1.0/24 |
| App Subnet | 10.0.2.0/24 |
| Data Subnet | 10.0.3.0/24 |
| Management Subnet | 10.0.4.0/24 |

### Network Security Groups

#### Web Tier NSG (nsg-web-<env>-uksouth-001)

| Priority | Name | Direction | Access | Protocol | Source | Destination | Port |
|----------|------|-----------|--------|----------|--------|-------------|------|
| 100 | Allow-HTTP | Inbound | Allow | TCP | Internet | VirtualNetwork | 80 |
| 110 | Allow-HTTPS | Inbound | Allow | TCP | Internet | VirtualNetwork | 443 |
| 120 | Allow-SSH-Mgmt | Inbound | Allow | TCP | 10.0.4.0/24 | VirtualNetwork | 22 |
| 4096 | Deny-All | Inbound | Deny | * | * | * | * |

#### App Tier NSG (nsg-app-<env>-uksouth-001)

| Priority | Name | Direction | Access | Protocol | Source | Destination | Port |
|----------|------|-----------|--------|----------|--------|-------------|------|
| 100 | Allow-Web-Tier | Inbound | Allow | TCP | 10.0.1.0/24 | VirtualNetwork | 8080 |
| 110 | Allow-SSH-Mgmt | Inbound | Allow | TCP | 10.0.4.0/24 | VirtualNetwork | 22 |
| 4096 | Deny-All | Inbound | Deny | * | * | * | * |

#### Data Tier NSG (nsg-data-<env>-uksouth-001)

| Priority | Name | Direction | Access | Protocol | Source | Destination | Port |
|----------|------|-----------|--------|----------|--------|-------------|------|
| 100 | Allow-SQL-App | Inbound | Allow | TCP | 10.0.2.0/24 | VirtualNetwork | 1433 |
| 110 | Allow-Storage | Inbound | Allow | TCP | 10.0.2.0/24 | VirtualNetwork | 443 |
| 4096 | Deny-All | Inbound | Deny | * | * | * | * |

### Load Balancer

| Specification | Development | Production |
|---------------|-------------|------------|
| Type | Standard | Standard |
| SKU | Standard | Standard |
| Frontend IP | Public | Public |
| Backend Pool | VMSS Web Tier | VMSS Web Tier |
| Health Probe | HTTP /health (80) | HTTP /health (80) |
| Load Balancing Rule | TCP 80/443 | TCP 80/443 |

---

## Scaling Strategy

### Horizontal Scaling (VMSS)

- **Trigger**: CPU utilisation exceeds 75% average over 5 minutes
- **Action**: Add 1 instance (max 10 in production)
- **Scale-in**: CPU below 25% for 5 minutes, remove 1 instance
- **Minimum**: 2 instances (production), 1 instance (development)

### Vertical Scaling Path

```
Development: Standard_B2s (2 vCPU, 4 GB)
     ↓
Staging: Standard_B2s (2 vCPU, 4 GB)
     ↓
Production: Standard_D2s_v3 (2 vCPU, 8 GB)
     ↓
Future: Standard_D4s_v3 (4 vCPU, 16 GB)
```

### Database Scaling Path

```
Development: Basic (5 DTU)
     ↓
Staging: S0 (10 DTU)
     ↓
Production: S1 (20 DTU)
     ↓
Future: S2 (50 DTU) or Elastic Pool
```

---

## Backup and Recovery

### Virtual Machine Backup

| Specification | Development | Production |
|---------------|-------------|------------|
| Vault | Recovery Services Vault | Recovery Services Vault |
| Frequency | Daily at 23:00 UTC | Daily at 23:00 UTC |
| Instant Restore | 2 days | 5 days |
| Daily Retention | 7 days | 30 days |
| Weekly Retention | - | 12 weeks |
| Monthly Retention | - | 12 months |
| Yearly Retention | - | 5 years |

### Recovery Objectives

| Metric | Development | Production |
|--------|-------------|------------|
| RTO (Recovery Time Objective) | 4 hours | 1 hour |
| RPO (Recovery Point Objective) | 24 hours | 1 hour |

### Disaster Recovery

- **Primary Region**: UK South
- **DR Strategy**: Azure Site Recovery (production only)
- **Failover Region**: UK West (production only)
- **Replication**: Continuous (production), None (development)

---

## Monitoring and Alerting

### Log Analytics Workspace

| Specification | All Environments |
|---------------|------------------|
| Retention | 30 days (dev), 90 days (prod) |
| Data Sources | VM Insights, SQL Insights, Activity Logs |
| Solutions | VMInsights, SQLInsights, Security |

### Alert Rules

| Alert | Condition | Severity | Action |
|-------|-----------|----------|--------|
| High CPU | CPU > 90% for 15 min | Warning | Email |
| VM Unavailable | Heartbeat missing 5 min | Critical | Email + SMS |
| Storage Capacity | > 80% used | Warning | Email |
| SQL DTU | > 90% for 10 min | Warning | Email |
| Failed Logins | > 5 in 5 min | Critical | Email |

### Diagnostic Settings

All resources configured to send:
- **Metrics**: To Log Analytics Workspace
- **Logs**: To Log Analytics Workspace
- **Activity Logs**: To Log Analytics Workspace

---

## Security Configuration

### Identity and Access

| Component | Configuration |
|-----------|---------------|
| VM Identity | SystemAssigned Managed Identity |
| SQL Admin | Azure AD Administrator |
| Key Vault Access | RBAC-based access policies |
| RBAC | Principle of least privilege |

### Encryption

| Layer | Method |
|-------|--------|
| Data at Rest (Disks) | Azure Disk Encryption (AES-256) |
| Data at Rest (Storage) | Storage Service Encryption (AES-256) |
| Data at Rest (SQL) | Transparent Data Encryption (TDE) |
| Data in Transit | TLS 1.2 minimum |

### Network Security

- Network Security Groups per subnet
- Default deny-all inbound rules
- Service endpoints for Azure services
- Private endpoints for SQL and Storage (production)

---

## Cost Estimation

### Monthly Cost (Estimated)

| Component | Development | Production |
|-----------|-------------|------------|
| VMs/VMSS | £30 | £180 |
| SQL Database | £4 | £25 |
| Storage Account | £5 | £20 |
| Load Balancer | £18 | £18 |
| Log Analytics | £5 | £30 |
| Recovery Vault | £5 | £40 |
| Networking | £5 | £15 |
| **Total** | **~£72/month** | **~£328/month** |

### Cost Optimisation Recommendations

1. **Reserved Instances**: 1-year commitment saves up to 40%
2. **Azure Hybrid Benefit**: Use existing Windows Server licenses
3. **Auto-shutdown**: Development VMs off outside business hours
4. **Right-sizing**: Review VM utilisation quarterly
5. **Storage Tiering**: Leverage lifecycle policies for cold data

---

## Naming Convention

```
<resource-type>-<workload>-<environment>-<region>-<instance>
```

### Examples

| Resource | Development | Production |
|----------|-------------|------------|
| Resource Group | rg-infra-dev-uksouth-001 | rg-infra-prod-uksouth-001 |
| Virtual Network | vnet-infra-dev-uksouth-001 | vnet-infra-prod-uksouth-001 |
| VM Scale Set | vmss-web-dev-uksouth | vmss-web-prod-uksouth |
| SQL Server | sql-infra-dev-uksouth | sql-infra-prod-uksouth |
| Storage Account | stinfradevuksouth001 | stinfraproduksouth001 |
| Key Vault | kv-infra-dev-uksouth | kv-infra-prod-uksouth |

---

## Tagging Strategy

| Tag | Description | Example |
|-----|-------------|---------|
| Project | Project identifier | cloud-infrastructure |
| Environment | Deployment environment | dev / staging / prod |
| Owner | Team or individual owner | Mohammad Othman |
| ManagedBy | IaC tool used | Terraform |
| CostCenter | Billing allocation | Learning |
| Application | Application name | WebApp |
| CreatedDate | Resource creation date | 2025-01-20 |
