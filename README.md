# Kubernetes Network Troubleshooting Assignment — IMESH

> **Candidate**: Vansh Pratap Singh  
> **Role Applied**: Junior Kubernetes Support Engineer (Work From Office, Bhubaneswar)  
> **Submission Email**: `careers@imesh.ai`  
> **Subject Line**: `Network_Support_FTE_Assignment`  

---

## 1. Scenario & Architecture

This repository contains the reproduction, structured investigation, root-cause analysis, and verified resolution for an inter-service connectivity issue inside a Kubernetes cluster (**Kind**).

### Workload Topology
```
[ Client Pod ] ──(HTTP)──> [ Frontend Pod (NGINX) ] ──(ClusterIP Service)──> [ Backend Pod (HTTP Echo) ]
```

- **Client**: Debugging workload (`curlimages/curl`) that queries frontend services.
- **Frontend**: NGINX reverse-proxy exposing port `80`, routing `/` (local health) and `/backend` (proxied to `http://backend:80/`).
- **Backend**: Microservice (`hashicorp/http-echo`) listening natively on port `8080`.

---

## 2. Symptom: What Was Failing?

Initial reports indicated:
- `client -> frontend` was **WORKING** (`HTTP 200 OK`).
- `frontend -> backend` was **NOT WORKING** (`HTTP 502 Bad Gateway` from frontend, or `Connection refused` when called directly).

### Reproduction Output
When invoking the backend endpoint via the frontend proxy from the client:
```bash
$ kubectl exec -n imesh-demo deployment/client -- curl -i http://frontend/backend
HTTP/1.1 502 Bad Gateway
Server: nginx/1.27.4
Content-Type: text/html
Connection: close
```
Direct call from the frontend pod to the backend service:
```bash
$ kubectl exec -n imesh-demo deployment/frontend -- curl -v http://backend:80
* Trying 10.96.140.22:80...
* connect to 10.96.140.22 port 80 failed: Connection refused
* Failed to connect to backend port 80: Connection refused
* Closing connection 0
curl: (7) Failed to connect to backend port 80: Connection refused
```

---

## 3. Investigation: Step-by-Step Diagnostic Process

Following the standard Support Engineering lifecycle (**Observe ➔ Investigate ➔ Identify ➔ Fix ➔ Verify**), the following commands were executed:

### Step 1: CoreDNS Service Resolution
```bash
kubectl exec -n imesh-demo deployment/frontend -- nslookup backend
```
**Observation**: CoreDNS successfully returned the ClusterIP (`10.96.140.22`) for `backend.imesh-demo.svc.cluster.local`. DNS is functioning as expected.

### Step 2: Service Definition & Endpoints Inspection
```bash
kubectl get svc backend -n imesh-demo -o wide
kubectl get endpoints backend -n imesh-demo
```
**Observation**:
- Service Type: `ClusterIP`
- Port exposed: `80/TCP`
- Endpoints: `10.244.0.5:80`
- The endpoint controller registered the backend pod IP (`10.244.0.5`), but routed to port `80`.

### Step 3: Pod Status & Container Configuration
```bash
kubectl get pods -n imesh-demo -l app=backend -o wide
kubectl describe pod -n imesh-demo -l app=backend | grep -E 'Port:|State:|Args:'
```
**Observation**:
- Pod status is `Running` (1/1 ready).
- Container arguments show: `-listen=:8080`.
- The container declared `containerPort: 8080`.

### Step 4: Direct Pod-to-Pod Connectivity Test (Bypassing Service VIP)
```bash
# Test A: Calling the Pod IP on port 80 (where Service routes):
kubectl exec -n imesh-demo deployment/frontend -- curl -m 2 http://10.244.0.5:80
# Output: curl: (7) Failed to connect to 10.244.0.5 port 80: Connection refused

# Test B: Calling the Pod IP on port 8080 (where application listens):
kubectl exec -n imesh-demo deployment/frontend -- curl -s http://10.244.0.5:8080
# Output: Backend Service: Request Processed Successfully (HTTP 200 OK)
```

