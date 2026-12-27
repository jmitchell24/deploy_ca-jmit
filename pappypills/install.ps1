# PappyPills installer for Windows. Run it in PowerShell:
#
#   irm https://jmit.ca/pappypills/install.ps1 | iex
#
# It downloads the PappyPills 0.1.0 installer, checks it's the exact
# file that was published (its SHA-256), installs it for this Windows user
# (no admin rights needed), and starts it. PappyPills then starts by itself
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

  # A running copy would hold its files open: close it first (it's
  # restarted below). The installer's own check would otherwise ask.
  Get-Process pappy-pills -ErrorAction SilentlyContinue | Stop-Process -Force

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
