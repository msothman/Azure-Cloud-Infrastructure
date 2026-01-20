# Design Decisions

This document outlines the key architectural and implementation decisions made for the Azure Cloud Infrastructure project, following the Microsoft Azure Well-Architected Framework principles and NOS TECDT90342 (Deploy and configure cloud infrastructure) standards. Each decision includes rationale, alternatives considered, and trade-offs.

## Table of Contents

- [Infrastructure as Code](#infrastructure-as-code)
- [Compute Strategy](#compute-strategy)
- [Network Architecture](#network-architecture)
- [Storage Strategy](#storage-strategy)
- [Database Selection](#database-selection)
- [Security Design](#security-design)
- [Monitoring Strategy](#monitoring-strategy)
- [Backup Strategy](#backup-strategy)
- [Cost Optimisation](#cost-optimisation)
- [Environment Strategy](#environment-strategy)

---

## Infrastructure as Code

### Decision: Dual IaC Support (Terraform + Bicep)

**Rationale:**
- Terraform provides multi-cloud portability and mature ecosystem
- Bicep offers native Azure integration and simpler syntax
- Supporting both provides flexibility for different team preferences

**Alternatives Considered:**

| Option | Pros | Cons |
|--------|------|------|
| Terraform Only | Multi-cloud, large community | Requires separate tooling |
| Bicep Only | Native Azure, simpler | Azure-only, newer |
| ARM Templates | Native, full feature support | Verbose, hard to maintain |
| Pulumi | Programming language support | Learning curve, licensing |

**Trade-offs:**
- Additional maintenance for two codebases
- Need to keep configurations synchronised
- More comprehensive documentation required

---

## Compute Strategy

### Decision: VM Scale Set for Web Tier + Standalone VM for App Tier

**Rationale:**
- VMSS provides automatic scaling for variable web traffic
- Standalone VM sufficient for backend processing (can be scaled later)
- Reduces complexity while maintaining scalability where needed

**Architecture Comparison:**

```mermaid
flowchart LR
    subgraph CHOSEN[Chosen: VMSS + VM]
        LB1{{LB}} --> VMSS1[VMSS 1-10]
        VMSS1 --> APP1[App VM]
    end

    subgraph ALT1[Alternative: All VMSS]
        LB2{{LB}} --> VMSS2[Web VMSS]
        VMSS2 --> VMSS3[App VMSS]
    end

    subgraph ALT2[Alternative: All VMs]
        LB3{{LB}} --> VM1[Web VM 1]
        LB3 --> VM2[Web VM 2]
        VM1 --> VM3[App VM]
        VM2 --> VM3
    end
```

**Alternatives Considered:**

| Option | Cost | Complexity | Scalability |
|--------|------|------------|-------------|
| VMSS + VM (chosen) | Medium | Low | High (web) |
| All VMSS | High | Medium | Very High |
| All VMs + Availability Set | Low | Low | Manual |
| Azure Container Apps | Medium | Medium | Very High |
| Azure Kubernetes Service | High | High | Very High |

**Trade-offs:**
- App tier requires manual scaling or upgrade to VMSS later
- VMSS has slight overhead vs standalone VMs
- Good balance of complexity vs capability

### Decision: Ubuntu 22.04 LTS

**Rationale:**
- Long-term support until 2027
- Wide Azure ecosystem support
- Lower licensing cost than Windows

**Alternatives Considered:**
- Windows Server: Higher cost, better for .NET workloads
- RHEL: Enterprise support, higher cost
- Debian: Stable but less Azure tooling

---

## Network Architecture

### Decision: 4-Subnet Segmentation

**Rationale:**
- Clear separation of concerns (Web, App, Data, Mgmt)
- Enables micro-segmentation with NSGs
- Follows Microsoft best practices for 3-tier apps

**Network Design:**

```mermaid
flowchart TB
    subgraph VNET[VNet 10.0.0.0/16]
        subgraph WEB[Web 10.0.1.0/24]
            W[Public-facing]
        end
        subgraph APP[App 10.0.2.0/24]
            A[Internal only]
        end
        subgraph DATA[Data 10.0.3.0/24]
            D[Isolated]
        end
        subgraph MGMT[Mgmt 10.0.4.0/24]
            M[Admin access]
        end
    end

    WEB --> APP
    APP --> DATA
    MGMT --> WEB
    MGMT --> APP

    style WEB fill:#C8E6C9,color:#000
    style APP fill:#FFE0B2,color:#000
    style DATA fill:#F8BBD9,color:#000
    style MGMT fill:#E1BEE7,color:#000
```

**Alternatives Considered:**

| Option | Subnets | Security | Complexity |
|--------|---------|----------|------------|
| 4 Subnets (chosen) | Web, App, Data, Mgmt | High | Medium |
| 3 Subnets | Web, App, Data | Medium | Low |
| 2 Subnets | Frontend, Backend | Low | Very Low |
| Hub-Spoke | Multiple VNets | Very High | High |

**Trade-offs:**
- More subnets = more NSG rules to maintain
- Better security isolation
- Future-proof for adding services

### Decision: Standard Load Balancer (not Basic)

**Rationale:**
- Zone redundancy support
- Better SLA (99.99%)
- Required for VMSS with multiple instances
- Health probes with HTTP path checking

**Cost Impact:**
- ~£18/month fixed cost
- Justified by reliability and features

---

## Storage Strategy

### Decision: Single Storage Account with Multiple Containers

**Rationale:**
- Simplified management
- Unified lifecycle policies
- Cost effective for moderate workloads

**Container Structure:**

```
stinfra{env}{location}001/
├── data/        # Application data
├── backups/     # Configuration backups
└── logs/        # Archived logs
```

**Alternatives Considered:**

| Option | Accounts | Use Case |
|--------|----------|----------|
| Single account (chosen) | 1 | Small-medium workloads |
| Multiple accounts | 3+ | High throughput, isolation |
| Premium storage | 1 | Low-latency requirements |

### Decision: Lifecycle Management (Hot → Cool → Archive)

**Rationale:**
- Automatic cost optimisation
- Compliance with data retention policies
- No manual intervention required

**Policy Configuration:**

| Transition | Days | Estimated Savings |
|------------|------|-------------------|
| Hot → Cool | 30 | 40% storage cost |
| Cool → Archive | 90 | 70% storage cost |
| Delete | 365 | 100% |

---

## Database Selection

### Decision: Azure SQL Database (PaaS) over SQL Server VM

**Rationale:**
- Fully managed, no OS patching
- Built-in high availability
- Automatic backups and point-in-time restore
- Lower TCO for most workloads

**Comparison:**

```mermaid
flowchart LR
    subgraph PAAS[PaaS: Azure SQL]
        SQL1[(Managed)]
        SQL1 --> HA1[Auto HA]
        SQL1 --> BACKUP1[Auto Backup]
        SQL1 --> PATCH1[Auto Patch]
    end

    subgraph IAAS[IaaS: SQL VM]
        SQL2[(Self-managed)]
        SQL2 --> HA2[Manual HA]
        SQL2 --> BACKUP2[Manual Backup]
        SQL2 --> PATCH2[Manual Patch]
    end
```

**Alternatives Considered:**

| Option | Management | Cost | Flexibility |
|--------|------------|------|-------------|
| Azure SQL (chosen) | Low | Medium | Medium |
| SQL Server VM | High | Variable | High |
| PostgreSQL | Low | Lower | High |
| Cosmos DB | Low | Variable | Very High |

**SKU Selection:**

| Environment | SKU | DTU | Max Size | Reason |
|-------------|-----|-----|----------|--------|
| Development | Basic | 5 | 2 GB | Cost optimisation |
| Production | S1 | 20 | 250 GB | Performance + redundancy |

---

## Security Design

### Decision: Defence-in-Depth with Managed Identities

**Rationale:**
- Multiple security layers prevent single points of failure
- Managed identities eliminate credential management
- Key Vault centralises secrets

**Security Layers:**

```mermaid
flowchart TB
    subgraph PERIMETER[Perimeter]
        P1[Load Balancer]
        P2[Public IP restrictions]
    end

    subgraph NETWORK[Network]
        N1[NSGs per subnet]
        N2[VNet isolation]
        N3[Service endpoints]
    end

    subgraph IDENTITY[Identity]
        I1[Managed Identity]
        I2[RBAC]
        I3[No passwords in code]
    end

    subgraph APPLICATION[Application]
        A1[SSH key auth]
        A2[Fail2ban]
        A3[Auto updates]
    end

    subgraph DATA[Data]
        D1[TDE encryption]
        D2[AES-256 at rest]
        D3[TLS 1.2 in transit]
    end

    PERIMETER --> NETWORK --> IDENTITY --> APPLICATION --> DATA
```

### Decision: Key Vault for All Secrets

**Rationale:**
- Centralised secret management
- Audit logging
- Automatic rotation support
- RBAC integration

**Secrets Stored:**

| Secret | Type | Rotation |
|--------|------|----------|
| SQL Password | Password | Manual |
| Storage Key | Key | Auto-rotatable |
| SSH Private Key | Key | Manual |
| Connection Strings | String | On change |

---

## Monitoring Strategy

### Decision: Centralised Log Analytics with Alert Rules

**Rationale:**
- Single pane of glass for all resources
- Kusto Query Language (KQL) for analysis
- Integration with Azure Monitor alerts
- Cost-effective at scale

**Monitoring Architecture:**

```mermaid
flowchart TB
    subgraph SOURCES[Sources]
        VM[VMs]
        SQL[SQL]
        STOR[Storage]
        KV[Key Vault]
    end

    subgraph COLLECTION[Collection]
        LA[(Log Analytics)]
        DIAG[Diagnostic Settings]
    end

    subgraph ANALYSIS[Analysis]
        QUERY[KQL Queries]
        INSIGHTS[VM Insights]
        SOLUTIONS[Solutions]
    end

    subgraph ACTION[Action]
        ALERTS[Alert Rules]
        AG[Action Groups]
        EMAIL[Notifications]
    end

    SOURCES --> DIAG --> LA
    LA --> ANALYSIS
    ANALYSIS --> ALERTS --> AG --> EMAIL
```

**Alert Priorities:**

| Severity | Use Case | Response Time |
|----------|----------|---------------|
| Critical | Service down | Immediate |
| Warning | Performance degradation | < 1 hour |
| Information | Audit events | Next business day |

---

## Backup Strategy

### Decision: Recovery Services Vault with Tiered Retention

**Rationale:**
- Native Azure backup solution
- Application-consistent backups
- Geo-redundant options for production
- Compliance-friendly retention policies

**Retention Configuration:**

| Environment | Daily | Weekly | Monthly |
|-------------|-------|--------|---------|
| Development | 7 days | None | None |
| Staging | 14 days | 8 weeks | 6 months |
| Production | 30 days | 12 weeks | 12 months |

**Backup Schedule:**

```mermaid
gantt
    title Daily Backup Schedule
    dateFormat HH:mm
    axisFormat %H:%M

    section Backups
    VM Backup (Daily) :02:00, 1h
    Log Backup (Hourly) :00:00, 24h
    SQL PITR (Continuous) :00:00, 24h
```

---

## Cost Optimisation

### Decision: Environment-Specific Sizing

**Rationale:**
- Development doesn't need production capacity
- Auto-scaling prevents over-provisioning
- Reserved instances for predictable production workloads

**Cost Comparison:**

| Component | Dev Cost | Prod Cost | Savings Strategy |
|-----------|----------|-----------|------------------|
| Compute | £30/mo | £180/mo | Right-sizing, B-series dev |
| Database | £4/mo | £25/mo | Basic SKU for dev |
| Storage | £5/mo | £20/mo | Lifecycle policies |
| Backup | £5/mo | £40/mo | Shorter retention dev |
| **Total** | **£72/mo** | **£328/mo** | |

### Decision: Auto-Shutdown for Development

**Rationale:**
- Development VMs not needed 24/7
- Significant cost savings (up to 60%)
- Can be overridden when needed

---

## Environment Strategy

### Decision: Three Environments (Dev, Staging, Prod)

**Rationale:**
- Development: Rapid iteration, cost optimised
- Staging: Pre-production testing, mirrors prod
- Production: Full redundancy, strict controls

**Environment Comparison:**

| Aspect | Dev | Staging | Prod |
|--------|-----|---------|------|
| Region | Flexible | Same as Prod | Primary |
| VMSS Min | 1 | 2 | 2 |
| VMSS Max | 2 | 4 | 10 |
| SQL SKU | Basic | S0 | S1 |
| Storage | LRS | GRS | GRS |
| Backups | 7 days | 14 days | 30 days |
| Zone Redundant | No | No | Yes |

### Decision: Separate Resource Groups per Environment

**Rationale:**
- Clear resource isolation
- Independent RBAC per environment
- Simplified billing attribution
- Clean teardown capability

---

## Future Considerations

### Potential Enhancements

1. **Azure Front Door**: Global load balancing and CDN
2. **Azure Firewall**: Centralised network security
3. **Private Endpoints**: Private connectivity to PaaS services
4. **Azure Bastion**: Secure VM access without public IPs
5. **Container Migration**: Move to AKS for microservices
6. **Multi-Region**: Disaster recovery with paired regions

### Decision Log

| Date | Decision | Rationale |
|------|----------|-----------|
| 2026-01 | VMSS for web tier | Scalability requirement |
| 2026-01 | Azure SQL PaaS | Reduced operational overhead |
| 2026-01 | Dual IaC (TF + Bicep) | Team flexibility |
| 2026-01 | 4-subnet design | Security segmentation |
| 2026-01 | Key Vault integration | Centralised secrets |

---

## NOS Compliance Mapping

This document supports the evidence requirements for **NOS TECDT90342 - Deploy and configure cloud infrastructure**.

| Performance Criteria | Design Decision Evidence |
|---------------------|--------------------------|
| PC1: Define deployment requirements | Requirements analysis in INFRASTRUCTURE_SPEC.md |
| PC2: Develop deployment plans | DEPLOY.md guide, environment configurations |
| PC3: Apply IaC principles | Terraform (19 files) + Bicep (6 modules) |
| PC4: Configure VMs, storage, networking | vmss.tf, virtual-machines.tf, storage.tf, networking.tf, database.tf |
| PC5: Manage configuration changes | Environment-specific tfvars (dev/staging/prod) |
| PC6: Create automation scripts | 10 PowerShell scripts for deployment, scaling, backup, monitoring |
| PC7: Implement security measures | security.tf, key-vault.tf, defence-in-depth NSG rules |
| PC8: Configure access controls, encryption | Key Vault secrets, TDE, TLS 1.2, managed identities |
| PC9: Set up VNets, subnets, NSGs, load balancers | networking.tf (4 subnets, 4 NSGs), load-balancer.tf |
| PC10: Implement monitoring and logging | monitoring.tf, Log Analytics, VM Insights, diagnostic settings |
| PC11: Configure alerts | Alert rules for CPU, DTU, heartbeat, security events |
| PC12: Maintain documentation | README.md, DEPLOY.md, ARCHITECTURE.md, DESIGN_DECISIONS.md |

**Reference:** [NOS TECDT90342](https://www.ukstandards.org.uk/NOS/TECDT90342)

---

## Document Information

| Property | Value |
|----------|-------|
| Author | Mohammad Othman |
| Standard | NOS TECDT90342 |
| Last Updated | January 2026 |
| Review Cycle | Quarterly |
| Approval | Architecture Review Board |

---

## References

### Frameworks and Standards

- [Microsoft Azure Well-Architected Framework](https://docs.microsoft.com/azure/architecture/framework/)
- [Azure Architecture Center](https://docs.microsoft.com/azure/architecture/)
- [National Occupational Standards (NOS)](https://www.ukstandards.org.uk/)

### Infrastructure as Code

- [Terraform AzureRM Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Azure Bicep Documentation](https://docs.microsoft.com/azure/azure-resource-manager/bicep/)
- [HashiCorp Terraform Best Practices](https://www.terraform.io/docs/cloud/guides/recommended-practices/)

### Security

- [Azure Security Best Practices](https://docs.microsoft.com/azure/security/fundamentals/best-practices-and-patterns)
- [Azure Key Vault Documentation](https://docs.microsoft.com/azure/key-vault/)
- [Network Security Groups](https://docs.microsoft.com/azure/virtual-network/network-security-groups-overview)
