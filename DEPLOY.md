# Deployment Guide

Complete step-by-step guide for deploying Azure Cloud Infrastructure.

## Table of Contents

- [Prerequisites](#prerequisites)
- [Option 1: Terraform Deployment](#option-1-terraform-deployment)
- [Option 2: Bicep Deployment](#option-2-bicep-deployment)
- [Option 3: Automated Script](#option-3-automated-script)
- [Post-Deployment Configuration](#post-deployment-configuration)
- [Validation](#validation)
- [Troubleshooting](#troubleshooting)
- [Cleanup](#cleanup)

---

## Prerequisites

### Required Tools

```powershell
# Check Azure CLI
az --version  # Requires >= 2.50

# Check Terraform (for Option 1)
terraform --version  # Requires >= 1.5

# Check PowerShell
$PSVersionTable.PSVersion  # Requires >= 7.0
```

### Azure Authentication

```powershell
# Login to Azure CLI
az login

# Set subscription (if multiple)
az account set --subscription "Your Subscription Name"

# Verify
az account show
```

```powershell
# Login to Azure PowerShell
Connect-AzAccount

# Set context
Set-AzContext -Subscription "Your Subscription Name"
```

### SSH Key Setup

```powershell
# Generate SSH key (if not exists)
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_azure -C "azure@infrastructure"

# View public key
Get-Content ~/.ssh/id_rsa_azure.pub
```

---

## Option 1: Terraform Deployment

### Step 1: Initialise

```bash
cd terraform
terraform init -upgrade
```

Expected output:
```
Terraform has been successfully initialized!
```

### Step 2: Configure Variables

Create a `terraform.tfvars` file or use environment-specific files:

```bash
# Copy example
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
code terraform.tfvars
```

**Required variables:**
```hcl
sql_admin_password = "YourSecurePassword123!"
alert_email        = "your.email@example.com"
```

### Step 3: Validate

```bash
terraform validate
```

Expected output:
```
Success! The configuration is valid.
```

### Step 4: Plan

**Development:**
```bash
terraform plan -var-file="environments/dev.tfvars" -out=tfplan
```

**Production:**
```bash
terraform plan -var-file="environments/prod.tfvars" -out=tfplan
```

Review the plan output carefully.

### Step 5: Apply

```bash
terraform apply tfplan
```

Type `yes` when prompted.

### Step 6: Save Outputs

```bash
# Display outputs
terraform output

# Save to file
terraform output -json > deployment-outputs.json
```

---

## Option 2: Bicep Deployment

### Step 1: Create Resource Group

**Development:**
```bash
az group create \
  --name rg-infra-dev-uksouth-001 \
  --location uksouth \
  --tags Environment=dev ManagedBy=Bicep
```

**Production:**
```bash
az group create \
  --name rg-infra-prod-uksouth-001 \
  --location uksouth \
  --tags Environment=prod ManagedBy=Bicep
```

### Step 2: Configure Parameters

Edit the parameter files:

```bash
code bicep/parameters/dev.parameters.json
```

**Required parameters:**
```json
{
  "sshPublicKey": {
    "value": "ssh-rsa AAAA... your-key-here"
  },
  "sqlAdminPassword": {
    "value": "YourSecurePassword123!"
  }
}
```

### Step 3: Validate Template

```bash
az deployment group validate \
  --resource-group rg-infra-dev-uksouth-001 \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters/dev.parameters.json
```

### Step 4: Deploy

**Development:**
```bash
az deployment group create \
  --name deploy-infra-dev-$(date +%Y%m%d-%H%M%S) \
  --resource-group rg-infra-dev-uksouth-001 \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters/dev.parameters.json \
  --parameters sshPublicKey="$(cat ~/.ssh/id_rsa_azure.pub)" \
  --parameters sqlAdminPassword="YourSecurePassword123!"
```

**Production:**
```bash
az deployment group create \
  --name deploy-infra-prod-$(date +%Y%m%d-%H%M%S) \
  --resource-group rg-infra-prod-uksouth-001 \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters/prod.parameters.json \
  --parameters sshPublicKey="$(cat ~/.ssh/id_rsa_azure.pub)" \
  --parameters sqlAdminPassword="YourSecurePassword123!"
```

### Step 5: View Outputs

```bash
az deployment group show \
  --resource-group rg-infra-dev-uksouth-001 \
  --name <deployment-name> \
  --query properties.outputs
```

---

## Option 3: Automated Script

The deployment script handles all steps automatically.

### Development

```powershell
.\scripts\deploy-infrastructure.ps1 `
  -Environment dev `
  -DeploymentMethod terraform
```

### Production

```powershell
.\scripts\deploy-infrastructure.ps1 `
  -Environment prod `
  -DeploymentMethod terraform `
  -AutoApprove
```

### With Bicep

```powershell
.\scripts\deploy-infrastructure.ps1 `
  -Environment dev `
  -DeploymentMethod bicep
```

---

## Post-Deployment Configuration

### Step 1: Configure VMs

```powershell
.\scripts\configure-vm.ps1 `
  -ResourceGroup "rg-infra-dev-uksouth-001" `
  -Environment dev
```

### Step 2: Apply Security Hardening

```powershell
.\scripts\harden-security.ps1 `
  -ResourceGroup "rg-infra-dev-uksouth-001"
```

### Step 3: Setup Monitoring

```powershell
.\scripts\setup-monitoring.ps1 `
  -ResourceGroup "rg-infra-dev-uksouth-001" `
  -Environment dev
```

### Step 4: Install Additional Software (Optional)

```powershell
.\scripts\install-software.ps1 `
  -ResourceGroup "rg-infra-dev-uksouth-001" `
  -Packages @("docker.io", "docker-compose")
```

---

## Validation

### Health Check

```powershell
.\scripts\health-check.ps1 `
  -ResourceGroup "rg-infra-dev-uksouth-001" `
  -Detailed
```

### Test Load Balancer

```bash
# Get public IP
LB_IP=$(az network public-ip show \
  --resource-group rg-infra-dev-uksouth-001 \
  --name pip-lb-dev-uksouth-001 \
  --query ipAddress -o tsv)

# Test health endpoint
curl http://$LB_IP/health
```

Expected output: `OK`

### Test SQL Connectivity

```bash
# Get SQL server FQDN
SQL_FQDN=$(az sql server show \
  --resource-group rg-infra-dev-uksouth-001 \
  --name sql-infra-dev-uksouth \
  --query fullyQualifiedDomainName -o tsv)

echo "SQL Server: $SQL_FQDN"
```

### Verify Backup Protection

```powershell
# Check backup status
.\scripts\backup-now.ps1 `
  -ResourceGroup "rg-infra-dev-uksouth-001"
```

### Review Monitoring

```bash
# List alert rules
az monitor metrics alert list \
  --resource-group rg-infra-dev-uksouth-001 \
  --output table
```

---

## Troubleshooting

### Terraform State Lock

```bash
# Force unlock (use with caution)
terraform force-unlock <LOCK_ID>
```

### Deployment Timeout

```bash
# Increase timeout
az deployment group create \
  --timeout 3600 \
  ... other parameters
```

### NSG Blocking Traffic

```bash
# Check NSG rules
az network nsg rule list \
  --resource-group rg-infra-dev-uksouth-001 \
  --nsg-name nsg-web-dev-uksouth-001 \
  --output table
```

### VM Not Responding

```bash
# Check VM status
az vm get-instance-view \
  --resource-group rg-infra-dev-uksouth-001 \
  --name vm-app-dev-uksouth-001 \
  --query instanceView.statuses
```

```bash
# Restart VM
az vm restart \
  --resource-group rg-infra-dev-uksouth-001 \
  --name vm-app-dev-uksouth-001
```

### Run Command on VM

```bash
az vm run-command invoke \
  --resource-group rg-infra-dev-uksouth-001 \
  --name vm-app-dev-uksouth-001 \
  --command-id RunShellScript \
  --scripts "systemctl status nginx"
```

---

## Cleanup

### Terraform Destroy

```bash
cd terraform

# Plan destruction
terraform plan -destroy -var-file="environments/dev.tfvars"

# Destroy
terraform destroy -var-file="environments/dev.tfvars"
```

### Bicep/Manual Cleanup

```bash
# Delete resource group
az group delete \
  --name rg-infra-dev-uksouth-001 \
  --yes --no-wait
```

### Automated Cleanup

```powershell
.\scripts\cleanup.ps1 `
  -Environment dev `
  -DeploymentMethod terraform
```

### Keep Backups During Cleanup

```powershell
.\scripts\cleanup.ps1 `
  -Environment dev `
  -DeploymentMethod terraform `
  -KeepBackups
```

---

## Next Steps

After deployment:

1. **Configure DNS**: Point your domain to the load balancer IP
2. **SSL Certificates**: Configure HTTPS with Azure Application Gateway or Let's Encrypt
3. **CI/CD Pipeline**: Set up automated deployments with Azure DevOps or GitHub Actions
4. **Cost Monitoring**: Set up budget alerts in Azure Cost Management
5. **Security Review**: Run Azure Security Center recommendations

---

## Support

For issues or questions:

1. Check [Troubleshooting](#troubleshooting) section
2. Review Azure Activity Logs
3. Check Terraform/Bicep documentation
4. Raise an issue in the repository

---

*Last updated: January 2025*
