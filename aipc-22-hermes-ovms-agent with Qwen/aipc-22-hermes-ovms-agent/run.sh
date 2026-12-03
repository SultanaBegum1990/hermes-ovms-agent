#!/usr/bin/env bash
# Starter for Linux — run from this repo folder.
# Verifies the OVMS server, then starts a plain chat with Qwen.
# Start the server first: ./run-ovms.sh
set -e
python3 check_ovms.py
python3 chat.py
