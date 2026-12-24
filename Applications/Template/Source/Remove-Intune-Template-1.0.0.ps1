<#
.SUMMARY
    Remove Intune Template - Bootstrap

.DESCRIPTION
    Creates required JBC folders, stages wallpaper assets, and writes a registry
    detection marker for Intune Win32 app detection.

.NOTES
    Date: 12.18.2026
    Author: Steve Molzahn
    Version: 1.0.0

    Requires: Run as Administrator / SYSTEM
#>

# ------------------------------------------------------------
# 1. SCRIPT METADATA
# ------------------------------------------------------------
$Version               = '1.0.0'
$ScriptName            = 'Remove-Intune-Template'
$DetectionValueName    = 'Set-Intune-Template'
$DetectionValueData    = 'Installed'
$ErrorActionPreference = 'Stop'

# Paths
$CompanyRootKey        = 'HKLM:\SYSTEM\JBC\Intune'
$AppsKey               = 'HKLM:\SYSTEM\JBC\Intune\Apps'
$LogPath               = "$env:ProgramData\Microsoft\IntuneManagementExtension\Logs\$ScriptName-$Version.log"
$LogDir                = Split-Path -Path $LogPath -Parent

# ------------------------------------------------------------
# 2. FUNCTIONS
# ------------------------------------------------------------
function Write-Log {
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('INFO','WARN','ERROR')]
        [string]$Level = 'INFO'
    )

    $Timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $Line = "[$Timestamp] [$Level] $Message"
    Write-Output $Line
}

function Ensure-Directory {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -Path $Path -ItemType Directory -Force | Out-Null
        Write-Log "Created directory: $Path"
    }
    else {
        Write-Log "Directory already exists: $Path"
    }
}

function Ensure-RegistryKey {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -Path $Path -Force | Out-Null
        Write-Log "Created registry key: $Path"
    }
    else {
        Write-Log "Registry key already exists: $Path"
    }
}

function Set-RegistryStringValue {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [string]$Value
    )

    Ensure-RegistryKey -Path $Path
    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType String -Force | Out-Null
    Write-Log "Set registry value: $Path -> $Name = $Value"
}

# ------------------------------------------------------------
# 3. STARTUP
# ------------------------------------------------------------
Ensure-Directory -Path $LogDir

$TranscriptStarted = $false
try {
    Start-Transcript -Path $LogPath -Append | Out-Null
    $TranscriptStarted = $true
}
catch {
    Write-Output "WARNING: Failed to start transcript at $LogPath. Error: $($_.Exception.Message)"
}

try {
    Write-Log "Starting $ScriptName version $Version"
    Write-Log "Running as user: $([System.Security.Principal.WindowsIdentity]::GetCurrent().Name)"
    Write-Log "PSScriptRoot: $PSScriptRoot"

# ------------------------------------------------------------
# UNINSTALLATION
# ------------------------------------------------------------


# ------------------------------------------------------------
# DETECTION and VALIDATION MARKERS
# ------------------------------------------------------------
    # Write Intune detection marker
    Ensure-RegistryKey -Path $CompanyRootKey
    Ensure-RegistryKey -Path $AppsKey
    Remove-ItemProperty -Path $AppsKey -Name $DetectionValueName -ErrorAction Stop

    Write-Log "$ScriptName completed successfully"
    exit 0
}
catch {
    Write-Log "Script failed: $($_.Exception.Message)" 'ERROR'
    Write-Log "StackTrace: $($_.ScriptStackTrace)" 'ERROR'
    exit 1
}
finally {
    if ($TranscriptStarted) {
        try {
            Stop-Transcript | Out-Null
        }
        catch {
            Write-Output "WARNING: Failed to stop transcript. Error: $($_.Exception.Message)"
        }
    }
}
