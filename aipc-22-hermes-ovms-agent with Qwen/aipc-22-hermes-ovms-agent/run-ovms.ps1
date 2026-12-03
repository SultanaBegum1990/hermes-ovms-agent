# Start OVMS in Docker serving Qwen3-8B - run from this repo folder.
# CPU is the default. Use -Gpu for Intel Arc (Linux only - on Windows, Docker
# cannot pass the Arc GPU through, so CPU is the supported path there).
# Use -SkipPull to skip the image download (handy if you just pulled it).
param(
    [switch]$Gpu,
    [switch]$SkipPull
)
$ErrorActionPreference = "Stop"

$ModelDir = Join-Path $PWD "models\Qwen3-8B-int4-ov"
if (-not (Test-Path (Join-Path $ModelDir "openvino_model.xml"))) {
    throw "Exported model not found at $ModelDir. Run .\export.ps1 first."
}

if ($Gpu) {
    $Image = "openvino/model_server:2025.4.1-gpu"
    $TargetDevice = "GPU"
} else {
    $Image = "openvino/model_server:2025.4.1"
    $TargetDevice = "CPU"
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

Write-Host "Removing any old ovms-hermes container..."
$existing = Invoke-Docker @("ps", "-a", "--format", "{{.Names}}")
if ($existing.Output -contains "ovms-hermes") {
    $removed = Invoke-Docker @("rm", "-f", "ovms-hermes")
    if ($removed.ExitCode -ne 0) {
        Write-Host "Warning: could not remove the old container. Docker said: $($removed.Output)"
    }
}

if (-not $SkipPull) {
    Write-Host "Pulling $Image (first run only - a few GB; this takes a while on a slow connection)..."
    $pulled = Invoke-Docker @("pull", $Image)
    if ($pulled.ExitCode -ne 0) {
        throw "Could not pull the OVMS image. Docker said: $($pulled.Output)"
    }
    Write-Host "Image pulled."
}

# The downloaded model has no graph.pbtxt - the small serving config OVMS
# needs to serve a local LLM. Without it OVMS falls back to trying to pull
# the model from Hugging Face, which fails. Generate it once with the
# configure mode (it writes graph.pbtxt into the model folder).
$GraphPath = Join-Path $ModelDir "graph.pbtxt"
if (-not (Test-Path $GraphPath)) {
    Write-Host "Creating the OVMS serving config (graph.pbtxt) for the local model..."
    $cfgArgs = @(
        "run", "--rm",
        "-v", "$(Join-Path $PWD models):/models",
        $Image,
        "--configure",
        "--model_path", "/models/Qwen3-8B-int4-ov",
        "--model_name", "Qwen3-8B-int4-ov",
        "--task", "text_generation",
        "--target_device", $TargetDevice,
        "--tool_parser", "hermes3",
        "--reasoning_parser", "qwen3"
    )
    $cfg = Invoke-Docker $cfgArgs
    if ($cfg.ExitCode -ne 0) {
        Write-Host "WARNING: the configure step failed. Docker said: $($cfg.Output)"
        Write-Host "The server will still try to start, but it may fail the same way."
    } else {
        Write-Host "Serving config created."
    }
}

Write-Host "Starting OVMS (model: Qwen3-8B-int4-ov, device: $TargetDevice)..."
$dockerArgs = @(
    "run", "-d", "--name", "ovms-hermes",
    "-p", "8001:8000",
    "-v", "$(Join-Path $PWD models):/models"
)
if ($Gpu) {
    $dockerArgs += "--device=/dev/dri"
    $dockerArgs += "--group-add=44"
}
$dockerArgs += $Image
$dockerArgs += "--model_repository_path", "/models"
$dockerArgs += "--model_name", "Qwen3-8B-int4-ov"
$dockerArgs += "--rest_port", "8000"
$dockerArgs += "--target_device", $TargetDevice
$dockerArgs += "--task", "text_generation"
$dockerArgs += "--tool_parser", "hermes3"
$dockerArgs += "--reasoning_parser", "qwen3"

$started = Invoke-Docker $dockerArgs
if ($started.ExitCode -ne 0) {
    throw "Could not start the OVMS container. Docker said: $($started.Output)"
}
Write-Host "Container started: $($started.Output)"
Write-Host "OVMS should be up at http://localhost:8001/v3/models - run python check_ovms.py to verify."
