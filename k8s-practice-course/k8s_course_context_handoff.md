# Kubernetes Course Context Handoff

## Why this file exists
This is a compact handoff for continuing the same learning thread in a new chat when context expires.

## User intent and communication style
- Main goal: practical Kubernetes study support for a paid course.
- User prefers direct, technical explanations with "why/how under the hood".
- User wants official links for conceptual answers.
- User prefers troubleshooting via concrete commands and event-driven diagnosis.
- User uses informal language; direct tone is fine.

## Preferred command style in this environment
- Apply:
  - `proxychains4 kubectl apply -f <file> --insecure-skip-tls-verify --validate=false`
- Other kubectl commands:
  - `proxychains4 kubectl <command> --insecure-skip-tls-verify`

## Core topics already covered

### Kubernetes architecture and API workflow
- kubeconfig-based remote access.
- Client-side request path: validation, API group selection, request to API server.
- Server-side path: authn, authz (RBAC), admission, persistence in etcd, reconciliation loops.
- Control plane vs node components: API server, scheduler, controller-manager, kubelet.

### Workloads and lifecycle
- Pod vs Deployment vs ReplicaSet responsibilities.
- `kubectl create`, `kubectl run`, `kubectl apply`, and declarative workflow.
- Pod/container restart behavior and `restartPolicy` semantics.
- Job/CronJob behavior vs long-running controllers.

### Scheduling and placement
- `requests` vs `limits` and scheduler vs kubelet responsibility.
- Node selection and placement controls:
  - `nodeSelector`
  - `nodeAffinity` (`requiredDuringSchedulingIgnoredDuringExecution`, `preferred...`)
  - `podAntiAffinity` and `topologyKey`
- Taints/tolerations semantics (`NoSchedule`, `PreferNoSchedule`, `NoExecute`).
- `PriorityClass`, `globalDefault`, preemption, and signals in Events.
- PodDisruptionBudget practical usage.

### Networking
- Service model: ClusterIP, NodePort, LoadBalancer, ExternalName, Headless.
- DNS model:
  - `<service>.<namespace>.svc.cluster.local`
- EndpointSlices role in backend discovery.
- kube-proxy function (iptables/ipvs DNAT for Services).
- CNI role (pod IP + routing + policy enforcement in many plugins).
- NetworkPolicy placement in packet flow and CNI dependency.
- Ingress model:
  - Ingress object is config; controller is implementation.
  - Typical flow: Internet -> LB -> ingress controller -> Service -> Pod.
- Gateway API basics:
  - `GatewayClass`, `Gateway`, `HTTPRoute`
  - `allowedRoutes` namespace attachment logic.

### Security and identity
- Secrets basics and limitations.
- Better external-secret patterns (Vault/ESO discussion).
- ServiceAccount token mount behavior in pods.
- Why `bitnami/kubectl` in-cluster can auth without manual kubeconfig.

### Storage and stateful workloads
- Volumes (`emptyDir`, `projected`, ConfigMap, Secret).
- PV/PVC/StorageClass/CSI model.
- Access modes:
  - RWO, RWX, RWOP.
- StatefulSet identity and storage behavior:
  - stable pod names
  - per-ordinal PVC
  - headless Service relation via `serviceName`.
- DB-on-Kubernetes tradeoffs discussed (state, HA, storage guarantees, operational overhead).

### Observability and autoscaling
- `kubectl logs`, `describe`, Events as primary debugging tools.
- HPA and metrics-server relationship.
- `averageUtilization` interpreted against CPU requests.

### Extensibility and API management
- CRD and controller pattern:
  1) define CRD schema,
  2) run controller that reconciles custom resources,
  3) apply custom resources.
- Client-side vs server-side apply and field ownership behavior.

## Files touched/discussed during study
- `k8s-practice-course/sample.yaml`
- `k8s-practice-course/sample-service.yaml`
- `k8s-practice-course/external-name.yaml`
- `k8s-practice-course/busybox.yaml`
- `k8s-practice-course/issuer.yaml`
- `k8s-practice-course/resource-quota.yaml`
- `k8s-practice-course/pgsql.yaml`
- `k8s-practice-course/limitrange.yaml`
- `k8s-practice-course/bitnami-kubectl.yaml`
- `k8s-practice-course/api-gw.yaml`
- `k8s-practice-course/api-gw-app.yaml`

## Concrete troubleshooting history and fixes

### 1) `kubectl logs` usage typo
- Problem: used `kubectl get logs`.
- Fix: use `kubectl logs <pod>` (+ `-c <container>` if multi-container pod).

### 2) `busybox` CrashLoopBackOff
- Root cause: container command exited immediately.
- Fix: add long-running command (`sleep infinity`) in `busybox.yaml`.

### 3) StatefulSet update confusion (`pgsql`)
- Root cause: expected immediate pod replacement after apply.
- Notes: StatefulSet rolls by template hash changes and strategy; manual pod delete can force recreate.

### 4) Postgres startup crash with newer image
- Root cause: data directory mount mismatch for image behavior.
- Fix in file: changed mount from `/var/lib/postgresql/data` to `/var/lib/postgresql`.

### 5) Deployment schema error (`bitnami-kubectl.yaml`)
- Root cause: `serviceAccountName` placed at Deployment spec level.
- Fix: move to `spec.template.spec.serviceAccountName`.

### 6) Gateway creation forbidden
- Root cause: RBAC permissions missing for `Gateway` resources.
- Check path: verify with `kubectl auth can-i`.

### 7) `main-gateway-nginx` failed to create pods
- Symptom: `ReplicaFailure`, pods not created.
- Root cause: quota required memory for containers (`init`, `nginx`), but defaults were CPU-only.
- Fix: update `k8s-practice-course/limitrange.yaml` to include memory defaults and bounds.

### 8) CronJob deleted but completed pods remained
- Root cause: deleting CronJob stops future schedules, but existing Jobs/Pods remain.
- Cleanup pattern:
  - delete Jobs
  - delete completed Pods if needed
- Prevention:
  - set `successfulJobsHistoryLimit` and `failedJobsHistoryLimit`
  - optionally use `ttlSecondsAfterFinished` for Jobs.

## Current known state near handoff
- `limitrange.yaml` now includes both CPU and memory default request/limit values.
- User recently hit CronJob leftovers (`Completed` pods) after deleting CronJob and asked cleanup.

## Working assumptions for next chat
- Keep explanations practical and tied to real cluster behavior.
- Always provide trusted official links when explaining concepts.
- Prefer command examples in user's proxy/insecure-tls format.
- For troubleshooting, start with:
  1) object status,
  2) `describe` + Events,
  3) quotas/limits/rbac/admission checks.

