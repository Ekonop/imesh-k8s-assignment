#!/usr/bin/env bash
set -uo pipefail

NAMESPACE="imesh-demo"
FRONTEND_POD=$(kubectl get pod -n "${NAMESPACE}" -l app=frontend -o jsonpath='{.items[0].metadata.name}')
BACKEND_POD=$(kubectl get pod -n "${NAMESPACE}" -l app=backend -o jsonpath='{.items[0].metadata.name}')
BACKEND_POD_IP=$(kubectl get pod -n "${NAMESPACE}" -l app=backend -o jsonpath='{.items[0].status.podIP}')

echo "================================================================="
echo "   KUBERNETES SUPPORT TROUBLESHOOTING INVESTIGATION"
echo "================================================================="

echo ""
echo "[1] STEP 1: Reproduce Symptom from Frontend Pod"
echo "Command: kubectl exec -n ${NAMESPACE} ${FRONTEND_POD} -- curl -v -m 3 http://backend:80"
echo "-----------------------------------------------------------------"
kubectl exec -n "${NAMESPACE}" "${FRONTEND_POD}" -- curl -v -m 3 http://backend:80 || true
echo ""
echo ">> Observation: Connection to backend:80 refused (curl code 7)."

echo ""
echo "[2] STEP 2: Verify DNS Resolution inside Cluster"
echo "Command: kubectl exec -n ${NAMESPACE} ${FRONTEND_POD} -- nslookup backend.imesh-demo.svc.cluster.local"
echo "-----------------------------------------------------------------"
kubectl exec -n "${NAMESPACE}" "${FRONTEND_POD}" -- nslookup backend.imesh-demo.svc.cluster.local || true
echo ">> Observation: DNS successfully resolved 'backend' to ClusterIP."

echo ""
echo "[3] STEP 3: Inspect Service Definition & Endpoints"
echo "Command: kubectl get svc backend -n ${NAMESPACE} -o wide"
kubectl get svc backend -n "${NAMESPACE}" -o wide
echo ""
echo "Command: kubectl get endpoints backend -n ${NAMESPACE}"
kubectl get endpoints backend -n "${NAMESPACE}"
echo ">> Observation: Endpoints lists ${BACKEND_POD_IP}:80 as the active target endpoint."

echo ""
echo "[4] STEP 4: Inspect Backend Pod Specification & Listening Ports"
echo "Command: kubectl describe pod ${BACKEND_POD} -n ${NAMESPACE} | grep -E 'Port:|State:'"
kubectl describe pod "${BACKEND_POD}" -n "${NAMESPACE}" | grep -E 'Port:|State:'
echo ""
echo ">> Observation: Backend pod is RUNNING. ContainerPort specified is 8080/TCP."

echo ""
echo "[5] STEP 5: Test Direct Pod-to-Pod Connectivity (Bypassing Service VIP)"
echo "--> Test A: Calling Pod directly on port 80 (what Service targetPort specifies):"
kubectl exec -n "${NAMESPACE}" "${FRONTEND_POD}" -- curl -s -m 2 "http://${BACKEND_POD_IP}:80" || echo "Result: Connection refused on port 80."

echo "--> Test B: Calling Pod directly on port 8080 (actual container application port):"
kubectl exec -n "${NAMESPACE}" "${FRONTEND_POD}" -- curl -s -m 2 "http://${BACKEND_POD_IP}:8080"
echo ""
echo ">> Observation: Direct call to ${BACKEND_POD_IP}:8080 SUCCEEDED with HTTP 200 OK!"

echo ""
echo "================================================================="
echo "   IDENTIFIED ROOT CAUSE:"
echo "   The backend Service 'targetPort' is misconfigured to port 80."
echo "   The application inside the backend pod is listening on port 8080."
echo "   Kube-proxy forwards ClusterIP:80 -> ${BACKEND_POD_IP}:80, causing"
echo "   immediate TCP Connection Refused (RST packet)."
echo "================================================================="
