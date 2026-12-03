#!/usr/bin/env python3
"""Download the ready-made Qwen3-8B INT4 OpenVINO model (no conversion).

OpenVINO already published Qwen3-8B as INT4 OpenVINO IR
(OpenVINO/Qwen3-8B-int4-ov, about 4.9 GB), so there is nothing to convert.
The download resumes where it stopped if the connection drops.
"""
import os, sys

try:
    from huggingface_hub import snapshot_download
except ImportError:
    print("huggingface_hub is not installed. Run: pip install huggingface_hub", file=sys.stderr)
    sys.exit(1)

MODEL = "OpenVINO/Qwen3-8B-int4-ov"
TARGET = os.path.join(os.path.dirname(os.path.abspath(__file__)), "models", "Qwen3-8B-int4-ov")

path = snapshot_download(MODEL, local_dir=TARGET)
print("Downloaded to:", path)
expected = os.path.join(TARGET, "openvino_model.xml")
if not os.path.isfile(expected):
    print("Missing expected file:", expected, file=sys.stderr)
    sys.exit(1)
print("Model ready:", expected)
