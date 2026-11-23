#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"
NAMESPACE="imesh-demo"

echo "=== [Step 3] Introducing Intentional Networking Issue ==="
echo "Modifying backend Service to introduce targetPort mismatch..."
kubectl apply -f "${MANIFESTS_DIR}/05-backend-service-broken.yaml"

echo "Testing connectivity immediately after failure injection..."
CLIENT_POD=$(kubectl get pod -n "${NAMESPACE}" -l app=client -o jsonpath='{.items[0].metadata.name}')

echo "--> 1. client -> frontend (Direct frontend health):"
kubectl exec -n "${NAMESPACE}" "${CLIENT_POD}" -- curl -s http://frontend/ || echo "Frontend direct call failed!"

echo "--> 2. client -> frontend -> backend (/backend proxy):"
kubectl exec -n "${NAMESPACE}" "${CLIENT_POD}" -- curl -i -s http://frontend/backend || true

echo ""
echo "=== Issue Injected Successfully: frontend -> backend is NOT WORKING (HTTP 502 Bad Gateway) ==="
