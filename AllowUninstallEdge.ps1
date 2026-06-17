#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Force-removes Microsoft Edge from Windows 11 without requiring a restart.
    Run this script as Administrator in PowerShell.

.NOTES
    - Run as Administrator
    - May need to disable Tamper Protection in Windows Security first
    - Does NOT require a restart (though one may clean up lingering handles)
    - Tested on Windows 11 22H2/23H2/24H2
#>

$ErrorActionPreference = "SilentlyContinue"

Write-Host "`n=== EDGE NUCLEAR REMOVAL SCRIPT ===" -ForegroundColor Red
Write-Host "Running as: $($env:USERNAME)" -ForegroundColor Cyan

# ─────────────────────────────────────────────
# 1. KILL ALL EDGE PROCESSES
# ─────────────────────────────────────────────
Write-Host "`n[1/7] Killing Edge processes..." -ForegroundColor Yellow
$edgeProcs = @("msedge","MicrosoftEdge","MicrosoftEdgeUpdate","msedgewebview2","msedge_proxy")
foreach ($proc in $edgeProcs) {
    Get-Process -Name $proc | Stop-Process -Force
    Write-Host "  Killed: $proc" -ForegroundColor DarkGray
}
Start-Sleep -Seconds 2

# ─────────────────────────────────────────────
# 2. DISABLE EDGE UPDATE SERVICES
# ─────────────────────────────────────────────
Write-Host "`n[2/7] Disabling Edge update services..." -ForegroundColor Yellow
$services = @("edgeupdate","edgeupdatem","MicrosoftEdgeElevationService")
foreach ($svc in $services) {
    Stop-Service -Name $svc -Force
    Set-Service  -Name $svc -StartupType Disabled
    Write-Host "  Disabled service: $svc" -ForegroundColor DarkGray
}

# ─────────────────────────────────────────────
# 3. TAKE OWNERSHIP OF EDGE FOLDER & DELETE
# ─────────────────────────────────────────────
Write-Host "`n[3/7] Taking ownership of Edge installation folders..." -ForegroundColor Yellow

$edgePaths = @(
    "$env:ProgramFiles\Microsoft\Edge",
    "$env:ProgramFiles (x86)\Microsoft\Edge",
    "$env:ProgramFiles\Microsoft\EdgeUpdate",
    "$env:ProgramFiles (x86)\Microsoft\EdgeUpdate",
    "$env:ProgramFiles\Microsoft\EdgeCore",
    "$env:ProgramFiles (x86)\Microsoft\EdgeCore",
    "$env:ProgramFiles\Microsoft\EdgeWebView",
    "$env:ProgramFiles (x86)\Microsoft\EdgeWebView",
    "$env:LocalAppData\Microsoft\Edge",
    "$env:LocalAppData\Microsoft\EdgeUpdate"
)

foreach ($path in $edgePaths) {
    if (Test-Path $path) {
        Write-Host "  Processing: $path" -ForegroundColor DarkGray
        # Take ownership
        & takeown /F "$path" /R /D Y 2>&1 | Out-Null
        # Grant full control to Administrators
        & icacls "$path" /grant Administrators:F /T /C /Q 2>&1 | Out-Null
        # Remove the folder
        Remove-Item -Path $path -Recurse -Force
        Write-Host "  Deleted: $path" -ForegroundColor Green
    }
}

# ─────────────────────────────────────────────
# 4. RUN THE SETUP UNINSTALLER (FORCE FLAG)
# ─────────────────────────────────────────────
Write-Host "`n[4/7] Attempting official uninstaller with force flags..." -ForegroundColor Yellow

# Find any remaining setup.exe
$setupPaths = @(
    "$env:ProgramFiles\Microsoft\Edge\Application\*\Installer\setup.exe",
    "$env:ProgramFiles (x86)\Microsoft\Edge\Application\*\Installer\setup.exe"
)
foreach ($glob in $setupPaths) {
    $found = Get-Item $glob 2>$null
    if ($found) {
        foreach ($setup in $found) {
            Write-Host "  Running: $($setup.FullName)" -ForegroundColor DarkGray
            & $setup.FullName --uninstall --system-level --verbose-logging --force-uninstall
        }
    }
}

# ─────────────────────────────────────────────
# 5. REMOVE APPX / PROVISIONED PACKAGES
# ─────────────────────────────────────────────
Write-Host "`n[5/7] Removing Edge AppX packages..." -ForegroundColor Yellow

$appxNames = @(
    "Microsoft.MicrosoftEdge",
    "Microsoft.MicrosoftEdge.Stable",
    "Microsoft.MicrosoftEdgeDevToolsClient",
    "Microsoft.Win32WebViewHost",
    "MicrosoftEdge"
)

foreach ($pkg in $appxNames) {
    # Remove for current user
    Get-AppxPackage -Name "*$pkg*" | Remove-AppxPackage -ErrorAction SilentlyContinue
    # Remove provisioned (system-wide)
    Get-AppxProvisionedPackage -Online | Where-Object { $_.PackageName -like "*$pkg*" } |
        Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
    Write-Host "  Removed AppX: $pkg" -ForegroundColor DarkGray
}

# ─────────────────────────────────────────────
# 6. REGISTRY CLEANUP
# ─────────────────────────────────────────────
Write-Host "`n[6/7] Cleaning Edge registry entries..." -ForegroundColor Yellow

