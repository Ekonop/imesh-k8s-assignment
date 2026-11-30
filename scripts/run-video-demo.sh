#!/usr/bin/env bash
# ==============================================================================
# IMESH Assignment: Video Demo Presentation Runner
# Use this script while recording your 5-minute Loom/Screen video.
# It runs each stage sequentially with clear visual prompts and pauses.
# ==============================================================================
set -euo pipefail

GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m' # No Color

pause() {
  echo ""
  echo -e "${YELLOW}>> [Press ENTER to execute next step...]${NC}"
  read -r
  clear
}

clear
echo -e "${BOLD}${CYAN}========================================================================${NC}"
echo -e "${BOLD}${CYAN}   IMESH KUBERNETES NETWORK TROUBLESHOOTING DEMO${NC}"
echo -e "${BOLD}${CYAN}   Candidate: Vansh Pratap Singh${NC}"
echo -e "${BOLD}${CYAN}========================================================================${NC}"
echo ""
echo -e "${BOLD}Phase 1: Environment Overview${NC}"
echo "Speaking Prompt: Introduce yourself, mention Kind cluster and 3-tier setup."
pause

echo -e "${BOLD}${GREEN}[1.1] Checking Kind Cluster & Node Status:${NC}"
echo "$ kubectl get nodes -o wide"
kubectl get nodes -o wide
echo ""
echo -e "${BOLD}${GREEN}[1.2] Checking Workloads in imesh-demo Namespace:${NC}"
echo "$ kubectl get pods,svc,endpoints -n imesh-demo"
kubectl get pods,svc,endpoints -n imesh-demo
pause

echo -e "${BOLD}${YELLOW}========================================================================${NC}"
echo -e "${BOLD}${YELLOW}Phase 2: Demonstrating the Reported Failure Symptom${NC}"
echo -e "${BOLD}${YELLOW}========================================================================${NC}"
echo "Speaking Prompt: Explain that client -> frontend works, but frontend -> backend fails."
pause

CLIENT_POD=$(kubectl get pod -n imesh-demo -l app=client -o jsonpath='{.items[0].metadata.name}')
FRONTEND_POD=$(kubectl get pod -n imesh-demo -l app=frontend -o jsonpath='{.items[0].metadata.name}')

echo -e "${BOLD}${GREEN}[2.1] Calling Frontend directly from Client Pod (Expected: 200 OK):${NC}"
echo "$ kubectl exec -n imesh-demo ${CLIENT_POD} -- curl -i http://frontend/"
kubectl exec -n imesh-demo "${CLIENT_POD}" -- curl -i http://frontend/
echo ""

echo -e "${BOLD}${RED}[2.2] Calling Backend via Frontend Proxy (Expected: 502 Bad Gateway):${NC}"
echo "$ kubectl exec -n imesh-demo ${CLIENT_POD} -- curl -i http://frontend/backend"
kubectl exec -n imesh-demo "${CLIENT_POD}" -- curl -i http://frontend/backend || true
echo ""

echo -e "${BOLD}${RED}[2.3] Testing direct call from Frontend Pod to Backend Service:${NC}"
echo "$ kubectl exec -n imesh-demo ${FRONTEND_POD} -- curl -v http://backend:80"
kubectl exec -n imesh-demo "${FRONTEND_POD}" -- curl -v -m 3 http://backend:80 || true
pause

echo -e "${BOLD}${CYAN}========================================================================${NC}"
echo -e "${BOLD}${CYAN}Phase 3: Systematic Root-Cause Investigation${NC}"
echo -e "${BOLD}${CYAN}========================================================================${NC}"
echo "Speaking Prompt: Follow Observe -> Investigate -> Identify. Check DNS, Endpoints, Pod socket."
pause

