[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Run this script from an elevated PowerShell window.'
    }
}

function Remove-RegistryValueIfPresent {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name
    )

    if (Test-Path -LiteralPath $Path) {
        $item = Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
        if ($null -ne $item) {
            Remove-ItemProperty -Path $Path -Name $Name -ErrorAction Stop
        }
    }
}

function Set-RegistryDword {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][int]$Value
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }

    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType DWord -Force | Out-Null
}

Assert-Admin

$currentScheme = (powercfg /getactivescheme) -replace '.*GUID:\s*([0-9a-fA-F-]+).*', '$1'
if (-not $currentScheme -or $currentScheme -notmatch '^[0-9a-fA-F-]{36}$') {
    throw 'Failed to resolve the active power scheme GUID.'
}

# Restore the observed current power-button behavior on this machine.
powercfg /setacvalueindex $currentScheme SUB_BUTTONS PBUTTONACTION 3 | Out-Null
powercfg /setdcvalueindex $currentScheme SUB_BUTTONS PBUTTONACTION 3 | Out-Null
powercfg /setacvalueindex $currentScheme SUB_BUTTONS SHUTDOWN 0 | Out-Null
powercfg /setdcvalueindex $currentScheme SUB_BUTTONS SHUTDOWN 0 | Out-Null
powercfg /S $currentScheme | Out-Null

# Restore the current registry state observed before any new change:
# PowerButtonBugcheck absent, AutoReboot=1, CrashDumpEnabled=0.
Remove-RegistryValueIfPresent -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'PowerButtonBugcheck'
Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -Name 'AutoReboot' -Value 1
Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -Name 'CrashDumpEnabled' -Value 0

$summary = [pscustomobject]@{
    ActiveSchemeGuid    = $currentScheme
    ShortPressAction    = 'Shut down'
    ForcedShortShutdown = 'Disabled'
    PowerButtonBugcheck = 'Absent'
    AutoReboot          = 1
    CrashDumpEnabled    = 0
}

$summary | Format-List
