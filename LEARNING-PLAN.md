# Kubernetes Learning Plan — First 10 Topics

A step-by-step plan to master Kubernetes. Edit this file as we progress or adjust the plan.

---

## 1. Containers & Container Runtime Fundamentals

→ **Notes & tasks:** [01-Containers_and_runtime.md](01-Containers_and_runtime.md)

**Why first:** K8s schedules and runs containers; weak foundations here will slow you down everywhere.

- **Focus:** Image layers, Dockerfile best practices, multi-stage builds, registries, `containerd`/CRI-O vs Docker, rootless containers, image signing/scanning.
- **Practice:**
  - Build a minimal app image (multi-stage), push to a registry, run with `containerd` (e.g. `ctr`/`nerdctl`).
  - Scan images (e.g. Trivy).

---

## 2. Kubernetes Architecture & Control Plane

→ **Notes & tasks:** [02-Architecture_and_control_plane.md](02-Architecture_and_control_plane.md)

**Why:** You need a clear mental model of components and data flow.

- **Focus:** API server, etcd, scheduler, controller manager, kubelet, kube-proxy; how a `kubectl` command flows; HA (API server + etcd + control plane nodes).
- **Practice:**
  - Run a local cluster (minikube/kind/k3d), inspect components, describe nodes, check control-plane static pods.
  - Draw the architecture from memory.

---

## 3. Pods, Labels, Selectors, Namespaces

**Why:** Pods are the unit of deployment; labels and namespaces are how you organize and select everything.

- **Focus:** Pod spec (containers, init containers, lifecycle hooks, probes), resource requests/limits, label conventions, selectors, namespace isolation and quotas.
- **Practice:**
  - Deploy a multi-container pod (e.g. app + sidecar), use labels/selectors for tiers (e.g. `env=prod`, `team=backend`).
  - Set namespace ResourceQuota and LimitRange.

---

## 4. Workloads: Deployments, ReplicaSets, DaemonSets, StatefulSets, Jobs/CronJobs

**Why:** These are how you run real applications at scale.

- **Focus:** Rolling vs recreate strategy, readiness vs liveness, scaling (manual and HPA), DaemonSets for node-level agents, StatefulSet identity and storage, Job backoff and completions.
- **Practice:**
  - Deploy an app with Deployment (rolling update, rollback).
  - Run a DaemonSet (e.g. node-exporter).
  - Run a StatefulSet with PVCs.
  - Run a Job and a CronJob.

---

## 5. Services & Networking (ClusterIP, NodePort, LoadBalancer, Ingress)

**Why:** Services and Ingress are how traffic reaches your workloads.

- **Focus:** Service types and when to use each, kube-proxy (iptables/IPVS), Endpoints, headless services, Ingress controllers (e.g. NGINX), TLS termination.
- **Practice:**
  - Expose a Deployment with ClusterIP, then NodePort, then Ingress with hostname and TLS (e.g. cert-manager + Let's Encrypt).
  - Trace traffic: Ingress → Service → Pod.

---

## 6. Storage: Volumes, PersistentVolumes, PersistentVolumeClaims, StorageClass

**Why:** Stateful and config-heavy apps depend on this model.

- **Focus:** Volume types (emptyDir, configMap, secret, PVC), PV/PVC lifecycle, StorageClass and provisioners, volume expansion, snapshot/restore basics.
- **Practice:**
  - Bind a PVC to a Deployment.
  - Use ConfigMap and Secret as volumes.
  - Switch StorageClasses (e.g. local-path vs default), resize a PVC.

---

## 7. ConfigMaps & Secrets (and External Secret Management)

**Why:** Configuration and credentials without baking them into images.

- **Focus:** ConfigMap/Secret as env vs volume, immutability, encryption at rest, External Secrets Operator or Sealed Secrets for GitOps.
- **Practice:**
  - Externalize app config via ConfigMap, inject DB credentials via Secret.
  - (Optional) Integrate one external secret store and deploy a secret from it.

---

## 8. Security: RBAC, ServiceAccounts, Pod Security (PSA), Network Policies

**Why:** Production clusters need least-privilege and isolation.

- **Focus:** Role/ClusterRole, RoleBinding/ClusterRoleBinding, default ServiceAccount, Pod security standards (restricted/baseline), NetworkPolicy for ingress/egress.
- **Practice:**
  - Create a Role that can only list pods in one namespace, bind to a ServiceAccount; run a pod with that SA.
  - Enforce restricted PSA in a namespace.
  - Isolate two namespaces with NetworkPolicies.

---

## 9. Observability: Metrics, Logging, Tracing (and Autoscaling Basics)

**Why:** You need to see what’s running and how it behaves before tuning.

- **Focus:** Metrics server, Prometheus + ServiceMonitor (or equivalent), HPA/VPA on metrics, centralized logging (e.g. Loki/EFK), tracing (e.g. Jaeger), health and SLOs.
- **Practice:**
  - Install metrics-server, add HPA to a Deployment.
  - Deploy Prometheus (or use existing), scrape pod metrics.
  - Send app logs to a log backend; optionally add tracing and correlate with logs.

---

## 10. Helm, GitOps (Argo CD / Flux), and Deployment Strategies

**Why:** Real-world K8s is managed via charts and Git as source of truth.

- **Focus:** Helm charts (structure, values, hooks), GitOps flow (Git → diff → apply), Argo CD or Flux basics, blue/green or canary with K8s/Ingress.
- **Practice:**
  - Package your app as a Helm chart (values for dev/staging/prod).
  - Install Argo CD or Flux, point at a repo, change Git and watch sync.
  - Implement a simple canary (two Deployments + Ingress/service split).

---

## Progress (optional)

| # | Topic                               | Status   | Notes |
|---|-------------------------------------|----------|--------|
| 1 | Containers & runtime                | done | 01-Containers_and_runtime.md |
| 2 | Architecture & control plane        | done | 02-Architecture_and_control_plane.md — final interview 8.2/10 |
| 3 | Pods, labels, namespaces            | pending  |       |
| 4 | Workloads                           | pending  |       |
| 5 | Services & networking               | pending  |       |
| 6 | Storage                             | pending  |       |
| 7 | ConfigMaps & Secrets                | pending  |       |
| 8 | Security                            | pending  |       |
| 9 | Observability                       | pending  |       |
|10 | Helm, GitOps, deployment strategies | pending  |       |

*Status: `pending` → `in progress` → `done`*

---

## Next 10 (after this set)

- Operator pattern, CRDs
- Multi-cluster
- Service mesh (Istio/Linkerd)
- Policy engines (OPA/Gatekeeper)
- Advanced scheduling (taints/tolerations, affinity, topology spread)
- *(to be refined)*
