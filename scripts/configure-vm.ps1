<#
.SYNOPSIS
    Configures Azure VMs post-deployment.

.DESCRIPTION
    This script performs post-deployment configuration on Azure VMs including:
    - Installing Azure Monitor agent
    - Configuring diagnostic settings
    - Setting up backup
    - Applying tags

.PARAMETER ResourceGroup
    The resource group containing the VMs.

.PARAMETER Environment
    The deployment environment (dev, staging, prod).

.PARAMETER LogAnalyticsWorkspaceId
    The Log Analytics workspace ID for monitoring.

.PARAMETER LogAnalyticsWorkspaceKey
    The Log Analytics workspace key.

.EXAMPLE
    .\configure-vm.ps1 -ResourceGroup "rg-infra-dev-uksouth-001" -Environment "dev"

.NOTES
    Author: Mohammad Othman
    Version: 1.0.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $true)]
    [ValidateSet("dev", "staging", "prod")]
    [string]$Environment,

    [Parameter(Mandatory = $false)]
    [string]$LogAnalyticsWorkspaceId,

    [Parameter(Mandatory = $false)]
    [string]$LogAnalyticsWorkspaceKey
)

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
        default { "White" }
    }
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Test-AzureLogin {
    try {
        $context = Get-AzContext
        if (-not $context) {
            Write-Log "Not logged in to Azure. Please run 'az login' first." "ERROR"
            return $false
        }
        Write-Log "Logged in as: $($context.Account.Id)" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Error checking Azure login: $_" "ERROR"
        return $false
    }
}

function Install-AzureMonitorAgent {
    param(
        [string]$ResourceGroup,
        [string]$VMName,
        [string]$Location
    )

    Write-Log "Installing Azure Monitor Agent on VM: $VMName"

    try {
        # Check if extension already exists
        $extension = Get-AzVMExtension -ResourceGroupName $ResourceGroup -VMName $VMName -Name "AzureMonitorLinuxAgent" -ErrorAction SilentlyContinue

        if ($extension) {
            Write-Log "Azure Monitor Agent already installed on $VMName" "SUCCESS"
            return $true
        }

        # Install the extension
        Set-AzVMExtension `
            -ResourceGroupName $ResourceGroup `
            -VMName $VMName `
            -Name "AzureMonitorLinuxAgent" `
            -Publisher "Microsoft.Azure.Monitor" `
            -ExtensionType "AzureMonitorLinuxAgent" `
            -TypeHandlerVersion "1.0" `
            -Location $Location `
            -EnableAutomaticUpgrade $true

        Write-Log "Azure Monitor Agent installed successfully on $VMName" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to install Azure Monitor Agent on $VMName : $_" "ERROR"
        return $false
    }
}

function Enable-VMBackup {
    param(
        [string]$ResourceGroup,
        [string]$VMName,
        [string]$VaultName,
        [string]$PolicyName = "backup-policy-daily"
    )

    Write-Log "Enabling backup for VM: $VMName"

    try {
        # Get the vault
        $vault = Get-AzRecoveryServicesVault -ResourceGroupName $ResourceGroup -Name $VaultName -ErrorAction SilentlyContinue

        if (-not $vault) {
            Write-Log "Recovery Services Vault not found: $VaultName" "ERROR"
            return $false
        }

        Set-AzRecoveryServicesVaultContext -Vault $vault

        # Get the backup policy
        $policy = Get-AzRecoveryServicesBackupProtectionPolicy -Name $PolicyName -ErrorAction SilentlyContinue

        if (-not $policy) {
            Write-Log "Backup policy not found: $PolicyName" "WARNING"
            return $false
        }

        # Check if VM is already protected
        $backupItem = Get-AzRecoveryServicesBackupItem -BackupManagementType "AzureVM" -WorkloadType "AzureVM" -ErrorAction SilentlyContinue |
            Where-Object { $_.SourceResourceId -like "*/$VMName" }

        if ($backupItem) {
            Write-Log "Backup already enabled for $VMName" "SUCCESS"
            return $true
        }

        # Enable backup
        $vm = Get-AzVM -ResourceGroupName $ResourceGroup -Name $VMName
        Enable-AzRecoveryServicesBackupProtection -Policy $policy -Name $VMName -ResourceGroupName $ResourceGroup

        Write-Log "Backup enabled successfully for $VMName" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to enable backup for $VMName : $_" "ERROR"
        return $false
    }
}

