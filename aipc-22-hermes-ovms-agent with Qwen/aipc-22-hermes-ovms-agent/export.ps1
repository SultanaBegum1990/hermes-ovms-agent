# Download the ready-made Qwen3-8B INT4 OpenVINO model for OVMS - run from this repo folder.
# No conversion: OpenVINO already published Qwen3-8B as INT4 OpenVINO IR
# (OpenVINO/Qwen3-8B-int4-ov, about 4.9 GB), so this script just downloads it.
# The download runs in its own isolated folder (.venv) so its packages never
# touch the main Python install and cannot clash with packages already there.
$ErrorActionPreference = "Stop"

if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Error "python not found. Install Python 3.11+ and re-run this script."
}

$VenvPython = ".\.venv\Scripts\python.exe"

if (-not (Test-Path $VenvPython)) {
    Write-Host "Creating an isolated Python folder (.venv) for the download..."
    python -m venv .venv
}

Write-Host "Installing the download helper (huggingface_hub)..."
& $VenvPython -m pip install huggingface_hub
if ($LASTEXITCODE -ne 0) {
    throw "Installing huggingface_hub failed. See the pip output above for the reason."
}

Write-Host "Downloading Qwen3-8B INT4 OpenVINO IR (about 4.9 GB). If the connection drops, re-run this script - it resumes where it stopped."
& $VenvPython download_model.py
if ($LASTEXITCODE -ne 0) {
    throw "The model download failed. See the output above for the reason."
}

Write-Host ""
Write-Host "Done. Check that this exists, then start the server with .\run-ovms.ps1"
Write-Host "  models\Qwen3-8B-int4-ov\openvino_model.xml"
