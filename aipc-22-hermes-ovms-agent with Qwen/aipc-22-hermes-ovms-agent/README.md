# Hermes App with Qwen on OVMS, 100% Local

**Playbook 22 — Intel AI PC Developer Playbooks** · Level: **Intermediate** · Time: **120 min** (mostly model download) · Serving: **OVMS 2025.4 (OpenVINO IR)** · Model: **Qwen3-8B INT4 (ready-made)** · Agent: **Hermes Desktop app**

Standalone and end-to-end: everything you need is on this page. No other tutorial or app is required.
CLI-first; where a chat UI helps, this repo uses the Hermes Desktop app pointed at OVMS, or the small local agent in this repo — never a separate AI app.

## What this is

The Hermes Agent playbook (aipc-12) serves the Hermes model with llama.cpp. This playbook keeps the **Hermes app** — the agent that edits files and runs commands locally — but swaps the brain: the model is **Qwen3-8B**, served by **OpenVINO Model Server (OVMS)** as ready-made INT4 OpenVINO IR on CPU or Intel Arc GPU. The agent is the Hermes app; the thinking is Qwen. What the serving layer has to get right: the model must arrive as OpenVINO IR (OVMS does not load GGUF files — OpenVINO already publishes Qwen3-8B converted, so this playbook downloads it ready-made instead of converting it), and tool calls must come back as structured `tool_calls`, not prose.

Two honest limits, up front:

- **Qwen3-8B is the documented model.** Intel's OVMS agentic-AI docs list `Qwen/Qwen3-8B` with the `hermes3` tool parser — the parser name describes the tool-call format, not the model family, so Qwen3 uses it too. No other Qwen size is in that documented list, so this playbook uses Qwen3-8B.
- **Windows runs OVMS in Docker.** There is no native Windows OVMS server; it runs as a Linux container in Docker Desktop (WSL2). CPU is the default, supported path here. GPU passthrough for Intel Arc inside Docker on Windows is fiddly — it is an option in this repo, not the default.

## Hardware fit

| | Lunar Lake (Core Ultra 200V) | Panther Lake (Core Ultra Series 3) |
|---|---|---|
| GPU | Arc 130V (7 Xe) / 140V (8 Xe), Xe2 | Arc (4 Xe) / B390 (12 Xe), Xe3 |
| NPU | NPU 4, 48 TOPS | NPU 5, 50 TOPS |
| Memory | 16 or 32 GB LPDDR5x (on-package, fixed) | Up to 96 GB LPDDR5x-9600 / DDR5 |
| This tutorial | Sized for 16 GB by default (INT4 Qwen3-8B is ~4.9 GB of weights); 32 GB is comfortable | Same steps; larger options noted for 12-Xe / high-RAM SKUs — check your SKU first |

## Quick Start (inside this tutorial)

**One click: extract the zip, then double-click `start.bat`.** It installs Python and Docker Desktop if they are missing (with winget — say Yes if Windows asks), downloads the model the first time, starts OVMS, and opens the chat. The manual steps below do the same thing piece by piece.

### 1. Prerequisites
- Windows 11 with **Docker Desktop** (WSL2 backend), or a recent Linux distro with Docker Engine. Python 3.11+. Git.
- No account or license step: Qwen3-8B is Apache 2.0 and ungated on Hugging Face — no sign-in, no license to accept.
- Not sure your machine is ready? That's fine — step 1 of the commands below verifies the parts this tutorial needs.

### 2. Install
```powershell
# From this repo folder. Downloads the ready-made INT4 Qwen3-8B model
# (about 4.9 GB, no conversion) into models/Qwen3-8B-int4-ov/.
.\export.ps1
```

On Linux, the identical export:
```bash
./export.sh
```

### 3. Model
Downloaded by the step above, already converted: `OpenVINO/Qwen3-8B-int4-ov`, INT4 OpenVINO IR (about 4.9 GB), in `models/Qwen3-8B-int4-ov/`. Qwen3's tokenizer carries its own tool chat template, so there is no separate template file to fetch. No GGUF file is involved anywhere in this playbook — OVMS cannot load one. The download resumes where it stopped if the connection drops.

### 4. Run
```powershell
# CPU is the default. Serves the model as "Qwen3-8B-int4-ov" on http://localhost:8001/v3
.\run-ovms.ps1
python check_ovms.py   # proves tool calling works: expect finish_reason "tool_calls"
python chat.py         # plain chat with Qwen — type, it answers, nothing else happens
```

### 5. Verify
`check_ovms.py` prints the served model name and a `tool_calls` result. If it prints `TOOL CALLS: OK`, OVMS is serving Qwen correctly. Then `chat.py` is just a conversation — no tools, no files touched. (The file-editing agent in `agent.py` is optional; skip it if all you want is chat.)

