<#
.SYNOPSIS
    Scales Azure infrastructure resources.

.DESCRIPTION
    This script allows manual scaling of VM Scale Sets including:
    - Adjusting instance count
    - Changing VM SKU
    - Updating auto-scale settings

.PARAMETER ResourceGroup
    The resource group containing the resources.

.PARAMETER VMSSName
    The name of the VM Scale Set to scale.

.PARAMETER InstanceCount
    The desired instance count.

.PARAMETER VMSize
    The new VM size/SKU.

.EXAMPLE
    .\scale-resources.ps1 -ResourceGroup "rg-infra-dev-uksouth-001" -VMSSName "vmss-web-dev-uksouth" -InstanceCount 5

.NOTES
    Author: Mohammad Othman
    Version: 1.0.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [string]$VMSSName,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 100)]
    [int]$InstanceCount,

    [Parameter(Mandatory = $false)]
    [ValidateSet("Standard_B2s", "Standard_B2ms", "Standard_D2s_v3", "Standard_D4s_v3", "Standard_D2as_v4")]
    [string]$VMSize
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

function Get-VMSSInfo {
    param([string]$ResourceGroup, [string]$VMSSName)

    $vmss = Get-AzVmss -ResourceGroupName $ResourceGroup -VMScaleSetName $VMSSName -ErrorAction SilentlyContinue
    return $vmss
}

function Set-VMSSInstanceCount {
    param(
        [string]$ResourceGroup,
        [string]$VMSSName,
        [int]$Count
    )

    Write-Log "Scaling VMSS '$VMSSName' to $Count instances..."

    try {
        $vmss = Get-AzVmss -ResourceGroupName $ResourceGroup -VMScaleSetName $VMSSName
        $vmss.Sku.Capacity = $Count
        Update-AzVmss -ResourceGroupName $ResourceGroup -Name $VMSSName -VirtualMachineScaleSet $vmss

        Write-Log "Successfully scaled to $Count instances" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to scale VMSS: $_" "ERROR"
        return $false
    }
}

function Set-VMSSSize {
    param(
        [string]$ResourceGroup,
        [string]$VMSSName,
        [string]$NewSize
    )

    Write-Log "Changing VMSS '$VMSSName' size to $NewSize..."
    Write-Log "NOTE: This requires VM instances to be reimaged" "WARNING"

    try {
        $vmss = Get-AzVmss -ResourceGroupName $ResourceGroup -VMScaleSetName $VMSSName
        $vmss.Sku.Name = $NewSize
        Update-AzVmss -ResourceGroupName $ResourceGroup -Name $VMSSName -VirtualMachineScaleSet $vmss

        Write-Log "Successfully changed VM size to $NewSize" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to change VM size: $_" "ERROR"
        return $false
    }
}

function Show-VMSSStatus {
    param([string]$ResourceGroup)

    Write-Log "Retrieving VMSS status..."

    $vmssList = Get-AzVmss -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue

    if (-not $vmssList) {
        Write-Log "No VM Scale Sets found in $ResourceGroup" "WARNING"
        return
    }

    Write-Host ""
    Write-Host "VM Scale Sets in $ResourceGroup" -ForegroundColor Cyan
    Write-Host "-" * 80

    foreach ($vmss in $vmssList) {
        $instanceView = Get-AzVmss -ResourceGroupName $ResourceGroup -VMScaleSetName $vmss.Name -InstanceView

        Write-Host ""
        Write-Host "Name: $($vmss.Name)" -ForegroundColor Yellow
        Write-Host "  SKU: $($vmss.Sku.Name)"
        Write-Host "  Capacity: $($vmss.Sku.Capacity)"
        Write-Host "  Provisioning State: $($vmss.ProvisioningState)"

        if ($instanceView.Statuses) {
            foreach ($status in $instanceView.Statuses) {
                Write-Host "  Status: $($status.DisplayStatus)"
            }
        }
    }
    Write-Host ""
}

# =============================================================================
# Main Execution
# =============================================================================

Write-Log "========================================"
Write-Log "Resource Scaling Script"
Write-Log "========================================"
Write-Log "Resource Group: $ResourceGroup"

# Check Azure login
$context = Get-AzContext
if (-not $context) {
    Write-Log "Not logged in to Azure. Please run 'Connect-AzAccount' first." "ERROR"
    exit 1
}

# Show current status
Show-VMSSStatus -ResourceGroup $ResourceGroup

# If no specific action requested, just show status and exit
if (-not $VMSSName -and -not $InstanceCount -and -not $VMSize) {
    Write-Log "No scaling action specified. Use -VMSSName with -InstanceCount or -VMSize to scale." "INFO"
    exit 0
}

# Validate VMSS name
if (-not $VMSSName) {
    Write-Log "VMSS name is required for scaling operations" "ERROR"
    exit 1
}

# Verify VMSS exists
$vmss = Get-VMSSInfo -ResourceGroup $ResourceGroup -VMSSName $VMSSName
if (-not $vmss) {
    Write-Log "VMSS '$VMSSName' not found in $ResourceGroup" "ERROR"
    exit 1
}

Write-Log "Current state:"
Write-Log "  SKU: $($vmss.Sku.Name)"
Write-Log "  Capacity: $($vmss.Sku.Capacity)"

$success = $true

# Scale instance count
if ($InstanceCount -gt 0) {
    if (-not (Set-VMSSInstanceCount -ResourceGroup $ResourceGroup -VMSSName $VMSSName -Count $InstanceCount)) {
        $success = $false
    }
}

# Change VM size
if ($VMSize) {
    if (-not (Set-VMSSSize -ResourceGroup $ResourceGroup -VMSSName $VMSSName -NewSize $VMSize)) {
        $success = $false
    }
}

# Show updated status
Write-Host ""
Show-VMSSStatus -ResourceGroup $ResourceGroup

if ($success) {
    Write-Log "Scaling operations completed successfully" "SUCCESS"
    exit 0
}
else {
    Write-Log "Some scaling operations failed" "ERROR"
    exit 1
}
