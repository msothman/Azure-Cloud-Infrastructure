<#
.SYNOPSIS
    Triggers on-demand backup for Azure resources.

.DESCRIPTION
    This script triggers immediate backup for:
    - Virtual Machines
    - SQL Databases
    - Storage Account data

.PARAMETER ResourceGroup
    The resource group containing the resources.

.PARAMETER VMName
    The name of the VM to backup (optional).

.PARAMETER All
    Backup all protected resources.

.EXAMPLE
    .\backup-now.ps1 -ResourceGroup "rg-infra-dev-uksouth-001" -All

.EXAMPLE
    .\backup-now.ps1 -ResourceGroup "rg-infra-dev-uksouth-001" -VMName "vm-app-dev-uksouth-001"

.NOTES
    Author: Mohammad Othman
    Version: 1.0.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [string]$VMName,

    [Parameter(Mandatory = $false)]
    [switch]$All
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

function Get-RecoveryVault {
    param([string]$ResourceGroup)

    $vault = Get-AzRecoveryServicesVault -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue | Select-Object -First 1
    return $vault
}

function Start-VMBackup {
    param(
        [string]$VaultId,
        [string]$VMName,
        [string]$ResourceGroup
    )

    Write-Log "Starting backup for VM: $VMName"

    try {
        # Get the backup item
        $backupItem = Get-AzRecoveryServicesBackupItem `
            -VaultId $VaultId `
            -BackupManagementType "AzureVM" `
            -WorkloadType "AzureVM" |
            Where-Object { $_.Name -like "*$VMName*" }

        if (-not $backupItem) {
            Write-Log "VM '$VMName' is not protected. Enable backup first." "WARNING"
            return $false
        }

        # Trigger backup
        $job = Backup-AzRecoveryServicesBackupItem `
            -VaultId $VaultId `
            -Item $backupItem

        Write-Log "Backup job started for $VMName" "SUCCESS"
        Write-Log "  Job ID: $($job.JobId)"
        Write-Log "  Status: $($job.Status)"

        return $true
    }
    catch {
        Write-Log "Failed to start backup for $VMName : $_" "ERROR"
        return $false
    }
}

function Get-BackupStatus {
    param([string]$VaultId)

    Write-Log "Retrieving backup status..."

    try {
        $items = Get-AzRecoveryServicesBackupItem `
            -VaultId $VaultId `
            -BackupManagementType "AzureVM" `
            -WorkloadType "AzureVM"

        if (-not $items) {
            Write-Log "No protected items found" "WARNING"
            return
        }

        Write-Host ""
        Write-Host "Protected Items" -ForegroundColor Cyan
        Write-Host "-" * 80

        foreach ($item in $items) {
            Write-Host ""
            Write-Host "VM: $($item.Name)" -ForegroundColor Yellow
            Write-Host "  Protection Status: $($item.ProtectionStatus)"
            Write-Host "  Protection State: $($item.ProtectionState)"
            Write-Host "  Last Backup: $($item.LastBackupTime)"
            Write-Host "  Last Backup Status: $($item.LastBackupStatus)"
        }
        Write-Host ""
    }
    catch {
        Write-Log "Failed to retrieve backup status: $_" "ERROR"
    }
}

# =============================================================================
# Main Execution
# =============================================================================

Write-Log "========================================"
Write-Log "On-Demand Backup Script"
Write-Log "========================================"
Write-Log "Resource Group: $ResourceGroup"

# Check Azure login
$context = Get-AzContext
if (-not $context) {
    Write-Log "Not logged in to Azure. Please run 'Connect-AzAccount' first." "ERROR"
    exit 1
}

# Get Recovery Services Vault
$vault = Get-RecoveryVault -ResourceGroup $ResourceGroup
if (-not $vault) {
    Write-Log "No Recovery Services Vault found in $ResourceGroup" "ERROR"
    exit 1
}

Write-Log "Using vault: $($vault.Name)" "SUCCESS"
Set-AzRecoveryServicesVaultContext -Vault $vault

# Show current backup status
Get-BackupStatus -VaultId $vault.ID

# Trigger backups
$successCount = 0
$failCount = 0

if ($All) {
    Write-Log "Triggering backup for all protected VMs..."

    $items = Get-AzRecoveryServicesBackupItem `
        -VaultId $vault.ID `
        -BackupManagementType "AzureVM" `
        -WorkloadType "AzureVM"

    foreach ($item in $items) {
        $vmName = $item.Name.Split(';')[-1]
        if (Start-VMBackup -VaultId $vault.ID -VMName $vmName -ResourceGroup $ResourceGroup) {
            $successCount++
        }
        else {
            $failCount++
        }
    }
}
elseif ($VMName) {
    if (Start-VMBackup -VaultId $vault.ID -VMName $VMName -ResourceGroup $ResourceGroup) {
        $successCount++
    }
    else {
        $failCount++
    }
}
else {
    Write-Log "No action specified. Use -All or -VMName to trigger backups." "INFO"
    exit 0
}

# Summary
Write-Log "========================================"
Write-Log "Backup Summary"
Write-Log "========================================"
Write-Log "Successful: $successCount"
Write-Log "Failed: $failCount"

exit $(if ($failCount -gt 0) { 1 } else { 0 })
