[CmdletBinding()]
param(
    [switch]$EnableKernelDump
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Run this script from an elevated PowerShell window.'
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

# Short press: graceful shutdown.
powercfg /setacvalueindex $currentScheme SUB_BUTTONS PBUTTONACTION 3 | Out-Null
powercfg /setdcvalueindex $currentScheme SUB_BUTTONS PBUTTONACTION 3 | Out-Null

# Keep the short-press path graceful instead of forced.
powercfg /setacvalueindex $currentScheme SUB_BUTTONS SHUTDOWN 0 | Out-Null
powercfg /setdcvalueindex $currentScheme SUB_BUTTONS SHUTDOWN 0 | Out-Null
powercfg /S $currentScheme | Out-Null

# Long hold: Windows power-button bugcheck path if the platform supports LPBH.
Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'PowerButtonBugcheck' -Value 1

# Reboot automatically after the bugcheck path completes.
Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -Name 'AutoReboot' -Value 1

if ($EnableKernelDump) {
    # Optional: keep a kernel dump for post-freeze analysis.
    Set-RegistryDword -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -Name 'CrashDumpEnabled' -Value 2
}

$summary = [pscustomobject]@{
    ActiveSchemeGuid         = $currentScheme
    ShortPressAction         = 'Shut down'
    ForcedShortShutdown      = 'Disabled'
    PowerButtonBugcheck      = 1
    AutoReboot               = 1
    CrashDumpEnabled         = if ($EnableKernelDump) { 2 } else { 'unchanged' }
    RestartRequired          = 'Yes, if PowerButtonBugcheck did not already exist'
    SupportedTimingReality   = 'Short press = shutdown; hold about 7 seconds = bugcheck path; hold about 10+ seconds = firmware power cut'
}

$summary | Format-List
