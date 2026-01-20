# Azure Cloud Infrastructure

A production-grade, enterprise-level Azure infrastructure deployment for scalable web applications, implementing Infrastructure as Code (IaC) with dual Terraform and Bicep support. This project demonstrates professional cloud infrastructure deployment and configuration following the Microsoft Azure Well-Architected Framework and NOS TECDT90342 standards.

## Architecture

```mermaid
flowchart TB
    subgraph INTERNET
        Users([Users])
    end

    subgraph AZURE["AZURE - NORTH EUROPE"]
        subgraph RG[Resource Group]

            subgraph MONITOR[Monitoring & Security]
                LA[(Log Analytics)]
                KV[(Key Vault)]
                RSV[(Recovery Vault)]
            end

            subgraph VNET[Virtual Network - 10.0.0.0/16]

                subgraph WEB[Web Tier - 10.0.1.0/24]
                    LB{{Load Balancer}}
                    VMSS[VM Scale Set]
                end

                subgraph APP[App Tier - 10.0.2.0/24]
                    APPVM[Application VM]
                end

                subgraph DATA[Data Tier - 10.0.3.0/24]
                    SQL[(SQL Database)]
                    BLOB[(Blob Storage)]
                end

                subgraph MGMT[Management - 10.0.4.0/24]
                    ADMIN[Admin Access]
                end

            end
        end
    end

    Users -->|HTTPS| LB
    LB --> VMSS
    VMSS --> APPVM
    APPVM --> SQL
    APPVM --> BLOB
    MGMT -.->|SSH| VMSS
    MGMT -.->|SSH| APPVM

    style INTERNET fill:#ECEFF1,stroke:#546E7A,color:#000
    style AZURE fill:#E3F2FD,stroke:#1565C0,stroke-width:2px,color:#000
    style MONITOR fill:#FCE4EC,stroke:#C2185B,color:#000
    style VNET fill:#E8F5E9,stroke:#2E7D32,color:#000
    style WEB fill:#E3F2FD,stroke:#1976D2,color:#000
    style APP fill:#FFF3E0,stroke:#EF6C00,color:#000
    style DATA fill:#E8F5E9,stroke:#388E3C,color:#000
    style MGMT fill:#E1BEE7,stroke:#7B1FA2,color:#000
```

For detailed architecture diagrams and design decisions, see:
- [ARCHITECTURE.md](docs/ARCHITECTURE.md) - Comprehensive architecture documentation
- [DESIGN_DECISIONS.md](docs/DESIGN_DECISIONS.md) - Design rationale and trade-offs

## Features

- **High Availability**: VM Scale Set with auto-scaling (1-10 instances) and zone redundancy
- **Network Segmentation**: Four-tier subnet architecture with NSG defence-in-depth
- **Dual IaC Support**: Both Terraform and Bicep implementations for flexibility
- **Security First**: Key Vault integration, managed identities, encryption at rest/transit
- **Auto-Scaling**: CPU and memory-based scaling with configurable thresholds
- **Cost Optimised**: Environment-specific configurations (dev/staging/prod)
- **Enterprise Monitoring**: Azure Monitor with Log Analytics, VM Insights, and alerting
- **Disaster Recovery**: Recovery Services Vault with tiered backup retention

## Technology Stack

| Component | Technology | Purpose |
|-----------|------------|---------|
| IaC (Primary) | Terraform >= 1.5 | Multi-cloud portable infrastructure |
| IaC (Native) | Azure Bicep | Native Azure deployment |
| Cloud | Microsoft Azure | Cloud platform |
| Compute | VM Scale Set + VMs | Ubuntu 22.04 LTS servers |
| Database | Azure SQL Database | Managed relational storage |
| Storage | Azure Blob Storage | File and backup storage |
| Networking | VNet, NSG, Load Balancer | Network infrastructure |
| Security | Azure Key Vault | Secrets management |
| Monitoring | Azure Monitor, Log Analytics | Observability and alerting |
| Backup | Recovery Services Vault | VM and data protection |
| Scripting | PowerShell 7+ | Deployment automation |

## Project Structure

