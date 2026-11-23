# 5-Minute Video Recording Walkthrough Script

> **Video Duration Target**: 4 to 5 minutes  
> **Platform Recommendation**: [Loom](https://www.loom.com/) or OBS Studio / Screen Recorder.  
> **What to Record**: Your screen showing a split terminal (or clean terminal) with Kind cluster and VS Code / Markdown editor.

---

### [00:00 - 00:45] Phase 1: Introduction & Environment Setup
**What to show on screen**: Terminal showing `kind get clusters`, `kubectl get nodes`, `kubectl get pods -n imesh-demo`.

**Script (What to say)**:
> *"Hi everyone, my name is Vansh Pratap Singh. Today, I'm presenting my network troubleshooting assignment for the Junior Kubernetes Support Engineer position at IMESH.*
>
> *For this assignment, I have set up a local Kubernetes cluster using Kind running Kubernetes v1.32. Inside the cluster, under the `imesh-demo` namespace, I have deployed a three-tier microservice architecture:*
> 1. *A **Client pod** used for driving synthetic traffic.*
> 2. *A **Frontend workload** running NGINX as a reverse proxy, listening on port 80.*
> 3. *A **Backend microservice** running an HTTP echo server that returns application responses.*
>
> *Under normal baseline conditions, client communicates to frontend, and frontend proxies requests to backend seamlessly. Now, let's inspect the reported incident."*

---

### [00:45 - 01:45] Phase 2: Demonstrating the Symptom
**What to show on screen**: Run the failing curl commands:
```bash
# 1. Direct call to frontend works:
kubectl exec -n imesh-demo deployment/client -- curl -s http://frontend/

# 2. Call to backend via frontend fails:
kubectl exec -n imesh-demo deployment/client -- curl -i http://frontend/backend

# 3. Direct call from frontend to backend fails:
kubectl exec -n imesh-demo deployment/frontend -- curl -v http://backend:80
```

**Script (What to say)**:
> *"Here is the problem reported in the ticket:*
> *When our client pod makes a request to `http://frontend/`, we get an immediate HTTP 200 OK — frontend is healthy.*
>
> *However, when the client attempts to reach the backend through the frontend proxy at `/backend`, we receive an **HTTP 502 Bad Gateway**.*
>
> *To isolate whether this is an NGINX proxy configuration error or an inter-pod networking failure, I exec into the frontend container and curl the backend service directly on port 80.*
> *As you can see, the connection is immediately refused with `curl: (7) Failed to connect to backend port 80: Connection refused`. Now let's troubleshoot."*

---

### [01:45 - 03:00] Phase 3: Investigation & Diagnostic Steps
**What to show on screen**: Run the diagnostic commands sequentially:
```bash
# Step 1: DNS resolution
kubectl exec -n imesh-demo deployment/frontend -- nslookup backend.imesh-demo.svc.cluster.local

# Step 2: Service & Endpoints
kubectl get svc backend -n imesh-demo -o wide
kubectl get endpoints backend -n imesh-demo

# Step 3: Pod details
kubectl get pods -n imesh-demo -l app=backend -o wide
kubectl describe pod -n imesh-demo -l app=backend | grep -E 'Port:|State:'

# Step 4: Direct Pod IP test
BACKEND_IP=$(kubectl get pod -n imesh-demo -l app=backend -o jsonpath='{.items[0].status.podIP}')
kubectl exec -n imesh-demo deployment/frontend -- curl -s http://$BACKEND_IP:8080
```

**Script (What to say)**:
> *"As a support engineer, I follow a structured diagnostic workflow: Observe, Investigate, Identify, Fix, and Verify.*
>
> *First, I check Service Discovery. Running `nslookup backend`, CoreDNS promptly resolves the service name to the ClusterIP `10.96.212.168`. So DNS is completely healthy.*
>
> *Second, I check the Kubernetes Service and Endpoints. Running `kubectl get endpoints backend`, we see that the backend pod IP is registered, pointing to `10.244.0.5:80`.*
>
> *Third, I check the backend pod itself. The pod is in `Running` state and healthy. But notice in `kubectl describe pod` that the container specifies `Port: 8080/TCP`.*
>
> *To test if the pod is reachable directly over CNI without going through the Service ClusterIP, I curl the Pod IP directly on port 8080.*
> *Look at that: `http://10.244.0.5:8080` succeeds immediately with an HTTP 200 OK!*
> *This confirms that the pod itself is running and healthy, but traffic through the Service VIP is failing."*

---

### [03:00 - 03:45] Phase 4: Root Cause Explanation
**What to show on screen**: Open `manifests/05-backend-service-broken.yaml` or show `diff`.

**Script (What to say)**:
> *"Here is the Root Cause:*
> *In Kubernetes, kube-proxy manages Netfilter iptables rules that translate the Service ClusterIP port to the Pod's targetPort.*
>
> *In our backend Service manifest, `targetPort` was mistakenly configured to port `80`. However, the backend application container is listening on port `8080`.*
>
> *When traffic hit the Service VIP, kube-proxy routed the packets to `<Pod-IP>:80`. Because no process was listening on socket 80 inside the container network namespace, the Linux kernel network stack immediately responded with a TCP `RST`, resulting in `Connection refused` and the frontend returning `502 Bad Gateway`."*

---

### [03:45 - 04:45] Phase 5: Resolution & Verification
**What to show on screen**: Apply the fix and run `./scripts/06-verify.sh`:
```bash
# Apply fix:
kubectl apply -f manifests/06-backend-service-fixed.yaml

# Verify endpoints:
kubectl get endpoints backend -n imesh-demo

# Verify end-to-end:
./scripts/06-verify.sh
```

**Script (What to say)**:
> *"To fix this issue, we update `targetPort` in the backend Service from `80` to `8080` and apply the manifest.*
>
> *Checking `kubectl get endpoints backend`, the endpoint is now correctly registered as `10.244.0.5:8080`.*
>
> *Now let's run our verification script:*
> 1. *Direct call from frontend to backend Service on port 80: HTTP 200 OK.*
> 2. *Direct call from client to frontend: HTTP 200 OK.*
> 3. *Full end-to-end proxy call from client through frontend to backend: HTTP 200 OK.*
>
> *All synthetic traffic is passing, and full network connectivity is restored.*
> *Thank you for your time, and I look forward to contributing to IMESH!"*