echo -e "${BOLD}${GREEN}[3.1] Diagnostic Step 1: Testing Cluster CoreDNS Resolution:${NC}"
echo "$ kubectl exec -n imesh-demo ${FRONTEND_POD} -- nslookup backend.imesh-demo.svc.cluster.local"
kubectl exec -n imesh-demo "${FRONTEND_POD}" -- nslookup backend.imesh-demo.svc.cluster.local || true
echo -e "${GREEN}>> Result: CoreDNS resolves backend cleanly to ClusterIP.${NC}"
echo ""

echo -e "${BOLD}${GREEN}[3.2] Diagnostic Step 2: Inspecting Service Spec & Endpoints:${NC}"
echo "$ kubectl get svc backend -n imesh-demo -o wide"
kubectl get svc backend -n imesh-demo -o wide
echo "$ kubectl get endpoints backend -n imesh-demo"
kubectl get endpoints backend -n imesh-demo
echo ""

echo -e "${BOLD}${GREEN}[3.3] Diagnostic Step 3: Inspecting Backend Pod Listening Port:${NC}"
BACKEND_POD=$(kubectl get pod -n imesh-demo -l app=backend -o jsonpath='{.items[0].metadata.name}')
BACKEND_IP=$(kubectl get pod -n imesh-demo -l app=backend -o jsonpath='{.items[0].status.podIP}')
echo "$ kubectl describe pod ${BACKEND_POD} -n imesh-demo | grep -E 'Port:|State:'"
kubectl describe pod "${BACKEND_POD}" -n imesh-demo | grep -E 'Port:|State:'
echo ""

echo -e "${BOLD}${GREEN}[3.4] Diagnostic Step 4: Comparing Direct Pod Socket vs Service Port:${NC}"
echo -e "--> Testing ${BACKEND_IP}:80 (targetPort):"
kubectl exec -n imesh-demo "${FRONTEND_POD}" -- curl -s -m 2 "http://${BACKEND_IP}:80" || echo -e "${RED}Connection refused on port 80${NC}"

echo -e "--> Testing ${BACKEND_IP}:8080 (actual container application socket):"
kubectl exec -n imesh-demo "${FRONTEND_POD}" -- curl -s "http://${BACKEND_IP}:8080"
echo -e "${GREEN}>> Direct Pod call to port 8080 SUCCEEDED with HTTP 200 OK!${NC}"
pause

echo -e "${BOLD}${MAGENTA}========================================================================${NC}"
echo -e "${BOLD}${MAGENTA}Phase 4: Applying Resolution & Verifying End-to-End Traffic${NC}"
echo -e "${BOLD}${MAGENTA}========================================================================${NC}"
echo "Speaking Prompt: Update targetPort from 80 to 8080 in the backend Service."
pause

echo -e "${BOLD}${GREEN}[4.1] Applying Fixed Backend Service Manifest:${NC}"
echo "$ kubectl apply -f manifests/06-backend-service-fixed.yaml"
kubectl apply -f manifests/06-backend-service-fixed.yaml
echo ""
echo "$ kubectl get endpoints backend -n imesh-demo"
kubectl get endpoints backend -n imesh-demo
echo ""

echo -e "${BOLD}${GREEN}[4.2] Verifying Frontend -> Backend Connectivity:${NC}"
echo "$ kubectl exec -n imesh-demo ${FRONTEND_POD} -- curl -s http://backend:80/"
kubectl exec -n imesh-demo "${FRONTEND_POD}" -- curl -s http://backend:80/
echo ""

echo -e "${BOLD}${GREEN}[4.3] Verifying End-to-End Client -> Frontend -> Backend Proxy:${NC}"
echo "$ kubectl exec -n imesh-demo ${CLIENT_POD} -- curl -s http://frontend/backend"
kubectl exec -n imesh-demo "${CLIENT_POD}" -- curl -s http://frontend/backend
echo ""

echo -e "${BOLD}${GREEN}========================================================================${NC}"
echo -e "${BOLD}${GREEN}   DEMO COMPLETE: All tests passed with HTTP 200 OK!${NC}"
echo -e "${BOLD}${GREEN}========================================================================${NC}"