```
Cloud Infrastructure/
├── docs/
│   ├── ARCHITECTURE.md          # Detailed architecture documentation
│   ├── DESIGN_DECISIONS.md      # Design rationale and trade-offs
│   └── INFRASTRUCTURE_SPEC.md   # Technical specifications
├── terraform/
│   ├── main.tf                  # Main configuration
│   ├── variables.tf             # Input variables
│   ├── outputs.tf               # Output values
│   ├── providers.tf             # Provider configuration
│   ├── versions.tf              # Version constraints
│   ├── locals.tf                # Local values and naming
│   ├── resource-group.tf        # Resource group
│   ├── networking.tf            # VNet, Subnets, NSGs
│   ├── load-balancer.tf         # Standard Load Balancer
│   ├── vmss.tf                  # VM Scale Set with auto-scaling
│   ├── virtual-machines.tf      # Application VM
│   ├── storage.tf               # Storage account
│   ├── database.tf              # Azure SQL Database
│   ├── key-vault.tf             # Key Vault and secrets
│   ├── monitoring.tf            # Log Analytics and alerts
│   ├── backup.tf                # Recovery Services Vault
│   ├── security.tf              # RBAC and security alerts
│   └── environments/
│       ├── dev.tfvars           # Development configuration
│       ├── staging.tfvars       # Staging configuration
│       └── prod.tfvars          # Production configuration
├── bicep/
│   ├── main.bicep               # Main template
│   ├── modules/
│   │   ├── networking.bicep     # Network module
│   │   ├── compute.bicep        # Compute module
│   │   ├── storage.bicep        # Storage module
│   │   ├── database.bicep       # Database module
│   │   └── monitoring.bicep     # Monitoring module
│   └── parameters/
│       ├── dev.parameters.json  # Development parameters
│       └── prod.parameters.json # Production parameters
├── configuration/
│   └── cloud-init.yaml          # VM bootstrap configuration
├── scripts/
│   ├── deploy-infrastructure.ps1 # Automated deployment
│   ├── configure-vm.ps1          # VM configuration
│   ├── install-software.ps1      # Software installation
│   ├── harden-security.ps1       # Security hardening
│   ├── setup-monitoring.ps1      # Monitoring setup
│   ├── scale-resources.ps1       # Manual scaling
│   ├── backup-now.ps1            # On-demand backup
│   ├── health-check.ps1          # Health monitoring
│   ├── cost-report.ps1           # Cost analysis
│   └── cleanup.ps1               # Resource cleanup
├── DEPLOY.md                     # Deployment guide
├── README.md                     # This file
├── .gitignore
└── LICENSE
```

## Quick Start

### Prerequisites

- **Azure Subscription** with Contributor access
- **Azure CLI** >= 2.50.0
- **Terraform** >= 1.5.0 (for Terraform deployment)
- **PowerShell** 7+
- **Git** for version control

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/msothman/Azure-Cloud-Infrastructure.git
   cd Azure-Cloud-Infrastructure
   ```

2. **Login to Azure**
   ```bash
   az login
   az account set --subscription "Your Subscription Name"
   ```

3. **Run validation**
   ```powershell
   .\scripts\deploy-infrastructure.ps1 -Environment dev -ValidateOnly
   ```

4. **Deploy infrastructure**
   ```powershell
   .\scripts\deploy-infrastructure.ps1 -Environment dev -DeploymentMethod terraform
   ```

### Manual Deployment (Terraform)

```bash
cd terraform

# Initialise Terraform
terraform init

# Plan deployment
terraform plan -var-file="environments/dev.tfvars" -out=tfplan

# Apply configuration
terraform apply tfplan
```

### Manual Deployment (Bicep)

```bash
# Create resource group
az group create --name rg-infra-dev-neu-001 --location northeurope

# Deploy with Bicep
az deployment group create \
  --resource-group rg-infra-dev-neu-001 \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters/dev.parameters.json
```

## Accessing Resources

### SSH Access

VMs are accessible via Load Balancer NAT rules:

| VM | Command |
|----|---------|
| VMSS Instance | `ssh azureadmin@<public-ip>` |
| App VM | `ssh -p 2222 azureadmin@<public-ip>` |

Replace `<public-ip>` with your Load Balancer's public IP from `terraform output`.

### Service Endpoints

| Service | Endpoint |
|---------|----------|
| Web Application | `http://<public-ip>` |
| SQL Server | `sql-infra-<env>-neu-001.database.windows.net` |
| Key Vault | `https://kv-infra-<env>-*.vault.azure.net/` |

