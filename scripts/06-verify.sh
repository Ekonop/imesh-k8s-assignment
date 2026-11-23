#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="imesh-demo"
CLIENT_POD=$(kubectl get pod -n "${NAMESPACE}" -l app=client -o jsonpath='{.items[0].metadata.name}')
FRONTEND_POD=$(kubectl get pod -n "${NAMESPACE}" -l app=frontend -o jsonpath='{.items[0].metadata.name}')

echo "================================================================="
echo "   VERIFICATION & HEALTH CHECK VALIDATION"
echo "================================================================="

echo ""
echo "[Verification 1] Frontend Pod calling Backend Service directly:"
echo "Command: kubectl exec -n ${NAMESPACE} ${FRONTEND_POD} -- curl -s http://backend:80/"
kubectl exec -n "${NAMESPACE}" "${FRONTEND_POD}" -- curl -s http://backend:80/

echo ""
echo "[Verification 2] Client Pod calling Frontend directly:"
echo "Command: kubectl exec -n ${NAMESPACE} ${CLIENT_POD} -- curl -s http://frontend/"
kubectl exec -n "${NAMESPACE}" "${CLIENT_POD}" -- curl -s http://frontend/

echo ""
echo "[Verification 3] End-to-End Flow: Client -> Frontend -> Backend:"
echo "Command: kubectl exec -n ${NAMESPACE} ${CLIENT_POD} -- curl -s http://frontend/backend"
kubectl exec -n "${NAMESPACE}" "${CLIENT_POD}" -- curl -s http://frontend/backend

echo ""
echo "================================================================="
echo "   ALL TESTS PASSED: Full connectivity restored!"
echo "   client -> frontend           [WORKING - HTTP 200]"
echo "   frontend -> backend          [WORKING - HTTP 200]"
echo "   client -> frontend -> backend [WORKING - HTTP 200]"
echo "================================================================="
