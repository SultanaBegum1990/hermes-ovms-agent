#!/usr/bin/env bash
# Download the ready-made Qwen3-8B INT4 OpenVINO model for OVMS - run from this repo folder.
# No conversion: OpenVINO already published Qwen3-8B as INT4 OpenVINO IR
# (OpenVINO/Qwen3-8B-int4-ov, about 4.9 GB), so this script just downloads it.
# The download runs in its own isolated folder (.venv) so its packages never
# touch the main Python install and cannot clash with packages already there.
set -euo pipefail

command -v python3 >/dev/null || { echo "python3 not found. Install Python 3.11+ and re-run this script." >&2; exit 1; }

VENV_PYTHON="./.venv/bin/python"

if [ ! -x "$VENV_PYTHON" ]; then
  echo "Creating an isolated Python folder (.venv) for the download..."
  python3 -m venv .venv
fi

echo "Installing the download helper (huggingface_hub)..."
"$VENV_PYTHON" -m pip install huggingface_hub

echo "Downloading Qwen3-8B INT4 OpenVINO IR (about 4.9 GB). If the connection drops, re-run this script - it resumes where it stopped."
"$VENV_PYTHON" download_model.py

echo
echo "Done. Check that this exists, then start the server with ./run-ovms.sh"
echo "  models/Qwen3-8B-int4-ov/openvino_model.xml"
