#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"
NAMESPACE="imesh-demo"

echo "=== [Step 5] Applying Resolution ==="
echo "Updating backend Service targetPort from 80 -> 8080..."
kubectl apply -f "${MANIFESTS_DIR}/06-backend-service-fixed.yaml"

echo "Displaying updated Service and Endpoints:"
kubectl get svc backend -n "${NAMESPACE}" -o wide
kubectl get endpoints backend -n "${NAMESPACE}"

echo "=== Resolution Applied Successfully! ==="
