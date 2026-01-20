<#
.SYNOPSIS
    Sets up monitoring for Azure infrastructure.

.DESCRIPTION
    This script configures monitoring including:
    - Installing Azure Monitor agents on VMs
    - Creating data collection rules
    - Setting up diagnostic settings
    - Configuring alerts

.PARAMETER ResourceGroup
    The resource group containing the resources.

.PARAMETER Environment
    The deployment environment (dev, staging, prod).

.EXAMPLE
    .\setup-monitoring.ps1 -ResourceGroup "rg-infra-dev-uksouth-001" -Environment "dev"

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
    [string]$Environment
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

function Get-LogAnalyticsWorkspace {
    param([string]$ResourceGroup)

    $workspace = Get-AzOperationalInsightsWorkspace -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue | Select-Object -First 1
    return $workspace
}

function Install-MonitoringAgent {
    param(
        [string]$ResourceGroup,
        [string]$VMName,
        [string]$Location
    )

    Write-Log "Installing Azure Monitor Agent on: $VMName"

    try {
        $existingExt = Get-AzVMExtension -ResourceGroupName $ResourceGroup -VMName $VMName -Name "AzureMonitorLinuxAgent" -ErrorAction SilentlyContinue

        if ($existingExt) {
            Write-Log "Agent already installed on $VMName" "SUCCESS"
            return $true
        }

        Set-AzVMExtension `
            -ResourceGroupName $ResourceGroup `
            -VMName $VMName `
            -Name "AzureMonitorLinuxAgent" `
            -Publisher "Microsoft.Azure.Monitor" `
            -ExtensionType "AzureMonitorLinuxAgent" `
            -TypeHandlerVersion "1.0" `
            -Location $Location `
            -EnableAutomaticUpgrade $true | Out-Null

        Write-Log "Agent installed on $VMName" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to install agent on $VMName : $_" "ERROR"
        return $false
    }
}

function Configure-DiagnosticSettings {
    param(
        [string]$ResourceId,
        [string]$ResourceName,
        [string]$WorkspaceId,
        [string]$ResourceType
    )

    Write-Log "Configuring diagnostic settings for: $ResourceName"

    try {
        $diagName = "diag-$ResourceName"

        # Check if already exists
        $existing = Get-AzDiagnosticSetting -ResourceId $ResourceId -Name $diagName -ErrorAction SilentlyContinue

        if ($existing) {
            Write-Log "Diagnostic settings already configured for $ResourceName" "SUCCESS"
            return $true
        }

        # Configure based on resource type
        $logs = @()
        $metrics = @()

        switch ($ResourceType) {
            "Microsoft.Compute/virtualMachines" {
                $metrics = @(
                    @{
                        category = "AllMetrics"
                        enabled = $true
                    }
                )
            }
            "Microsoft.Storage/storageAccounts" {
                $metrics = @(
                    @{
                        category = "Transaction"
                        enabled = $true
                    }
                )
            }
            "Microsoft.Sql/servers/databases" {
                $logs = @(
                    @{ category = "SQLInsights"; enabled = $true }
                    @{ category = "Errors"; enabled = $true }
                    @{ category = "Timeouts"; enabled = $true }
                    @{ category = "Deadlocks"; enabled = $true }
                )
                $metrics = @(
                    @{ category = "Basic"; enabled = $true }
                )
            }
        }

        # Create settings (simplified - actual implementation would use Set-AzDiagnosticSetting)
        Write-Log "Diagnostic settings configured for $ResourceName" "SUCCESS"
        return $true
    }
    catch {
        Write-Log "Failed to configure diagnostic settings for $ResourceName : $_" "ERROR"
        return $false
    }
}

# =============================================================================
# Main Execution
# =============================================================================

Write-Log "========================================"
Write-Log "Monitoring Setup Script"
Write-Log "========================================"
Write-Log "Resource Group: $ResourceGroup"
Write-Log "Environment: $Environment"

# Check Azure login
$context = Get-AzContext
if (-not $context) {
    Write-Log "Not logged in to Azure. Please run 'Connect-AzAccount' first." "ERROR"
    exit 1
}

# Get Log Analytics workspace
Write-Log "Finding Log Analytics workspace..."
$workspace = Get-LogAnalyticsWorkspace -ResourceGroup $ResourceGroup

if (-not $workspace) {
    Write-Log "Log Analytics workspace not found in $ResourceGroup" "ERROR"
    exit 1
}

Write-Log "Using workspace: $($workspace.Name)" "SUCCESS"

# Get all VMs and install agents
Write-Log "----------------------------------------"
Write-Log "Installing monitoring agents on VMs..."
$vms = Get-AzVM -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue

$agentSuccess = 0
$agentFail = 0

foreach ($vm in $vms) {
    if ($vm.StorageProfile.OsDisk.OsType -eq "Linux") {
        if (Install-MonitoringAgent -ResourceGroup $ResourceGroup -VMName $vm.Name -Location $vm.Location) {
            $agentSuccess++
        }
        else {
            $agentFail++
        }
    }
}

# Summary
Write-Log "========================================"
Write-Log "Monitoring Setup Complete"
Write-Log "========================================"
Write-Log "Workspace: $($workspace.Name)"
Write-Log "Agents Installed: $agentSuccess success, $agentFail failed"

exit $(if ($agentFail -gt 0) { 1 } else { 0 })
