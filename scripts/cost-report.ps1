<#
.SYNOPSIS
    Generates cost analysis report for Azure infrastructure.

.DESCRIPTION
    This script generates cost reports including:
    - Current month spending
    - Cost breakdown by resource type
    - Cost optimization recommendations
    - Budget alerts status

.PARAMETER ResourceGroup
    The resource group to analyze (optional, analyzes subscription if not specified).

.PARAMETER Days
    Number of days to analyze (default: 30).

.EXAMPLE
    .\cost-report.ps1 -ResourceGroup "rg-infra-dev-uksouth-001"

.EXAMPLE
    .\cost-report.ps1 -Days 7

.NOTES
    Author: Mohammad Othman
    Version: 1.0.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [int]$Days = 30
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
        "HEADER" { "Cyan" }
        default { "White" }
    }
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Get-ResourceCosts {
    param(
        [string]$ResourceGroup,
        [datetime]$StartDate,
        [datetime]$EndDate
    )

    Write-Log "Analyzing resource costs..."

    # Get resources in the group
    if ($ResourceGroup) {
        $resources = Get-AzResource -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    }
    else {
        $resources = Get-AzResource -ErrorAction SilentlyContinue
    }

    if (-not $resources) {
        Write-Log "No resources found" "WARNING"
        return @()
    }

    # Group by type and estimate costs
    $costByType = $resources | Group-Object -Property ResourceType | ForEach-Object {
        [PSCustomObject]@{
            ResourceType = $_.Name
            Count = $_.Count
            Resources = $_.Group.Name -join ", "
        }
    }

    return $costByType
}

function Get-VMCostEstimate {
    param([string]$ResourceGroup)

    $vms = Get-AzVM -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    $estimates = @()

    # Approximate hourly rates (GBP, UK South)
    $priceMap = @{
        "Standard_B2s" = 0.03
        "Standard_B2ms" = 0.06
        "Standard_D2s_v3" = 0.08
        "Standard_D2as_v4" = 0.07
        "Standard_D4s_v3" = 0.16
    }

    foreach ($vm in $vms) {
        $hourlyRate = $priceMap[$vm.HardwareProfile.VmSize]
        if (-not $hourlyRate) { $hourlyRate = 0.10 } # Default estimate

        $monthlyEstimate = $hourlyRate * 24 * 30

        $estimates += [PSCustomObject]@{
            Name = $vm.Name
            Size = $vm.HardwareProfile.VmSize
            HourlyRate = $hourlyRate
            MonthlyEstimate = [math]::Round($monthlyEstimate, 2)
        }
    }

    return $estimates
}

function Show-CostOptimizations {
    param([string]$ResourceGroup)

    Write-Host ""
    Write-Host "Cost Optimization Recommendations" -ForegroundColor Cyan
    Write-Host "-" * 60

    $recommendations = @()

    # Check for oversized VMs
    $vms = Get-AzVM -ResourceGroupName $ResourceGroup -Status -ErrorAction SilentlyContinue

    foreach ($vm in $vms) {
        $powerState = ($vm.Statuses | Where-Object { $_.Code -like "PowerState/*" }).DisplayStatus

        if ($powerState -ne "VM running") {
            $recommendations += "  [!] VM '$($vm.Name)' is not running. Consider deallocating if not needed."
        }

        if ($vm.HardwareProfile.VmSize -like "*D4*" -or $vm.HardwareProfile.VmSize -like "*D8*") {
            $recommendations += "  [!] VM '$($vm.Name)' uses a large size ($($vm.HardwareProfile.VmSize)). Review if right-sized."
        }
    }

    # Check for unattached disks
    $disks = Get-AzDisk -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue |
        Where-Object { $_.ManagedBy -eq $null }

    if ($disks) {
        $recommendations += "  [!] Found $($disks.Count) unattached disk(s). Consider deleting if not needed."
    }

    # Check storage redundancy
    $storage = Get-AzStorageAccount -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue

    foreach ($sa in $storage) {
        if ($sa.Sku.Name -like "*GRS*" -or $sa.Sku.Name -like "*RAGRS*") {
            $recommendations += "  [!] Storage '$($sa.StorageAccountName)' uses geo-redundant storage. Use LRS in dev to save costs."
        }
    }

    if ($recommendations.Count -eq 0) {
        Write-Host "  No immediate optimizations found." -ForegroundColor Green
    }
    else {
        foreach ($rec in $recommendations) {
            Write-Host $rec -ForegroundColor Yellow
        }
    }

    Write-Host ""
    Write-Host "General Recommendations:" -ForegroundColor Cyan
    Write-Host "  - Use Reserved Instances for 1-year commitment (up to 40% savings)"
    Write-Host "  - Enable auto-shutdown for dev VMs"
    Write-Host "  - Use Azure Hybrid Benefit for Windows licenses"
    Write-Host "  - Implement storage lifecycle policies"
    Write-Host "  - Review and remove unused resources monthly"
}

# =============================================================================
# Main Execution
# =============================================================================

Write-Host ""
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host "  Azure Cost Analysis Report" -ForegroundColor Cyan
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host ""

$startDate = (Get-Date).AddDays(-$Days)
$endDate = Get-Date

Write-Log "Analysis Period: $($startDate.ToString('yyyy-MM-dd')) to $($endDate.ToString('yyyy-MM-dd'))"
if ($ResourceGroup) {
    Write-Log "Resource Group: $ResourceGroup"
}
else {
    Write-Log "Scope: Entire Subscription"
}

# Check Azure login
$context = Get-AzContext
if (-not $context) {
    Write-Log "Not logged in to Azure. Please run 'Connect-AzAccount' first." "ERROR"
    exit 1
}

Write-Log "Subscription: $($context.Subscription.Name)"

# Resource inventory
Write-Host ""
Write-Host "Resource Inventory" -ForegroundColor Cyan
Write-Host "-" * 60

$costByType = Get-ResourceCosts -ResourceGroup $ResourceGroup -StartDate $startDate -EndDate $endDate

if ($costByType) {
    $costByType | Format-Table -Property ResourceType, Count -AutoSize
}

# VM Cost Estimates
if ($ResourceGroup) {
    Write-Host ""
    Write-Host "VM Cost Estimates (Monthly)" -ForegroundColor Cyan
    Write-Host "-" * 60

    $vmEstimates = Get-VMCostEstimate -ResourceGroup $ResourceGroup

    if ($vmEstimates) {
        $vmEstimates | Format-Table -Property Name, Size, @{N='Hourly (GBP)';E={$_.HourlyRate}}, @{N='Monthly (GBP)';E={$_.MonthlyEstimate}} -AutoSize

        $totalMonthly = ($vmEstimates | Measure-Object -Property MonthlyEstimate -Sum).Sum
        Write-Host "  Total Estimated VM Cost: GBP $([math]::Round($totalMonthly, 2))/month" -ForegroundColor Yellow
    }
}

# Cost optimizations
if ($ResourceGroup) {
    Show-CostOptimizations -ResourceGroup $ResourceGroup
}

# Summary
Write-Host ""
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host "  Report Complete" -ForegroundColor Cyan
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host ""
Write-Log "For detailed cost analysis, use Azure Cost Management in the portal."

exit 0
