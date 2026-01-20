<#
.SYNOPSIS
    Installs software on Azure VMs using Run Command.

.DESCRIPTION
    This script installs required software packages on Azure Linux VMs
    using the Azure Run Command extension.

.PARAMETER ResourceGroup
    The resource group containing the VMs.

.PARAMETER VMName
    The name of the VM to configure. If not specified, all VMs are configured.

.PARAMETER Packages
    Array of packages to install.

.EXAMPLE
    .\install-software.ps1 -ResourceGroup "rg-infra-dev-uksouth-001" -Packages @("docker.io", "docker-compose")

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
    [string[]]$Packages = @("nginx", "htop", "curl", "jq")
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

function Install-PackagesOnVM {
    param(
        [string]$ResourceGroup,
        [string]$VMName,
        [string[]]$Packages
    )

    Write-Log "Installing packages on VM: $VMName"

    $packageList = $Packages -join " "

    $script = @"
#!/bin/bash
set -e

echo "Updating package lists..."
sudo apt-get update -y

echo "Installing packages: $packageList"
sudo apt-get install -y $packageList

echo "Packages installed successfully!"

# Verify installations
echo "Verifying installations..."
for pkg in $packageList; do
    if dpkg -l | grep -q "^\s*ii\s*\$pkg"; then
        echo "  [OK] \$pkg is installed"
    else
        echo "  [WARN] \$pkg may not be installed correctly"
    fi
done

echo "Installation complete!"
"@

    try {
        $result = Invoke-AzVMRunCommand `
            -ResourceGroupName $ResourceGroup `
            -VMName $VMName `
            -CommandId "RunShellScript" `
            -ScriptString $script

        if ($result.Value[0].Message) {
            Write-Log $result.Value[0].Message
        }

        if ($result.Status -eq "Succeeded") {
            Write-Log "Packages installed successfully on $VMName" "SUCCESS"
            return $true
        }
        else {
            Write-Log "Package installation may have issues on $VMName" "WARNING"
            return $false
        }
    }
    catch {
        Write-Log "Failed to install packages on $VMName : $_" "ERROR"
        return $false
    }
}

# =============================================================================
# Main Execution
# =============================================================================

Write-Log "========================================"
Write-Log "Software Installation Script"
Write-Log "========================================"
Write-Log "Resource Group: $ResourceGroup"
Write-Log "Packages: $($Packages -join ', ')"

# Check Azure login
$context = Get-AzContext
if (-not $context) {
    Write-Log "Not logged in to Azure. Please run 'Connect-AzAccount' first." "ERROR"
    exit 1
}

# Get VMs
if ($VMName) {
    $vms = @(Get-AzVM -ResourceGroupName $ResourceGroup -Name $VMName -ErrorAction SilentlyContinue)
}
else {
    $vms = Get-AzVM -ResourceGroupName $ResourceGroup -ErrorAction SilentlyContinue
}

if (-not $vms -or $vms.Count -eq 0) {
    Write-Log "No VMs found" "WARNING"
    exit 0
}

Write-Log "Found $($vms.Count) VM(s)"

# Process each VM
$successCount = 0
$failCount = 0

foreach ($vm in $vms) {
    Write-Log "----------------------------------------"

    # Check if Linux VM
    if ($vm.StorageProfile.OsDisk.OsType -ne "Linux") {
        Write-Log "Skipping Windows VM: $($vm.Name)" "WARNING"
        continue
    }

    if (Install-PackagesOnVM -ResourceGroup $ResourceGroup -VMName $vm.Name -Packages $Packages) {
        $successCount++
    }
    else {
        $failCount++
    }
}

# Summary
Write-Log "========================================"
Write-Log "Installation Complete"
Write-Log "========================================"
Write-Log "Successful: $successCount"
Write-Log "Failed: $failCount"

exit $(if ($failCount -gt 0) { 1 } else { 0 })