function Update-VMTags {
    param(
        [string]$ResourceGroup,
        [string]$VMName,
        [hashtable]$Tags
    )

    Write-Log "Updating tags for VM: $VMName"

    try {
        $vm = Get-AzVM -ResourceGroupName $ResourceGroup -Name $VMName

        # Merge existing tags with new tags
        $existingTags = $vm.Tags
        if (-not $existingTags) {
            $existingTags = @{}
        }

        foreach ($key in $Tags.Keys) {
            $existingTags[$key] = $Tags[$key]
        }

        Update-AzVM -ResourceGroupName $ResourceGroup -VM $vm -Tag $existingTags

        Write-Log "Tags updated successfully for $VMName" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to update tags for $VMName : $_" "ERROR"
        return $false
    }
}

# =============================================================================
# Main Execution
# =============================================================================

Write-Log "========================================"
Write-Log "Azure VM Configuration Script"
Write-Log "========================================"
Write-Log "Resource Group: $ResourceGroup"
Write-Log "Environment: $Environment"

# Check Azure login
if (-not (Test-AzureLogin)) {
    exit 1
}

# Get all VMs in the resource group
Write-Log "Retrieving VMs in resource group..."
$vms = Get-AzVM -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue

if (-not $vms -or $vms.Count -eq 0) {
    Write-Log "No VMs found in resource group: $ResourceGroup" "WARNING"
    exit 0
}

Write-Log "Found $($vms.Count) VM(s)" "SUCCESS"

# Define common tags
$commonTags = @{
    "ConfiguredBy" = "PowerShell"
    "ConfiguredDate" = (Get-Date -Format "yyyy-MM-dd")
    "Environment" = $Environment
}

# Process each VM
$successCount = 0
$failCount = 0

foreach ($vm in $vms) {
    Write-Log "----------------------------------------"
    Write-Log "Processing VM: $($vm.Name)"

    $success = $true

    # Install Azure Monitor Agent
    if (-not (Install-AzureMonitorAgent -ResourceGroup $ResourceGroup -VMName $vm.Name -Location $vm.Location)) {
        $success = $false
    }

    # Update tags
    if (-not (Update-VMTags -ResourceGroup $ResourceGroup -VMName $vm.Name -Tags $commonTags)) {
        $success = $false
    }

    # Enable backup (look for vault in same resource group)
    $vaultName = "rsv-infra-$Environment-uksouth"
    $vault = Get-AzRecoveryServicesVault -ResourceGroupName $ResourceGroup -Name $vaultName -ErrorAction SilentlyContinue
    if ($vault) {
        if (-not (Enable-VMBackup -ResourceGroup $ResourceGroup -VMName $vm.Name -VaultName $vaultName)) {
            $success = $false
        }
    }
    else {
        Write-Log "Recovery Services Vault not found, skipping backup configuration" "WARNING"
    }

    if ($success) {
        $successCount++
    }
    else {
        $failCount++
    }
}

# Summary
Write-Log "========================================"
Write-Log "Configuration Complete"
Write-Log "========================================"
Write-Log "Successful: $successCount"
Write-Log "Failed: $failCount"

if ($failCount -gt 0) {
    Write-Log "Some configurations failed. Please review the logs." "WARNING"
    exit 1
}

Write-Log "All VMs configured successfully!" "SUCCESS"
exit 0
