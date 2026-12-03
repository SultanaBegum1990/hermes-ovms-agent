# One-click install and run for the Hermes app + Qwen on OVMS playbook.
# Double-click start.bat (which runs this script). It checks Python and Docker,
# installs them with winget if they are missing, exports Qwen3-8B the first
# time, starts OVMS, waits until the model is served, and opens the chat.
# Nothing here changes your files - the chat only talks to the model.
$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $MyInvocation.MyCommand.Path)

function Refresh-Path {
    $machine = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $user = [System.Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machine;$user"
}

function Test-Command($name) {
    return [bool](Get-Command $name -ErrorAction SilentlyContinue)
}

Write-Host "== 1. Checking Python =="
if (-not (Test-Command python)) {
    Write-Host "Python not found - installing it with winget..."
    if (-not (Test-Command winget)) {
        Write-Host ""
        Write-Host "I cannot install Python automatically because winget is not available."
        Write-Host "Install Python 3.12 from python.org, tick Add python.exe to PATH, then double-click start.bat again."
        exit 1
    }
    winget install Python.Python.3.12 --accept-source-agreements --accept-package-agreements
    Refresh-Path
    if (-not (Test-Command python)) {
        Write-Host ""
        Write-Host "Python installed but not on PATH yet. Close this window, then double-click start.bat again."
        exit 1
    }
}
python --version

Write-Host ""
Write-Host "== 2. Checking Docker =="
if (-not (Test-Command docker)) {
    Write-Host "Docker not found - installing Docker Desktop with winget (this downloads ~600 MB)..."
    if (-not (Test-Command winget)) {
        Write-Host ""
        Write-Host "I cannot install Docker automatically because winget is not available."
        Write-Host "Install Docker Desktop from docker.com/products/docker-desktop, restart your PC, then double-click start.bat again."
        exit 1
    }
    winget install Docker.DockerDesktop --accept-source-agreements --accept-package-agreements
    Write-Host ""
    Write-Host "Docker Desktop installed. It usually needs a restart before it can run."
    Write-Host "Restart your PC, start Docker Desktop once, then double-click start.bat again."
    exit 0
}

# Docker writes to stderr, and PowerShell turns that into a script-stopping
# error when ErrorActionPreference is Stop. Redirecting the stream does not
# stop it on this setup, so docker calls go through this helper instead:
# it runs them with the preference relaxed and reports the exit code.
function Invoke-Docker {
    param([string[]]$DockerArgs)
    $oldPref = $ErrorActionPreference
    $ErrorActionPreference = "SilentlyContinue"
    try {
        $out = docker @DockerArgs 2>&1
        return @{ Output = $out; ExitCode = $LASTEXITCODE }
    } finally {
        $ErrorActionPreference = $oldPref
    }
}

# Docker is installed - make sure the engine is running.
$dockerUp = (Invoke-Docker @("ps")).ExitCode -eq 0
if (-not $dockerUp) {
    Write-Host "Docker is installed but not running - starting Docker Desktop..."
    $dockerExe = Join-Path $env:ProgramFiles "Docker\Docker\Docker Desktop.exe"
    if (Test-Path $dockerExe) {
        Start-Process $dockerExe
    } else {
        Write-Host "Could not find Docker Desktop to start it. Open Docker Desktop from the Start menu, wait until it says Running, then double-click start.bat again."
        exit 1
    }
    $deadline = (Get-Date).AddSeconds(180)
    $dockerOk = $false
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 10
        if ((Invoke-Docker @("ps")).ExitCode -eq 0) { $dockerOk = $true; break }
        Write-Host "  still waiting for Docker..."
    }
    if (-not $dockerOk) {
        Write-Host "Docker Desktop did not start in 3 minutes. Open it from the Start menu, wait until it says Running, then double-click start.bat again."
        exit 1
    }
}
Write-Host "Docker is running."

Write-Host ""
Write-Host "== 3. Model (first run only) =="
$modelXml = "models\Qwen3-8B-int4-ov\openvino_model.xml"
if (-not (Test-Path $modelXml)) {
    Write-Host "Qwen3-8B INT4 is not downloaded yet - downloading (about 4.9 GB). At a slow connection this takes a while, and it resumes if it drops."
    .\export.ps1
} else {
    Write-Host "Model already downloaded - skipping the download."
}
if (-not (Test-Path $modelXml)) {
    Write-Host ""
    Write-Host "The download did not produce the model file, so I am stopping here instead of starting a server with no model."
    Write-Host "Run the download on its own and send me the last lines it prints:"
    Write-Host "  .\export.ps1"
    Write-Host "Also check you have about 10 GB free on C: - the download is about 4.9 GB."
    exit 1
}

Write-Host ""
Write-Host "== 4. Starting OVMS =="
.\run-ovms.ps1

Write-Host ""
Write-Host "== 5. Waiting for the model to be served =="
$ready = $false
$deadline = (Get-Date).AddSeconds(300)
while ((Get-Date) -lt $deadline) {
    try {
        $models = Invoke-RestMethod -Uri "http://localhost:8001/v3/models" -TimeoutSec 5 -UseBasicParsing
        if (@($models.data).id -contains "Qwen3-8B-int4-ov") { $ready = $true; break }
    } catch { }
    Start-Sleep -Seconds 10
    Write-Host "  still waiting for the model..."
}
if (-not $ready) {
    Write-Host "OVMS did not serve the model in 5 minutes. Check the logs with: docker logs ovms-hermes"
    exit 1
}
Write-Host "Model is served. Quick check:"
python check_ovms.py

Write-Host ""
Write-Host "== 6. Chat =="
Write-Host "Type your message, Qwen answers. /quit to stop."
python chat.py
