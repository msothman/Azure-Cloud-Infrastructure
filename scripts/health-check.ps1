<#
.SYNOPSIS
    Performs health checks on Azure infrastructure.

.DESCRIPTION
    This script performs comprehensive health checks including:
    - VM and VMSS status
    - Load Balancer health
    - SQL Database connectivity
    - Storage Account accessibility
    - Monitoring and alerts status

.PARAMETER ResourceGroup
    The resource group to check.

.PARAMETER Detailed
    Show detailed status information.

.EXAMPLE
    .\health-check.ps1 -ResourceGroup "rg-infra-dev-uksouth-001"

.EXAMPLE
    .\health-check.ps1 -ResourceGroup "rg-infra-dev-uksouth-001" -Detailed

.NOTES
    Author: Mohammad Othman
    Version: 1.0.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [switch]$Detailed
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

function Write-CheckResult {
    param(
        [string]$Check,
        [bool]$Passed,
        [string]$Details = ""
    )

    $status = if ($Passed) { "[PASS]" } else { "[FAIL]" }
    $color = if ($Passed) { "Green" } else { "Red" }

    Write-Host "  $status $Check" -ForegroundColor $color
    if ($Details -and $Detailed) {
        Write-Host "        $Details" -ForegroundColor Gray
    }
}

function Test-VMHealth {
    param([string]$ResourceGroup)

    Write-Host ""
    Write-Host "Virtual Machines" -ForegroundColor Cyan
    Write-Host "-" * 40

    $vms = Get-AzVM -ResourceGroupName $ResourceGroup -Status -ErrorAction SilentlyContinue
    $allHealthy = $true

    if (-not $vms) {
        Write-Host "  No VMs found" -ForegroundColor Yellow
        return $true
    }

    foreach ($vm in $vms) {
        $powerState = ($vm.Statuses | Where-Object { $_.Code -like "PowerState/*" }).DisplayStatus
        $isRunning = $powerState -eq "VM running"

        Write-CheckResult -Check $vm.Name -Passed $isRunning -Details "Power State: $powerState"

        if (-not $isRunning) { $allHealthy = $false }
    }

    return $allHealthy
}

function Test-VMSSHealth {
    param([string]$ResourceGroup)

    Write-Host ""
    Write-Host "VM Scale Sets" -ForegroundColor Cyan
    Write-Host "-" * 40

    $vmssList = Get-AzVmss -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    $allHealthy = $true

    if (-not $vmssList) {
        Write-Host "  No VM Scale Sets found" -ForegroundColor Yellow
        return $true
    }

    foreach ($vmss in $vmssList) {
        $instanceView = Get-AzVmss -ResourceGroupName $ResourceGroup -VMScaleSetName $vmss.Name -InstanceView
        $isHealthy = $vmss.ProvisioningState -eq "Succeeded"

        $details = "Capacity: $($vmss.Sku.Capacity), Provisioning: $($vmss.ProvisioningState)"
        Write-CheckResult -Check $vmss.Name -Passed $isHealthy -Details $details

        if (-not $isHealthy) { $allHealthy = $false }
    }

    return $allHealthy
}

function Test-LoadBalancerHealth {
    param([string]$ResourceGroup)

    Write-Host ""
    Write-Host "Load Balancers" -ForegroundColor Cyan
    Write-Host "-" * 40

    $lbs = Get-AzLoadBalancer -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    $allHealthy = $true

    if (-not $lbs) {
        Write-Host "  No Load Balancers found" -ForegroundColor Yellow
        return $true
    }

    foreach ($lb in $lbs) {
        $isHealthy = $lb.ProvisioningState -eq "Succeeded"
        $backendCount = ($lb.BackendAddressPools | ForEach-Object { $_.BackendIpConfigurations.Count } | Measure-Object -Sum).Sum

        $details = "Backend instances: $backendCount, Provisioning: $($lb.ProvisioningState)"
        Write-CheckResult -Check $lb.Name -Passed $isHealthy -Details $details

        if (-not $isHealthy) { $allHealthy = $false }
    }

    return $allHealthy
}

function Test-SQLHealth {
    param([string]$ResourceGroup)

    Write-Host ""
    Write-Host "SQL Databases" -ForegroundColor Cyan
    Write-Host "-" * 40

    $servers = Get-AzSqlServer -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    $allHealthy = $true

    if (-not $servers) {
        Write-Host "  No SQL Servers found" -ForegroundColor Yellow
        return $true
    }

    foreach ($server in $servers) {
        $databases = Get-AzSqlDatabase -ResourceGroupName $ResourceGroup -ServerName $server.ServerName -ErrorAction SilentlyContinue |
            Where-Object { $_.DatabaseName -ne "master" }

        foreach ($db in $databases) {
            $isHealthy = $db.Status -eq "Online"
            $details = "Status: $($db.Status), SKU: $($db.CurrentServiceObjectiveName)"
            Write-CheckResult -Check "$($server.ServerName)/$($db.DatabaseName)" -Passed $isHealthy -Details $details

            if (-not $isHealthy) { $allHealthy = $false }
        }
    }

    return $allHealthy
}