### Verify Deployment

```bash
# List resources
az resource list --resource-group rg-infra-dev-neu-001 --output table

# Check VMSS status
az vmss list-instances --resource-group rg-infra-dev-neu-001 \
  --name vmss-web-dev-neu --output table

# Test web endpoint
curl http://<public-ip>
```

## Environment Configuration

| Setting | Development | Staging | Production |
|---------|-------------|---------|------------|
| Region | North Europe | North Europe | North Europe |
| VM Size | Standard_DS1_v2 | Standard_D2s_v3 | Standard_D2s_v3 |
| VMSS SKU | Standard_D2s_v3 | Standard_D2s_v3 | Standard_D4s_v3 |
| VMSS Instances | 1-2 | 2-4 | 2-10 |
| SQL SKU | Basic (5 DTU) | S0 (10 DTU) | S1 (20 DTU) |
| Storage Redundancy | LRS | GRS | GRS |
| Log Retention | 30 days | 60 days | 90 days |
| Backup Retention | 7 days | 14 days | 30 days |
| Zone Redundancy | No | No | Yes |

## Security

### Implemented Controls

| Control | Implementation |
|---------|----------------|
| Network Segmentation | 4-tier NSGs with explicit deny-all rules |
| Secrets Management | Azure Key Vault with RBAC access |
| Identity | Managed Identities for all VMs (no passwords) |
| Encryption at Rest | AES-256 for storage, TDE for SQL |
| Encryption in Transit | TLS 1.2 minimum for all services |
| Access Control | Azure RBAC with least privilege |
| Monitoring | Security alerts for unauthorized access |
| Hardening | Fail2ban, automatic security updates |

### Security Alerts

| Alert | Severity | Trigger |
|-------|----------|---------|
| Unauthorized Access | Critical | >3 failed admin operations in 5 min |
| Key Vault Access | Error | >5 failed access attempts in 5 min |
| Resource Deletion | Warning | Any resource group deletion |
| NSG Rule Change | Warning | Any NSG modification |
| Failed Logins | Critical | >5 failed SQL logins in 5 min |

## Cost Estimation

| Component | Development | Staging | Production |
|-----------|-------------|---------|------------|
| Compute (VMSS + VM) | ~£30/month | ~£120/month | ~£180/month |
| SQL Database | ~£4/month | ~£12/month | ~£25/month |
| Storage | ~£5/month | ~£10/month | ~£20/month |
| Load Balancer | ~£18/month | ~£18/month | ~£18/month |
| Monitoring | ~£5/month | ~£15/month | ~£30/month |
| Backup | ~£5/month | ~£20/month | ~£40/month |
| Key Vault | ~£5/month | ~£5/month | ~£15/month |
| **Total** | **~£72/month** | **~£200/month** | **~£328/month** |

Run `.\scripts\cost-report.ps1` for detailed breakdown.

## Operations

### Scaling

```powershell
# Scale VMSS to 5 instances
.\scripts\scale-resources.ps1 -ResourceGroup "rg-infra-dev-neu-001" `
  -VMSSName "vmss-web-dev-neu" -InstanceCount 5
