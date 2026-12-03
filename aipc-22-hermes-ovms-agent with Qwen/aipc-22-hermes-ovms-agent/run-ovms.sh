#!/usr/bin/env bash
# Start OVMS in Docker serving Qwen3-8B — run from this repo folder.
# CPU is the default. --gpu uses the -gpu image and the Intel Arc device
# (--device /dev/dri). Serves the model as "Qwen3-8B-int4-ov" at http://localhost:8001/v3
set -euo pipefail

GPU=0
[ "${1:-}" = "--gpu" ] && GPU=1

MODEL_DIR="$PWD/models/Qwen3-8B-int4-ov"
[ -f "$MODEL_DIR/openvino_model.xml" ] || { echo "Exported model not found at $MODEL_DIR. Run ./export.sh first." >&2; exit 1; }
command -v docker >/dev/null || { echo "docker not found. Install Docker Engine and start it, then re-run." >&2; exit 1; }

IMAGE="openvino/model_server:2025.4.1"
TARGET_DEVICE="CPU"
DEVICE_ARGS=()
if [ "$GPU" = 1 ]; then
  IMAGE="openvino/model_server:2025.4.1-gpu"
  TARGET_DEVICE="GPU"
  # Expose the Intel GPU; the group id must match the render node's group.
  DEVICE_ARGS=(--device /dev/dri "--group-add=$(stat -c '%g' /dev/dri/render* | head -n 1)")
fi

docker rm -f ovms-hermes 2>/dev/null || true

# The downloaded model has no graph.pbtxt - the small serving config OVMS
# needs to serve a local LLM. Generate it once with the configure mode.
if [ ! -f "$MODEL_DIR/graph.pbtxt" ]; then
  echo "Creating the OVMS serving config (graph.pbtxt) for the local model..."
  docker run --rm \
      -v "$PWD/models:/models:rw" \
      "$IMAGE" \
      --configure \
      --model_path /models/Qwen3-8B-int4-ov \
      --model_name Qwen3-8B-int4-ov \
      --task text_generation \
      --target_device "$TARGET_DEVICE" \
      --tool_parser hermes3 \
      --reasoning_parser qwen3
  echo "Serving config created."
fi

docker run -d --name ovms-hermes \
    -p 8001:8000 \
    -v "$PWD/models:/models:rw" \
    "${DEVICE_ARGS[@]}" \
    "$IMAGE" \
    --model_repository_path /models \
    --model_name Qwen3-8B-int4-ov \
    --rest_port 8000 \
    --target_device "$TARGET_DEVICE" \
    --task text_generation \
    --tool_parser hermes3 \
    --reasoning_parser qwen3

echo
echo "OVMS starting ($TARGET_DEVICE). Wait ~30 seconds, then verify with:"
echo "  python3 check_ovms.py"
echo "Logs: docker logs -f ovms-hermes   |   Stop: docker stop ovms-hermes"