---

## 4. Root Cause

### Technical Breakdown:
1. **TargetPort Misconfiguration**:
   The `backend` Service was defined with:
   ```yaml
   ports:
     - port: 80
       targetPort: 80 # <-- INCORRECT
   ```
2. **Kube-Proxy & Netfilter (iptables) Behavior**:
   In Kubernetes, the Service `port` (`80`) is mapped to `targetPort` via kube-proxy Netfilter/iptables rules. Because `targetPort` was set to `80`, kube-proxy translated requests arriving at `ClusterIP:80` to destination `<Pod-IP>:80`.
3. **TCP Reset**:
   The Go microservice inside the container was actively listening on socket `0.0.0.0:8080`. When TCP SYN packets arrived on port `80`, the Linux kernel network stack immediately returned a TCP `RST` (Connection Refused).
4. **Why the Pod Was Directly Reachable**:
   Bypassing the Service ClusterIP and connecting directly to `10.244.0.5:8080` succeeded immediately, proving that:
   - CNI Pod-to-Pod routing is intact.
   - The application container is healthy and functional.
   - The failure strictly resided in the Service Layer port translation.

---

## 5. Resolution: What Was Changed?

Updated `manifests/06-backend-service-fixed.yaml` to route `targetPort` to `8080`:

```diff
 apiVersion: v1
 kind: Service
 metadata:
   name: backend
   namespace: imesh-demo
 spec:
   type: ClusterIP
   selector:
     app: backend
   ports:
     - name: http
       protocol: TCP
       port: 80
-      targetPort: 80
+      targetPort: 8080
```

Apply the fix:
```bash
kubectl apply -f manifests/06-backend-service-fixed.yaml
```

---

## 6. Verification: Confirming the Fix

### 1. Inspect Updated Endpoints
```bash
$ kubectl get endpoints backend -n imesh-demo
NAME      ENDPOINTS           AGE
backend   10.244.0.5:8080     8m
```

### 2. Verify Frontend -> Backend Communication
```bash
$ kubectl exec -n imesh-demo deployment/frontend -- curl -s http://backend:80/
Backend Service: Request Processed Successfully (HTTP 200 OK)
```

### 3. Verify End-to-End Client -> Frontend -> Backend Flow
```bash
$ kubectl exec -n imesh-demo deployment/client -- curl -s http://frontend/backend
Backend Service: Request Processed Successfully (HTTP 200 OK)
```

### Summary of Verification Status:
| Traffic Path | Status | Response |
| :--- | :--- | :--- |
| `client -> frontend` | **PASSED** | `Frontend is Healthy (HTTP 200 OK)` |
| `frontend -> backend` | **PASSED** | `Backend Service: Request Processed Successfully (HTTP 200 OK)` |
| `client -> frontend -> backend` | **PASSED** | `HTTP 200 OK (Full Proxy Chain Restored)` |

---

## 7. How to Reproduce Locally

### Prerequisites
- [Kind](https://kind.sigs.k8s.io/) or Minikube
- `kubectl`

### Steps
```bash
# 1. Setup local Kind cluster
./scripts/01-setup-cluster.sh

# 2. Deploy baseline workloads
./scripts/02-deploy-working.sh

# 3. Inject the networking failure
./scripts/03-inject-failure.sh

# 4. Run automated diagnostic investigation
./scripts/04-troubleshoot.sh

# 5. Apply the resolution
./scripts/05-apply-fix.sh

# 6. Verify end-to-end recovery
./scripts/06-verify.sh
```

---

## 8. Screen Recording Walkthrough (5-Minute Video)

A comprehensive 5-minute video walkthrough demonstrating the cluster environment, live issue reproduction, diagnostic commands, and verified fix is recorded and linked below:
- **Video Link**: `[INSERT LOOM / DRIVE URL HERE]`
- **Video Guide Script**: See [VIDEO_SCRIPT.md](./VIDEO_SCRIPT.md) for the exact step-by-step recording transcript.
