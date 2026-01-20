<#
.SYNOPSIS
    Deploys Azure cloud infrastructure using Terraform or Bicep.

.DESCRIPTION
    This script orchestrates the deployment of Azure infrastructure including:
    - Pre-flight validation checks
    - SSH key generation (if needed)
    - Azure authentication verification
    - Terraform/Bicep deployment execution
    - Post-deployment configuration

.PARAMETER Environment
    The target environment (dev, staging, prod).

.PARAMETER DeploymentMethod
    The IaC tool to use (terraform or bicep).

.PARAMETER AutoApprove
    Skip interactive approval prompts.

.PARAMETER SkipValidation
    Skip pre-deployment validation.

.EXAMPLE
    .\deploy-infrastructure.ps1 -Environment dev -DeploymentMethod terraform

.EXAMPLE
    .\deploy-infrastructure.ps1 -Environment prod -DeploymentMethod bicep -AutoApprove

.NOTES
    Author: Mohammad Othman
    Version: 1.0.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("dev", "staging", "prod")]
    [string]$Environment,

    [Parameter(Mandatory = $false)]
    [ValidateSet("terraform", "bicep")]
    [string]$DeploymentMethod = "terraform",

    [Parameter(Mandatory = $false)]
    [switch]$AutoApprove,

    [Parameter(Mandatory = $false)]
    [switch]$SkipValidation
)

# =============================================================================
# Configuration
# =============================================================================

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$TerraformDir = Join-Path $ProjectRoot "terraform"
$BicepDir = Join-Path $ProjectRoot "bicep"
$Location = "uksouth"
$Project = "infra"

# =============================================================================
# Functions
# =============================================================================

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        "ERROR" { "Red" }
        "WARNING" { "Yellow" }
        "SUCCESS" { "Green" }
        "HEADER" { "Cyan" }
        default { "White" }
    }
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Write-Header {
    param([string]$Title)
    Write-Host ""
    Write-Host "=" * 60 -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host "=" * 60 -ForegroundColor Cyan
    Write-Host ""
}

function Test-Prerequisites {
    Write-Header "Checking Prerequisites"

    $checks = @(
        @{ Name = "Azure CLI"; Command = { az version } },
        @{ Name = "PowerShell Az Module"; Command = { Get-Module -ListAvailable -Name Az.Accounts } }
    )

    if ($DeploymentMethod -eq "terraform") {
        $checks += @{ Name = "Terraform"; Command = { terraform version } }
    }

    $allPassed = $true

    foreach ($check in $checks) {
        try {
            $null = & $check.Command 2>$null
            Write-Log "[PASS] $($check.Name) is installed" "SUCCESS"
        }
        catch {
            Write-Log "[FAIL] $($check.Name) is not installed" "ERROR"
            $allPassed = $false
        }
    }

    return $allPassed
}

function Test-AzureLogin {
    Write-Header "Verifying Azure Authentication"

    try {
        $account = az account show 2>$null | ConvertFrom-Json
        if ($account) {
            Write-Log "Logged in to Azure CLI" "SUCCESS"
            Write-Log "  Subscription: $($account.name)"
            Write-Log "  Account: $($account.user.name)"
        }
        else {
            throw "Not logged in"
        }
    }
    catch {
        Write-Log "Not logged in to Azure CLI. Running 'az login'..." "WARNING"
        az login
    }

    # Also check PowerShell Az module
    try {
        $context = Get-AzContext
        if (-not $context) {
            Write-Log "Connecting to Azure PowerShell..." "WARNING"
            Connect-AzAccount
        }
        else {
            Write-Log "Logged in to Azure PowerShell" "SUCCESS"
            Write-Log "  Subscription: $($context.Subscription.Name)"
        }
    }
    catch {
        Write-Log "Failed to connect to Azure PowerShell: $_" "ERROR"
        return $false
    }

    return $true
}

function New-SSHKeyPair {
    Write-Header "SSH Key Management"

    $sshDir = Join-Path $env:USERPROFILE ".ssh"
    $keyPath = Join-Path $sshDir "id_rsa_azure_$Environment"

    if (Test-Path "$keyPath.pub") {
        Write-Log "SSH key already exists: $keyPath.pub" "SUCCESS"
        return "$keyPath.pub"
    }

    Write-Log "Generating new SSH key pair..."

    if (-not (Test-Path $sshDir)) {
        New-Item -ItemType Directory -Path $sshDir -Force | Out-Null
    }

    ssh-keygen -t rsa -b 4096 -f $keyPath -N '""' -C "azure-$Environment@infrastructure"

    if (Test-Path "$keyPath.pub") {
        Write-Log "SSH key generated: $keyPath.pub" "SUCCESS"
        return "$keyPath.pub"
    }
    else {
        Write-Log "Failed to generate SSH key" "ERROR"
        return $null
    }
}

