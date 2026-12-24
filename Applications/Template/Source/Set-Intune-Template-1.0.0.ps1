<#
.SUMMARY
    Set Intune Template - Bootstrap

.DESCRIPTION
    Creates required JBC folders, stages assets, installs softwware and writes a registry
    detection marker for Intune Win32 app detection. Detects amd64 and arm64

.NOTES
    Date: 9.22.2026
    Author: Steve Molzahn
    Version: 1.0.0

    Requires: Run as Administrator / SYSTEM

    ChangeLog:


#>

# ------------------------------------------------------------
# 1. SCRIPT METADATA
# ------------------------------------------------------------
$Version               = '1.0.0' #<------ Edit Version
$ScriptName            = 'Set-Intune-Template' #<------ Edit Name
$DetectionValueName    = 'Set-Intune-Template' #<------ Edit Name
$DetectionValueData    = 'Installed'
$ErrorActionPreference = 'Stop'

# Paths
$CompanyRootKey        = 'HKLM:\SYSTEM\JBC\Intune'
$AppsKey               = 'HKLM:\SYSTEM\JBC\Intune\Apps'
$InstallSourceDir      = Join-Path -Path $PSScriptRoot -ChildPath 'GlobalProtect' #<----- Edit Package Directory Name
$InstallDestDir        = 'C:\ProgramData\JBC\Deploy\GlobalProtect' #<----- Edit Path to local Install Source
$LogPath               = "$env:ProgramData\Microsoft\IntuneManagementExtension\Logs\$ScriptName-$Version.log"
$LogDir                = Split-Path -Path $LogPath -Parent

#Installer files (Optional)
$InstallerName         = '<SoftwareName>.msi' #<----- Edit installer name
$InstallerPath         = Join-Path $InstallDestDir $InstallerName
$arguments             = '--server --mode unattended'  #<----- Edit EXE Installer Argument for Silent Installation
$arguments             = "/i `"$($InstallString)`" /quiet /norestart" #<----- Edit MSI Installer Argument for Silent 

# Required folders
$Directories = @(
    'C:\ProgramData\JBC',
    'C:\ProgramData\JBC\Deploy',
    'C:\ProgramData\JBC\Deploy\<SoftwareName>',  #<----- Add/Edit Package Source Directory Name
    'C:\ProgramData\JBC\Logs'
)

# ------------------------------------------------------------
# 2. OPERATING SYSTEM ARCHITECTURE
# ------------------------------------------------------------
if ($env:PROCESSOR_ARCHITEW6432 -eq "ARM64" -or $env:PROCESSOR_ARCHITECTURE -eq "ARM64") {
    $Environment = "arm64"
}
else {
    $Environment = "amd64"
}

Write-Output "Environment: $Environment"

# ------------------------------------------------------------
# 3. FUNCTIONS
# ------------------------------------------------------------
function Write-Log {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Message,

        [Parameter()]
        [ValidateSet("INFO", "SUCCESS", "WARNING", "ERROR")]
        [string]$Level = "INFO"
    )

    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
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
# 4. STARTUP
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

    # Create required folders
    Write-Log "Creating required folder structure"
    foreach ($Directory in $Directories) {
        Ensure-Directory -Path $Directory
    }

# ------------------------------------------------------------
# Staging Installation Files
# ------------------------------------------------------------
    # Copy installer files
    Copy-Item -Path (Join-Path -Path $InstallSourceDir -ChildPath '*') -Destination $InstallDestDir -Recurse -Force
    Write-Log "Installer files copied to $InstallDestDir"

    Write-Log "Installer located at: $InstallDestDir"
    
    <#
# ------------------------------------------------------------
# Installation - MSI
# ------------------------------------------------------------
    # Install strings
    $InstallString = Join-Path $InstallDestDir "$InstallerName"

    Write-Log "Launching installer with arguments: $arguments"
    
    $process = Start-Process -FilePath "msiexec.exe" `
                             -ArgumentList $arguments `
                             -Wait `
                             -PassThru `
                             -WindowStyle Hidden

    Write-Log "$InstallerName installed successfully."
    #>


    # -- #
    # OR #
    # -- #


# ------------------------------------------------------------
# Installation - EXE
# ------------------------------------------------------------
    # Install strings
    $InstallString = Join-Path $InstallDestDir "$InstallerName"

    Write-Log "Launching installer with arguments: $arguments"

    Start-Process -FilePath "$InstallerPath" -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden
    Start-Sleep -Seconds 5

    # Check for successful installation
    $Paths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $Found = Get-ItemProperty $Paths -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -eq $AppName }

    if ($Found) {
        Write-Log "$InstallerName installed successfully."
        exit 0
    }

    Write-Log "Not Installed"
    Write-Log "$InstallerName install was unsuccessful."
    exit 1
    #>
    
# ------------------------------------------------------------
# DETECTION and VALIDATION MARKERS
# ------------------------------------------------------------
    # Write Intune detection marker
    Ensure-RegistryKey -Path $CompanyRootKey
    Ensure-RegistryKey -Path $AppsKey
    Set-RegistryStringValue -Path $AppsKey -Name $DetectionValueName -Value $DetectionValueData

    # Validate detection marker
    $ReadBack = Get-ItemPropertyValue -Path $AppsKey -Name $DetectionValueName -ErrorAction Stop
    if ($ReadBack -ne $DetectionValueData) {
        throw "Detection marker validation failed. Expected '$DetectionValueData', found '$ReadBack'"
    }

    Write-Log "$ScriptName completed successfully"
    exit 0
}
catch {
    Write-Log "Process failed: $($_.Process.Exitcode)" 'ERROR'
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
