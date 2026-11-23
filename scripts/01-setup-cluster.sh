#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="imesh-debug"

echo "=== [Step 1] Setting up Kind Cluster: ${CLUSTER_NAME} ==="
if kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
  echo "Kind cluster '${CLUSTER_NAME}' already exists."
else
  echo "Creating Kind cluster '${CLUSTER_NAME}'..."
  kind create cluster --name "${CLUSTER_NAME}"
fi

kubectl cluster-info --context "kind-${CLUSTER_NAME}"

echo "Ensuring required container images are cached and loaded into Kind..."
IMAGES=(
  "hashicorp/http-echo:0.2.3"
  "nginx:1.27-alpine"
  "curlimages/curl:8.12.1"
)

for img in "${IMAGES[@]}"; do
  echo "--> Checking/Loading image: ${img}"
  docker pull "${img}" >/dev/null 2>&1 || true
  kind load docker-image "${img}" --name "${CLUSTER_NAME}" >/dev/null 2>&1 || true
done

echo "=== Cluster & Image Cache Ready! ==="