function Deploy-WithTerraform {
    param([string]$SSHKeyPath)

    Write-Header "Terraform Deployment"

    Set-Location $TerraformDir

    # Initialize
    Write-Log "Initializing Terraform..."
    terraform init -upgrade
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform init failed"
    }

    # Validate
    Write-Log "Validating configuration..."
    terraform validate
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform validate failed"
    }

    # Format check
    Write-Log "Checking formatting..."
    terraform fmt -check -recursive
    if ($LASTEXITCODE -ne 0) {
        Write-Log "Formatting issues found. Running terraform fmt..." "WARNING"
        terraform fmt -recursive
    }

    # Plan
    Write-Log "Creating execution plan..."
    $planFile = "tfplan-$Environment-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    $tfvarsFile = "environments/$Environment.tfvars"

    $planArgs = @(
        "plan",
        "-var-file=$tfvarsFile",
        "-var=sql_admin_password=$(New-Guid)",
        "-out=$planFile"
    )

    if ($SSHKeyPath -and (Test-Path $SSHKeyPath)) {
        $planArgs += "-var=generate_ssh_key=false"
        $planArgs += "-var=ssh_public_key_path=$SSHKeyPath"
    }

    terraform @planArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform plan failed"
    }

    # Apply
    if (-not $AutoApprove) {
        Write-Host ""
        $confirm = Read-Host "Do you want to apply this plan? (yes/no)"
        if ($confirm -ne "yes") {
            Write-Log "Deployment cancelled by user" "WARNING"
            return $false
        }
    }

    Write-Log "Applying infrastructure changes..."
    terraform apply $planFile
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform apply failed"
    }

    # Clean up plan file
    Remove-Item $planFile -ErrorAction SilentlyContinue

    # Output results
    Write-Header "Deployment Outputs"
    terraform output

    return $true
}

function Deploy-WithBicep {
    param([string]$SSHKeyPath)

    Write-Header "Bicep Deployment"

    $resourceGroup = "rg-$Project-$Environment-$Location-001"
    $templateFile = Join-Path $BicepDir "main.bicep"
    $parametersFile = Join-Path $BicepDir "parameters/$Environment.parameters.json"

    # Create resource group
    Write-Log "Creating resource group: $resourceGroup"
    az group create --name $resourceGroup --location $Location --tags "Environment=$Environment" "ManagedBy=Bicep"

    # Read SSH public key
    $sshPublicKey = ""
    if ($SSHKeyPath -and (Test-Path $SSHKeyPath)) {
        $sshPublicKey = Get-Content $SSHKeyPath -Raw
    }
    else {
        # Generate a temporary key
        $tempKey = ssh-keygen -t rsa -b 4096 -f "$env:TEMP\temp_azure_key" -N '""' -q
        $sshPublicKey = Get-Content "$env:TEMP\temp_azure_key.pub" -Raw
    }

    # Deploy
    Write-Log "Deploying infrastructure with Bicep..."

    $deploymentName = "deploy-$Environment-$(Get-Date -Format 'yyyyMMdd-HHmmss')"

    az deployment group create `
        --name $deploymentName `
        --resource-group $resourceGroup `
        --template-file $templateFile `
        --parameters $parametersFile `
        --parameters sshPublicKey="$sshPublicKey" `
        --parameters sqlAdminPassword="$(New-Guid)"

    if ($LASTEXITCODE -ne 0) {
        throw "Bicep deployment failed"
    }

    # Show outputs
    Write-Header "Deployment Outputs"
    az deployment group show --name $deploymentName --resource-group $resourceGroup --query properties.outputs

    return $true
}

# =============================================================================
# Main Execution
# =============================================================================

$startTime = Get-Date

Write-Header "Azure Cloud Infrastructure Deployment"
Write-Log "Environment: $Environment"
Write-Log "Method: $DeploymentMethod"
Write-Log "Auto-Approve: $AutoApprove"
Write-Log "Skip Validation: $SkipValidation"

try {
    # Pre-flight checks
    if (-not $SkipValidation) {
        if (-not (Test-Prerequisites)) {
            throw "Prerequisites check failed"
        }
    }

    # Azure authentication
    if (-not (Test-AzureLogin)) {
        throw "Azure authentication failed"
    }

    # SSH key
    $sshKeyPath = New-SSHKeyPair
    if (-not $sshKeyPath) {
        Write-Log "Proceeding without SSH key (will be auto-generated)" "WARNING"
    }

    # Deploy
    $success = switch ($DeploymentMethod) {
        "terraform" { Deploy-WithTerraform -SSHKeyPath $sshKeyPath }
        "bicep" { Deploy-WithBicep -SSHKeyPath $sshKeyPath }
    }

    if ($success) {
        Write-Header "Deployment Complete"
        $duration = (Get-Date) - $startTime
        Write-Log "Total duration: $($duration.ToString('hh\:mm\:ss'))" "SUCCESS"
        Write-Log "Infrastructure deployed successfully!" "SUCCESS"
        exit 0
    }
    else {
        throw "Deployment failed"
    }
}
catch {
    Write-Log "Deployment failed: $_" "ERROR"
    exit 1
}
finally {
    Set-Location $ProjectRoot
}
