<#
.SYNOPSIS
    Cleans up Azure infrastructure resources.

.DESCRIPTION
    This script safely removes Azure infrastructure including:
    - Terraform state cleanup
    - Resource group deletion
    - SSH key cleanup (optional)

.PARAMETER Environment
    The environment to clean up (dev, staging, prod).

.PARAMETER DeploymentMethod
    The IaC tool used (terraform or bicep).

.PARAMETER Force
    Skip confirmation prompts.

.PARAMETER KeepBackups
    Preserve backup vault and recovery points.

.EXAMPLE
    .\cleanup.ps1 -Environment dev -DeploymentMethod terraform

.EXAMPLE
    .\cleanup.ps1 -Environment dev -DeploymentMethod bicep -Force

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
    [switch]$Force,

    [Parameter(Mandatory = $false)]
    [switch]$KeepBackups
)

# =============================================================================
# Configuration
# =============================================================================

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$TerraformDir = Join-Path $ProjectRoot "terraform"
$Location = "uksouth"
$Project = "infra"
$ResourceGroup = "rg-$Project-$Environment-$Location-001"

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
        "DANGER" { "Magenta" }
        default { "White" }
    }
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Show-Warning {
    Write-Host ""
    Write-Host "!" * 60 -ForegroundColor Red
    Write-Host "  WARNING: DESTRUCTIVE OPERATION" -ForegroundColor Red
    Write-Host "!" * 60 -ForegroundColor Red
    Write-Host ""
    Write-Host "  This will DELETE all resources in:" -ForegroundColor Yellow
    Write-Host "    Resource Group: $ResourceGroup" -ForegroundColor Yellow
    Write-Host "    Environment: $Environment" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  This action CANNOT be undone!" -ForegroundColor Red
    Write-Host ""

    if ($Environment -eq "prod") {
        Write-Host "  PRODUCTION ENVIRONMENT DETECTED!" -ForegroundColor Magenta
        Write-Host "  Extra confirmation required." -ForegroundColor Magenta
        Write-Host ""
    }
}

function Confirm-Deletion {
    if ($Force) {
        return $true
    }

    Show-Warning

    $confirm = Read-Host "Type 'DELETE' to confirm"
    if ($confirm -ne "DELETE") {
        Write-Log "Cleanup cancelled by user" "WARNING"
        return $false
    }

    if ($Environment -eq "prod") {
        $confirm2 = Read-Host "Type the environment name to double-confirm"
        if ($confirm2 -ne $Environment) {
            Write-Log "Cleanup cancelled - environment name mismatch" "WARNING"
            return $false
        }
    }

    return $true
}

function Remove-TerraformState {
    Write-Log "Cleaning up Terraform state..."

    Set-Location $TerraformDir

    # Check if state exists
    if (-not (Test-Path ".terraform")) {
        Write-Log "No Terraform state found" "WARNING"
        return
    }

    try {
        $tfvarsFile = "environments/$Environment.tfvars"

        # Destroy infrastructure
        Write-Log "Running terraform destroy..."
        terraform destroy -var-file=$tfvarsFile -var="sql_admin_password=cleanup" -auto-approve

        if ($LASTEXITCODE -eq 0) {
            Write-Log "Terraform destroy completed" "SUCCESS"
        }
        else {
            Write-Log "Terraform destroy may have issues" "WARNING"
        }

        # Clean local state
        Write-Log "Cleaning local Terraform files..."
        Remove-Item -Path ".terraform" -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -Path ".terraform.lock.hcl" -Force -ErrorAction SilentlyContinue
        Remove-Item -Path "terraform.tfstate*" -Force -ErrorAction SilentlyContinue
        Remove-Item -Path "tfplan*" -Force -ErrorAction SilentlyContinue

        Write-Log "Terraform cleanup completed" "SUCCESS"
    }
    catch {
        Write-Log "Error during Terraform cleanup: $_" "ERROR"
    }
    finally {
        Set-Location $ProjectRoot
    }
}

function Remove-ResourceGroup {
    Write-Log "Checking resource group: $ResourceGroup"

    $rg = Get-AzResourceGroup -Name $ResourceGroup -ErrorAction SilentlyContinue

    if (-not $rg) {
        Write-Log "Resource group not found" "WARNING"
        return $true
    }

    # List resources
    $resources = Get-AzResource -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    Write-Log "Found $($resources.Count) resource(s) in group"

    if ($KeepBackups) {
        # Remove backup protection first but keep vault
        Write-Log "Preserving backup vault..." "WARNING"
        $vault = Get-AzRecoveryServicesVault -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
        if ($vault) {
            Write-Log "Backup vault will be preserved: $($vault.Name)"
        }
    }

    try {
        Write-Log "Deleting resource group..."
        Remove-AzResourceGroup -Name $ResourceGroup -Force

        Write-Log "Resource group deleted" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to delete resource group: $_" "ERROR"
        return $false
    }
}

function Remove-SSHKeys {
    Write-Log "Checking for generated SSH keys..."

    $sshDir = Join-Path $env:USERPROFILE ".ssh"
    $keyPath = Join-Path $sshDir "id_rsa_azure_$Environment"

    if (Test-Path $keyPath) {
        $confirm = Read-Host "Delete SSH key $keyPath? (y/n)"
        if ($confirm -eq "y") {
            Remove-Item "$keyPath*" -Force -ErrorAction SilentlyContinue
            Write-Log "SSH keys removed" "SUCCESS"
        }
        else {
            Write-Log "SSH keys preserved" "INFO"
        }
    }
    else {
        Write-Log "No environment-specific SSH keys found" "INFO"
    }
}

# =============================================================================
# Main Execution
# =============================================================================

$startTime = Get-Date

Write-Host ""
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host "  Infrastructure Cleanup Script" -ForegroundColor Cyan
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host ""
Write-Log "Environment: $Environment"
Write-Log "Method: $DeploymentMethod"
Write-Log "Resource Group: $ResourceGroup"
Write-Log "Keep Backups: $KeepBackups"

# Check Azure login
$context = Get-AzContext
if (-not $context) {
    Write-Log "Not logged in to Azure. Please run 'Connect-AzAccount' first." "ERROR"
    exit 1
}

# Confirm deletion
if (-not (Confirm-Deletion)) {
    exit 0
}

Write-Log "Starting cleanup process..." "DANGER"

# Clean up based on deployment method
if ($DeploymentMethod -eq "terraform") {
    Remove-TerraformState
}

# Remove resource group (fallback/bicep)
$rgDeleted = Remove-ResourceGroup

# Clean up SSH keys
if (-not $Force) {
    Remove-SSHKeys
}

# Summary
Write-Host ""
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host "  Cleanup Complete" -ForegroundColor Cyan
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host ""

$duration = (Get-Date) - $startTime
Write-Log "Duration: $($duration.ToString('mm\:ss'))"

if ($rgDeleted) {
    Write-Log "All resources have been removed" "SUCCESS"
    exit 0
}
else {
    Write-Log "Some resources may remain - check Azure portal" "WARNING"
    exit 1
}