## Full steps
1. Install Docker Desktop (Windows) or Docker Engine (Linux) and confirm `docker ps` works.
2. Run `export.ps1` / `export.sh`. This downloads the ready-made INT4 model (about 4.9 GB). It takes a while on a slow connection; it resumes if the connection drops, and it is the long pole of this tutorial.
3. Start OVMS with `run-ovms.ps1` (CPU) or `run-ovms.ps1 -Gpu` (Arc GPU, Linux-first; see Troubleshooting on Windows).
4. Run `check_ovms.py`. Do not skip this: it is the check that separates "the server answers" from "the server works".
5. Run `chat.py` and talk to Qwen. To use the file-editing agent instead, run `agent.py` with a small file task; to point the Hermes Desktop app at the server, use the config block from `setup_hermes.py` (`python setup_hermes.py` prints it).

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| Export fails downloading weights | Check the network and that Hugging Face is reachable. Qwen3-8B is ungated, so no login or license step is needed — a 401 here means a proxy or network issue, not access |
| `docker: command not found` / Docker Desktop not running | Start Docker Desktop and wait for it to say Running; on Windows it needs the WSL2 backend |
| Server starts but `/v3/models` is empty | The model path is wrong — check `models/Qwen3-8B-int4-ov/openvino_model.xml` exists, and that the volume mount in `run-ovms.ps1` points at this repo's `models/` folder |
| Chat works, but no `tool_calls` come back | The `hermes3` tool parser is set in `run-ovms.ps1` (`--tool_parser hermes3`) — check the container was started with that script and not by hand |
| Model answers with a tool call written out as text | Same as above: without the parser, OVMS renders the call as prose and the agent never acts |
| Hermes Desktop connects but the agent doesn't act | Its base URL must be `http://localhost:8001/v3`, not `/v1` — OVMS speaks OpenAI-compatible chat at `/v3/chat/completions`. Run `setup_hermes.py` and use its block exactly |
| GPU run fails inside Docker on Windows | Arc passthrough in Docker Desktop is fiddly; stay on CPU (`run-ovms.ps1` default). GPU is the Linux path in this repo |
| `latest` image behaves differently from this guide | This playbook pins `openvino/model_server:2025.4.1` on purpose — `latest` now points at a 2026.x release. If you move to `latest`, re-run `check_ovms.py` first |

## Profiling note
Measure these for this tutorial (baseline rule: warm up 3x, measure 10x, report the median):
- Time to first token vs time to first tool call (the tool call is the agent's real first action)
- Tokens per second on CPU vs GPU for the same prompt
- Time for the full `agent.py` file task, and how many round-trips it took
- Memory actually used by the container (`docker stats`) vs the ~4.9 GB of INT4 weights

## Files in this repo
- `start.bat` / `start.ps1` — one-click start: checks Python and Docker (installs them with winget if missing), downloads the model the first time, starts OVMS, waits until it is served, and opens the chat
- `export.ps1` / `export.sh` — downloads the ready-made INT4 Qwen3-8B model (about 4.9 GB, no conversion), inside its own isolated `.venv` so it never touches the main Python install
- `download_model.py` — the download itself: fetches `OpenVINO/Qwen3-8B-int4-ov` from Hugging Face into `models/Qwen3-8B-int4-ov/` (resumes if the connection drops)
- `run-ovms.ps1` / `run-ovms.sh` — starts OVMS in Docker (CPU default, `-Gpu` / `--gpu` for Arc GPU), serving the model as `Qwen3-8B-int4-ov` on port 8001
- `ovms_client.py` — minimal OpenAI-compatible client for OVMS (stdlib only), with tool-call support
- `check_ovms.py` — the runnable verification for this tutorial: lists served models, then proves a tool call comes back structured
- `chat.py` — plain chat with Qwen through OVMS (stdlib only, no tools, no files touched)
- `agent.py` — optional: a small local agent loop (list / read / write files in `agent_files/`) driven by OVMS tool calls
- `setup_hermes.py` — prints the Hermes Desktop config block for the OVMS endpoint
- `requirements.txt` — the Python dependencies for this tutorial (the agent scripts use only the standard library; the download uses `huggingface_hub`, installed into the isolated `.venv` by the export script)
- `run.ps1` / `run.sh` — starter that runs the check, then the agent demo
- `agent_files/` — the small workspace the agent is allowed to touch, with a sample file

## Licence / model notes
Model weights are downloaded separately and are never committed here — check each model card's licence before using its output commercially. Qwen3-8B is Apache 2.0. Screenshots, documents, and audio you process stay on your machine: every backend used here is local.