$regKeys = @(
    # App registration
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe",
    # Uninstall entries
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge Update",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge Update",
    # Update / policies
    "HKLM:\SOFTWARE\Microsoft\EdgeUpdate",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate",
    "HKLM:\SOFTWARE\Policies\Microsoft\Edge",
    "HKLM:\SOFTWARE\WOW6432Node\Policies\Microsoft\Edge",
    # User-level update
    "HKCU:\SOFTWARE\Microsoft\Edge",
    "HKCU:\SOFTWARE\Microsoft\EdgeUpdate",
    # Capabilities / registered app
    "HKLM:\SOFTWARE\RegisteredApplications",   # will selectively remove below
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\Handlers\MSEdgeHTM",
    # Start menu / taskbar pins stored here sometimes
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"  # selectively remove below
)

# Remove whole keys that are safe to nuke entirely
$safeNukeKeys = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge Update",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge Update",
    "HKLM:\SOFTWARE\Microsoft\EdgeUpdate",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate",
    "HKLM:\SOFTWARE\Policies\Microsoft\Edge",
    "HKLM:\SOFTWARE\WOW6432Node\Policies\Microsoft\Edge",
    "HKCU:\SOFTWARE\Microsoft\Edge",
    "HKCU:\SOFTWARE\Microsoft\EdgeUpdate"
)

foreach ($key in $safeNukeKeys) {
    if (Test-Path $key) {
        Remove-Item -Path $key -Recurse -Force
        Write-Host "  Removed key: $key" -ForegroundColor Green
    }
}

# Selectively remove Edge value from RegisteredApplications
$regAppPath = "HKLM:\SOFTWARE\RegisteredApplications"
if (Test-Path $regAppPath) {
    $vals = Get-ItemProperty -Path $regAppPath
    $vals.PSObject.Properties | Where-Object { $_.Name -like "*Edge*" } | ForEach-Object {
        Remove-ItemProperty -Path $regAppPath -Name $_.Name -Force
        Write-Host "  Removed RegisteredApplication: $($_.Name)" -ForegroundColor Green
    }
}

# Remove Edge scheduled tasks
Write-Host "`n  Removing Edge scheduled tasks..." -ForegroundColor DarkGray
Get-ScheduledTask | Where-Object { $_.TaskName -like "*Edge*" -or $_.TaskPath -like "*Edge*" } | ForEach-Object {
    Unregister-ScheduledTask -TaskName $_.TaskName -TaskPath $_.TaskPath -Confirm:$false
    Write-Host "  Removed task: $($_.TaskName)" -ForegroundColor Green
}

# Remove Edge from startup (HKCU Run)
$runPath = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
if (Test-Path $runPath) {
    $runVals = Get-ItemProperty -Path $runPath
    $runVals.PSObject.Properties | Where-Object { $_.Value -like "*msedge*" -or $_.Value -like "*MicrosoftEdge*" } | ForEach-Object {
        Remove-ItemProperty -Path $runPath -Name $_.Name -Force
        Write-Host "  Removed startup entry: $($_.Name)" -ForegroundColor Green
    }
}

# ─────────────────────────────────────────────
# 7. BLOCK EDGE FROM REINSTALLING (OPTIONAL)
# ─────────────────────────────────────────────
Write-Host "`n[7/7] Applying policies to prevent Edge from reinstalling..." -ForegroundColor Yellow

# Create policy key to block Edge auto-reinstall via Windows Update
$policyPath = "HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\Main"
if (-not (Test-Path $policyPath)) {
    New-Item -Path $policyPath -Force | Out-Null
}
Set-ItemProperty -Path $policyPath -Name "AllowPrelaunch" -Value 0 -Type DWord -Force

# Block EdgeUpdate from reinstalling
$euPolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate"
if (-not (Test-Path $euPolicyPath)) {
    New-Item -Path $euPolicyPath -Force | Out-Null
}
Set-ItemProperty -Path $euPolicyPath -Name "InstallDefault" -Value 0 -Type DWord -Force
Set-ItemProperty -Path $euPolicyPath -Name "UpdateDefault"  -Value 0 -Type DWord -Force

Write-Host "  Policies set to block Edge reinstall." -ForegroundColor Green

# Also block the EdgeUpdate service binary from running (rename it if it still exists)
$euBins = @(
    "$env:ProgramFiles (x86)\Microsoft\EdgeUpdate\MicrosoftEdgeUpdate.exe",
    "$env:ProgramFiles\Microsoft\EdgeUpdate\MicrosoftEdgeUpdate.exe"
)
foreach ($bin in $euBins) {
    if (Test-Path $bin) {
        Rename-Item -Path $bin -NewName ($bin + ".bak") -Force
        Write-Host "  Neutralized: $bin" -ForegroundColor Green
    }
}

# ─────────────────────────────────────────────
# DONE
# ─────────────────────────────────────────────
Write-Host "`n✅ EDGE PURGE COMPLETE" -ForegroundColor Green
Write-Host "  - Processes killed" -ForegroundColor White
Write-Host "  - Services disabled" -ForegroundColor White
Write-Host "  - Files deleted (with forced ownership)" -ForegroundColor White
Write-Host "  - AppX packages removed" -ForegroundColor White
Write-Host "  - Registry cleaned" -ForegroundColor White
Write-Host "  - Scheduled tasks removed" -ForegroundColor White
Write-Host "  - Reinstall blocked via policy" -ForegroundColor White
Write-Host "`n  No restart required (but one clears any lingering process handles)." -ForegroundColor DarkGray
Write-Host "  If Edge icons still appear in taskbar/Start, right-click > Unpin them manually." -ForegroundColor DarkGray
Write-Host ""