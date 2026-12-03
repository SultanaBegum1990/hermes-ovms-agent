# Starter for Windows PowerShell - run from this repo folder.
# Verifies the OVMS server, then starts a plain chat with Qwen.
# Start the server first: .\run-ovms.ps1
python check_ovms.py
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
python chat.py
