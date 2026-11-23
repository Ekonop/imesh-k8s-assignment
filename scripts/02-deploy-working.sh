#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"
NAMESPACE="imesh-demo"

echo "=== [Step 2] Deploying Baseline (Working State) ==="
kubectl apply -f "${MANIFESTS_DIR}/01-backend.yaml"
kubectl apply -f "${MANIFESTS_DIR}/02-frontend.yaml"
kubectl apply -f "${MANIFESTS_DIR}/03-client.yaml"
kubectl apply -f "${MANIFESTS_DIR}/04-services-working.yaml"

echo "Waiting for deployments to roll out in namespace '${NAMESPACE}'..."
kubectl rollout status deployment/backend -n "${NAMESPACE}" --timeout=90s
kubectl rollout status deployment/frontend -n "${NAMESPACE}" --timeout=90s
kubectl rollout status deployment/client -n "${NAMESPACE}" --timeout=90s

echo "All pods are running. Testing initial connectivity..."
CLIENT_POD=$(kubectl get pod -n "${NAMESPACE}" -l app=client -o jsonpath='{.items[0].metadata.name}')

echo "--> Testing client -> frontend (/):"
kubectl exec -n "${NAMESPACE}" "${CLIENT_POD}" -- curl -s -f http://frontend/

echo "--> Testing client -> frontend -> backend (/backend):"
kubectl exec -n "${NAMESPACE}" "${CLIENT_POD}" -- curl -s -f http://frontend/backend

echo "=== Baseline Deployment Complete & Fully Working! ==="