function Test-StorageHealth {
    param([string]$ResourceGroup)

    Write-Host ""
    Write-Host "Storage Accounts" -ForegroundColor Cyan
    Write-Host "-" * 40

    $storageAccounts = Get-AzStorageAccount -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    $allHealthy = $true

    if (-not $storageAccounts) {
        Write-Host "  No Storage Accounts found" -ForegroundColor Yellow
        return $true
    }

    foreach ($sa in $storageAccounts) {
        $isHealthy = $sa.ProvisioningState -eq "Succeeded"
        $details = "Kind: $($sa.Kind), Replication: $($sa.Sku.Name)"
        Write-CheckResult -Check $sa.StorageAccountName -Passed $isHealthy -Details $details

        if (-not $isHealthy) { $allHealthy = $false }
    }

    return $allHealthy
}

function Test-MonitoringHealth {
    param([string]$ResourceGroup)

    Write-Host ""
    Write-Host "Monitoring" -ForegroundColor Cyan
    Write-Host "-" * 40

    # Log Analytics Workspace
    $workspaces = Get-AzOperationalInsightsWorkspace -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
    $allHealthy = $true

    if ($workspaces) {
        foreach ($ws in $workspaces) {
            $isHealthy = $ws.ProvisioningState -eq "Succeeded"
            Write-CheckResult -Check "Log Analytics: $($ws.Name)" -Passed $isHealthy -Details "Retention: $($ws.RetentionInDays) days"
            if (-not $isHealthy) { $allHealthy = $false }
        }
    }
    else {
        Write-Host "  No Log Analytics workspaces found" -ForegroundColor Yellow
    }

    # Recovery Services Vault
    $vaults = Get-AzRecoveryServicesVault -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue

    if ($vaults) {
        foreach ($vault in $vaults) {
            $isHealthy = $vault.Properties.ProvisioningState -eq "Succeeded"
            Write-CheckResult -Check "Backup Vault: $($vault.Name)" -Passed $isHealthy
            if (-not $isHealthy) { $allHealthy = $false }
        }
    }
    else {
        Write-Host "  No Recovery Services vaults found" -ForegroundColor Yellow
    }

    return $allHealthy
}

# =============================================================================
# Main Execution
# =============================================================================

$startTime = Get-Date

Write-Host ""
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host "  Infrastructure Health Check" -ForegroundColor Cyan
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host ""
Write-Log "Resource Group: $ResourceGroup"
Write-Log "Timestamp: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"

# Check Azure login
$context = Get-AzContext
if (-not $context) {
    Write-Log "Not logged in to Azure. Please run 'Connect-AzAccount' first." "ERROR"
    exit 1
}

# Run health checks
$results = @{
    "VMs" = Test-VMHealth -ResourceGroup $ResourceGroup
    "VMSS" = Test-VMSSHealth -ResourceGroup $ResourceGroup
    "Load Balancers" = Test-LoadBalancerHealth -ResourceGroup $ResourceGroup
    "SQL Databases" = Test-SQLHealth -ResourceGroup $ResourceGroup
    "Storage" = Test-StorageHealth -ResourceGroup $ResourceGroup
    "Monitoring" = Test-MonitoringHealth -ResourceGroup $ResourceGroup
}

# Summary
Write-Host ""
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host "  Health Check Summary" -ForegroundColor Cyan
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host ""

$passCount = ($results.Values | Where-Object { $_ -eq $true }).Count
$failCount = ($results.Values | Where-Object { $_ -eq $false }).Count
$totalChecks = $results.Count

foreach ($check in $results.Keys) {
    $status = if ($results[$check]) { "HEALTHY" } else { "UNHEALTHY" }
    $color = if ($results[$check]) { "Green" } else { "Red" }
    Write-Host "  $check : $status" -ForegroundColor $color
}

Write-Host ""
$duration = (Get-Date) - $startTime
Write-Log "Duration: $($duration.ToString('mm\:ss'))"
Write-Log "Results: $passCount passed, $failCount failed"

$overallHealth = $failCount -eq 0
if ($overallHealth) {
    Write-Log "Overall Status: HEALTHY" "SUCCESS"
    exit 0
}
else {
    Write-Log "Overall Status: UNHEALTHY" "ERROR"
    exit 1
}
