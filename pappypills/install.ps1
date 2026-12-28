# PappyPills installer for Windows. Run it in PowerShell:
#
#   irm https://jmit.ca/pappypills/install.ps1 | iex
#
# It downloads the PappyPills 0.1.0 installer, checks it's the exact
# file that was published (its SHA-256), removes any copy already installed
# (this one or an older one, also under the app's earlier names), installs
# it for this Windows user (no admin rights needed), and starts it.
# Reminders and settings are kept: uninstalling leaves the app's data
# folder alone, and every version uses the same one. PappyPills then starts by itself
# at login and lives in the tray. Uninstall it like any app: Settings > Apps.
#

# Everything inside a script block, so nothing leaks into the shell that ran
# it (`irm | iex` runs it right in that shell), and a failure stops here
# without closing the window.
& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue' # the progress bar slows downloads a lot

  $version = '0.1.0'
  $url     = 'https://jmit.ca/pappypills/PappyPills_0.1.0_x64-setup.exe'
  $sha256  = 'CC181019F1F67169622B7D1A55C7FC979CDA5CBBFB22EDF7C4A6239B77A516E7'
  $setup   = Join-Path $env:TEMP "PappyPills-$version-setup.exe"

  Write-Host "Downloading PappyPills $version..."
  Invoke-WebRequest $url -OutFile $setup -UseBasicParsing

  # The download must be the published file, byte for byte.
  if ((Get-FileHash $setup -Algorithm SHA256).Hash -ne $sha256) {
    Remove-Item $setup -Force
    throw "The download doesn't match the published PappyPills $version. Nothing was installed. Try again later."
  }

  # ---- Remove what's already installed ----
  # The app's names over time, as Windows lists them in Settings > Apps,
  # and their program names (to close any that are running).
  $names    = 'PappyPills', 'PoppyPills', 'Popup Dadio'
  $programs = 'pappy-pills', 'poppy-pills', 'popup-dadio'

  # A running copy would hold its files open: close it first (the new one
  # is started below). This also closes a portable copy, which has nothing
  # to uninstall.
  Get-Process $programs -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Milliseconds 500 # let Windows let go of the files

  # Installed apps are listed under these keys: this user's (how every
  # version has installed), and the whole machine's, both 64- and 32-bit.
  $uninstallKeys = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
  )
  $installed = Get-ItemProperty $uninstallKeys -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -in $names -and $_.UninstallString }

  foreach ($app in $installed) {
    $uninstaller = $app.UninstallString.Trim('"')
    $dir = if ($app.InstallLocation) { $app.InstallLocation.Trim('"') } else { Split-Path $uninstaller }
    Write-Host "Removing $($app.DisplayName) $($app.DisplayVersion)..."
    if (Test-Path $uninstaller) {
      # /S: silent. _?=: run from where it is, so -Wait waits for it (by
      # default an NSIS uninstaller copies itself elsewhere and returns at
      # once). One installed for the whole machine asks for admin rights.
      $run = Start-Process $uninstaller -ArgumentList '/S', "_?=$dir" -Wait -PassThru
      if ($run.ExitCode -ne 0) { throw "Couldn't remove $($app.DisplayName) (exit code $($run.ExitCode)). Remove it in Settings > Apps, then run this again." }
    } else {
      # Its folder is already gone: just drop the leftover listing.
      Remove-Item $app.PSPath -Force
    }
    # Run in place, the uninstaller leaves itself (and so the folder) behind.
    # Only a folder that holds the uninstaller is deleted, so a listing with
    # an odd location can never take anything else with it.
    if ($dir -and (Test-Path (Join-Path $dir 'uninstall.exe'))) {
      Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    }
  }

  # Start-at-login entries left by any of them (each uninstaller removes its
  # own; this catches one whose uninstall didn't run).
  $runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
  foreach ($name in $names) { Remove-ItemProperty $runKey -Name $name -ErrorAction SilentlyContinue }

  Write-Host "Installing..."
  # /S: silent (no wizard). Installs for this user, in
  # %LOCALAPPDATA%\PappyPills, and adds the start-at-login entry.
  $run = Start-Process $setup -ArgumentList '/S' -Wait -PassThru
  Remove-Item $setup -Force
  if ($run.ExitCode -ne 0) { throw "The PappyPills installer failed (exit code $($run.ExitCode))." }

  $exe = Join-Path $env:LOCALAPPDATA 'PappyPills\pappy-pills.exe'
  if (Test-Path $exe) { Start-Process $exe }
  Write-Host "PappyPills $version is installed and running (look for it in the tray)."
}