```

### Health Check

```powershell
.\scripts\health-check.ps1 -ResourceGroup "rg-infra-dev-neu-001" -Detailed
```

### Backup

```powershell
# Trigger immediate backup
.\scripts\backup-now.ps1 -ResourceGroup "rg-infra-dev-neu-001" -All
```

### Cost Analysis

```powershell
.\scripts\cost-report.ps1 -ResourceGroup "rg-infra-dev-neu-001"
```

## Troubleshooting

### Common Issues

**Subscription not found**
```powershell
az account list --output table
az account set --subscription "Your Subscription Name"
```

**Permission denied**
- Ensure you have Contributor role on the subscription
- Check if Azure Policy is blocking resource creation

**Resource provider not registered**
```powershell
az provider register --namespace Microsoft.Compute
az provider register --namespace Microsoft.Network
az provider register --namespace Microsoft.Storage
az provider register --namespace Microsoft.Sql
az provider register --namespace Microsoft.KeyVault
az provider register --namespace Microsoft.RecoveryServices
```

**SKU not available in region**
```powershell
az vm list-skus --location northeurope --size Standard_D --output table
```

**Quota exceeded**
```powershell
az vm list-usage --location northeurope --output table
# Request quota increase via Azure Portal > Subscriptions > Usage + quotas
```

## Cleanup

To destroy all resources:

```powershell
.\scripts\cleanup.ps1 -Environment dev -DeploymentMethod terraform
```

**Warning:** Destroying production requires typing `DESTROY-PROD` to confirm.

## Integration with Cloud Architecture

This project can operate standalone or integrate with the [Azure Cloud Architecture](https://github.com/msothman/Azure-Cloud-Architecture) project:

```hcl
# Use existing VNet from Cloud Architecture
use_existing_network         = true
existing_vnet_name           = "vnet-cloudarch-dev-swc-001"
existing_vnet_resource_group = "rg-cloudarch-dev-swc-001"
```

---

## NOS Compliance

This project meets **NOS TECDT90342 - Deploy and configure cloud infrastructure** standards.

| Performance Criteria | Evidence |
|---------------------|----------|
| PC1: Define deployment requirements | Requirements in INFRASTRUCTURE_SPEC.md, DESIGN_DECISIONS.md |
| PC2: Develop deployment plans | DEPLOY.md with step-by-step guide, environment configs |
| PC3: Apply IaC principles | Terraform (19 files) + Bicep (6 modules) |
| PC4: Configure VMs, storage, networking | vmss.tf, virtual-machines.tf, storage.tf, networking.tf |
| PC5: Manage configuration changes | Environment-specific tfvars, version control |
| PC6: Create automation scripts | 10 PowerShell scripts (deploy, scale, backup, health-check) |
| PC7: Implement security measures | security.tf, key-vault.tf, NSG rules |
| PC8: Configure access controls, encryption | Key Vault secrets, TDE, TLS 1.2, RBAC |
| PC9: Set up VNets, subnets, NSGs, load balancers | networking.tf (4 subnets, 4 NSGs), load-balancer.tf |
| PC10: Implement monitoring and logging | monitoring.tf, Log Analytics, VM Insights |
| PC11: Configure alerts | CPU, DTU, heartbeat, security alerts |
| PC12: Maintain documentation | README, DEPLOY, ARCHITECTURE, DESIGN_DECISIONS |

**Reference:** [NOS TECDT90342](https://www.ukstandards.org.uk/NOS/TECDT90342)

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

## Author

**Mohammad Othman**

- Cloud Infrastructure Design
- Infrastructure as Code (Terraform & Bicep)
- Azure Solutions Architecture

---

## Acknowledgements

### Frameworks and Documentation

- [Microsoft Azure Well-Architected Framework](https://docs.microsoft.com/azure/architecture/framework/)
- [Terraform Azure Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Azure Bicep Documentation](https://docs.microsoft.com/azure/azure-resource-manager/bicep/)
- [Azure Architecture Center](https://docs.microsoft.com/azure/architecture/)
- [National Occupational Standards (NOS)](https://www.ukstandards.org.uk/)

### Related Certifications

| Certification | Provider | Relevance |
|---------------|----------|-----------|
| [AZ-900: Azure Fundamentals](https://learn.microsoft.com/credentials/certifications/azure-fundamentals/) | Microsoft | Cloud concepts, Azure services, pricing |
| [AZ-104: Azure Administrator](https://learn.microsoft.com/credentials/certifications/azure-administrator/) | Microsoft | VM, VNet, NSG, Storage, VMSS management |
| [AZ-305: Azure Solutions Architect](https://learn.microsoft.com/credentials/certifications/azure-solutions-architect/) | Microsoft | Multi-tier architecture, scalability design |
| [AZ-500: Azure Security Engineer](https://learn.microsoft.com/credentials/certifications/azure-security-engineer/) | Microsoft | Key Vault, NSGs, managed identities, encryption |
| [AZ-400: DevOps Engineer](https://learn.microsoft.com/credentials/certifications/devops-engineer/) | Microsoft | CI/CD, IaC automation, PowerShell scripts |
| [HashiCorp Terraform Associate](https://www.hashicorp.com/certification/terraform-associate) | HashiCorp | Infrastructure as Code, Terraform modules |

---

*Built with Terraform and Bicep for Microsoft Azure*
