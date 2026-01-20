<#
.SYNOPSIS
    Applies security hardening to Azure VMs.

.DESCRIPTION
    This script applies security hardening configurations to Azure Linux VMs
    including firewall rules, SSH hardening, and system security settings.

.PARAMETER ResourceGroup
    The resource group containing the VMs.

.PARAMETER VMName
    The name of the VM to harden. If not specified, all VMs are hardened.

.EXAMPLE
    .\harden-security.ps1 -ResourceGroup "rg-infra-dev-uksouth-001"

.NOTES
    Author: Mohammad Othman
    Version: 1.0.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [string]$VMName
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

function Apply-SecurityHardening {
    param(
        [string]$ResourceGroup,
        [string]$VMName
    )

    Write-Log "Applying security hardening to VM: $VMName"

    $script = @'
#!/bin/bash
set -e

echo "=========================================="
echo "Security Hardening Script"
echo "=========================================="

# Update system
echo "[1/8] Updating system packages..."
sudo apt-get update -y
sudo apt-get upgrade -y

# Install security tools
echo "[2/8] Installing security tools..."
sudo apt-get install -y fail2ban ufw unattended-upgrades apt-listchanges

# Configure UFW firewall
echo "[3/8] Configuring UFW firewall..."
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow http
sudo ufw allow https
sudo ufw --force enable

# Configure fail2ban
echo "[4/8] Configuring fail2ban..."
cat << 'EOF' | sudo tee /etc/fail2ban/jail.local
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5

[sshd]
enabled = true
port = ssh
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 7200
EOF

sudo systemctl enable fail2ban
sudo systemctl restart fail2ban

# SSH hardening
echo "[5/8] Hardening SSH configuration..."
cat << 'EOF' | sudo tee /etc/ssh/sshd_config.d/hardening.conf
PermitRootLogin no
PasswordAuthentication no
Protocol 2
MaxAuthTries 3
ClientAliveInterval 300
ClientAliveCountMax 2
PermitEmptyPasswords no
X11Forwarding no
LogLevel VERBOSE
EOF

sudo systemctl restart sshd

# Kernel hardening
echo "[6/8] Applying kernel hardening..."
cat << 'EOF' | sudo tee /etc/sysctl.d/99-security.conf
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_max_syn_backlog = 2048
net.ipv4.conf.all.log_martians = 1
kernel.randomize_va_space = 2
EOF

sudo sysctl -p /etc/sysctl.d/99-security.conf

# Configure automatic updates
echo "[7/8] Configuring automatic security updates..."
cat << 'EOF' | sudo tee /etc/apt/apt.conf.d/20auto-upgrades
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF

# Set file permissions
echo "[8/8] Setting secure file permissions..."
sudo chmod 700 /root
sudo chmod 600 /etc/ssh/sshd_config
sudo chmod 644 /etc/passwd
sudo chmod 640 /etc/shadow

echo "=========================================="
echo "Security hardening complete!"
echo "=========================================="

# Summary
echo ""
echo "Applied configurations:"
echo "  - UFW firewall enabled (SSH, HTTP, HTTPS allowed)"
echo "  - Fail2ban configured for SSH protection"
echo "  - SSH hardened (no root login, key-only auth)"
echo "  - Kernel security parameters applied"
echo "  - Automatic security updates enabled"
echo ""
'@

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
            Write-Log "Security hardening applied successfully to $VMName" "SUCCESS"
            return $true
        }
        else {
            Write-Log "Security hardening may have issues on $VMName" "WARNING"
            return $false
        }
    }
    catch {
        Write-Log "Failed to apply security hardening to $VMName : $_" "ERROR"
        return $false
    }
}

# =============================================================================
# Main Execution
# =============================================================================

Write-Log "========================================"
Write-Log "Security Hardening Script"
Write-Log "========================================"
Write-Log "Resource Group: $ResourceGroup"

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

    if (Apply-SecurityHardening -ResourceGroup $ResourceGroup -VMName $vm.Name) {
        $successCount++
    }
    else {
        $failCount++
    }
}

# Summary
Write-Log "========================================"
Write-Log "Hardening Complete"
Write-Log "========================================"
Write-Log "Successful: $successCount"
Write-Log "Failed: $failCount"

exit $(if ($failCount -gt 0) { 1 } else { 0 })
