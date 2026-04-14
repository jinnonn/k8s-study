# Topic 2: Kubernetes Architecture & Control Plane

**Status:** In progress  
**Focus:** Control plane components, data flow, how `kubectl` works, HA basics.

**Quiz sections:** All quizzes live under **Quizzes (grouped by sub-topic)** at the end of the file, in sub-topic number order (Sub-topic 1 attempt → Sub-topic 1 follow-up → Sub-topic 2, …). Each block is titled `Quiz — Sub-topic N: <full title> — attempt #… / follow-up #… (reviewed)`.

---

## Pre-topic questions (answer before starting)

Use these to check you have enough context. If something is unclear, note it and cover it in the theory.

1. **Containers:** What is the role of the **container runtime** (e.g. containerd) on a Kubernetes node? Who tells it what to run?
2. **Client–server:** When you run `kubectl get pods`, does kubectl talk directly to the nodes where pods run, or to a central service?
3. **State:** Where do you think Kubernetes stores the desired state (e.g. “I want 3 replicas of this Deployment”) so that it can keep reconciling the actual state toward it?
4. **Nodes:** What is the difference between a **control plane node** and a **worker node** in one sentence?

*Answers / notes:*
- *1:* … Kubelet tells containerd what to run, so the role of CRI is to manage containers for Pods.  
  *(Mostly correct.)* Runtime handles container lifecycle via CRI. Nuance: Pod networking in Kubernetes is provided by CNI plugins, and storage attach/mount flows through kubelet + CSI.
- *2:* … kubectl talks to kube-apiserver, not directly to a node. API server returns object data to clients; kubelet reports node/pod status back to API server; API server persists state in etcd.  
  *(Correct.)*
- *3:* … etcd is the source of truth, and API server persists/reads cluster state there.  
  *(Correct for upstream Kubernetes.)* Nuance: standard Kubernetes control plane uses etcd as backing store; some distros may offer custom alternatives.
- *4:* … Control plane nodes run control-plane components (API server, scheduler, controller-manager, etcd). Worker nodes primarily run workloads with kubelet + kube-proxy + runtime.  
  *(Correct for production intent.)* Nuance: kubelet runs on control-plane nodes too; mixed-role nodes are technically possible but not typical production design.

---

## Sub-topic 1: Control plane vs worker nodes

**Theory:**  
A cluster has two kinds of nodes:

- **Control plane (master) nodes** run the cluster “brain”: API server, scheduler, controller manager, and (usually) etcd. They do not run user workloads by default.
- **Worker nodes** run the **kubelet** and **kube-proxy**, and the container runtime. Pods (your apps) run here.

The **control plane** makes decisions; **workers** execute them. All communication from clients (kubectl) and from workers goes to the **API server**; nothing talks directly to etcd or the scheduler from outside.

**Source:** [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/).

---

## Sub-topic 2: API server (kube-apiserver)

**Theory:**  
The API server is the **front door** of the cluster. It:

- Exposes the **Kubernetes API** (REST, over HTTPS).
- Validates and persists **all** create/update/delete requests for objects (Pods, Services, Deployments, etc.).
- Is the **only** component that talks to **etcd** (reads and writes cluster state).
- Serves **watch** streams so controllers and kubelets can react to changes.

So: every `kubectl` command, every controller, every kubelet goes through the API server. It does not run your containers; it only manages declarative state and auth/authz.

**Source:** [Kubernetes Components — kube-apiserver](https://kubernetes.io/docs/concepts/overview/components/#kube-apiserver), [kube-apiserver](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/).

---

## Sub-topic 3: etcd

**Theory:**  
etcd is a **consistent, highly available key-value store** used as Kubernetes’ **backing store** for all cluster data (objects, state). Only the **API server** talks to etcd; no other component accesses it directly. So: desired state and current metadata live in etcd; the API server is the single reader/writer. For HA, etcd is typically run as a cluster (odd number of nodes, e.g. 3). Backing up etcd is critical for disaster recovery.

**Source:** [Kubernetes Components — etcd](https://kubernetes.io/docs/concepts/overview/components/#etcd).

---

## Sub-topic 4: Scheduler (kube-scheduler)

**Theory:**  
The scheduler watches for **Pods** that have no **nodeName** (unscheduled). It chooses a **node** for each such Pod based on resource requests, affinity/anti-affinity, taints/tolerations, etc. It only **assigns** the node (writes `nodeName` into the Pod spec via the API server); it does not start containers. The **kubelet** on the chosen node then sees the Pod and runs it.

**Source:** [Kubernetes Components — kube-scheduler](https://kubernetes.io/docs/concepts/overview/components/#kube-scheduler), [Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/).

---

## Sub-topic 5: Controller manager (kube-controller-manager)

**Theory:**  
The controller manager runs **controllers** that reconcile desired state (from API/etcd) with actual state. Examples: ReplicationController keeps Pod counts correct; Node controller reacts to node failures; Endpoints controller updates Endpoints for Services. Each controller watches the API server (and sometimes local state) and issues create/update/delete calls back to the API server. They do not talk to nodes or run containers directly.

**Source:** [Kubernetes Components — kube-controller-manager](https://kubernetes.io/docs/concepts/overview/components/#kube-controller-manager), [Controllers](https://kubernetes.io/docs/concepts/architecture/controllers/).

---

## Sub-topic 6: Kubelet

**Theory:**  
The kubelet is the **node agent** that runs on **every** node (control plane and workers). It:

- Registers the node with the API server.
- Watches for **PodSpecs** assigned to its node (by the scheduler).
- Ensures the containers for those Pods are running (talks to the **container runtime** via CRI).
- Reports Pod and node status back to the API server.
- Can run **static Pods** (e.g. control plane components) from a local directory.

So: kubelet = “make sure the pods assigned to this node are running”; it uses the CRI (containerd, CRI-O, etc.) to create/start/stop containers.

**Source:** [Kubernetes Components — kubelet](https://kubernetes.io/docs/concepts/overview/components/#kubelet), [kubelet](https://kubernetes.io/docs/reference/command-line-tools-reference/kubelet/).

---

## Sub-topic 7: Kube-proxy

**Theory:**  
Kube-proxy runs on every node and implements the **Service** abstraction (virtual IP, load balancing to Pods). It configures **iptables** or **IPVS** rules so that traffic to a Service IP/port is forwarded to the correct backend Pods. It watches the API server for Service and Endpoints changes and updates the rules accordingly.

**Source:** [Kubernetes Components — kube-proxy](https://kubernetes.io/docs/concepts/overview/components/#kube-proxy).

---

## Sub-topic 8: How a `kubectl` command flows

**Theory:**  
Example: `kubectl get pods -n myns`.

1. **kubectl** reads your kubeconfig (cluster URL, credentials), sends an HTTPS **GET** request to the **API server** (e.g. `GET /api/v1/namespaces/myns/pods`).
2. **API server** checks auth (who are you?) and authz (are you allowed to list pods in that namespace?). It reads from **etcd** (or cache) and returns the list.
3. kubectl formats and prints the response.

Example: `kubectl create -f deployment.yaml`.

1. kubectl sends **POST** to the API server with the Deployment object.
2. API server validates it, writes to **etcd**.
3. **Controller manager** (e.g. Deployment controller) sees the new Deployment, creates a ReplicaSet, then the ReplicaSet controller creates Pod specs (no node yet).
4. **Scheduler** sees unscheduled Pods, assigns a node to each, updates Pod spec via API server.
5. **Kubelet** on the chosen node sees the Pod, pulls the image (via CRI), runs the containers.

So: **kubectl → API server → etcd** for reads/writes; **scheduler** assigns nodes; **kubelet** runs containers; **kube-proxy** handles Service traffic.

**Source:** [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/), [Communication between Nodes and the Control Plane](https://kubernetes.io/docs/concepts/architecture/control-plane-node-communication/).

---

## Sub-topic 9: High availability (HA) — short

**Theory:**  
For production, the control plane is often run in HA:

- **API server:** multiple replicas behind a load balancer; stateless, scale horizontally.
- **etcd:** cluster of 3 or 5 nodes; consensus protocol for consistency.
- **Scheduler / controller manager:** typically one **leader** per cluster (leader election); only the leader does work, so no duplicate decisions.

Worker nodes can be many; if one fails, kubelet stops reporting, and the control plane can reschedule Pods elsewhere.

**Source:** [Options for Highly Available Topology](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/ha-topology/), [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/).

---

## Practice tasks

### Task 1: Run a local cluster and list nodes

| | |
|---|---|
| **Initial conditions** | You have Docker (or another container runtime) and can install one of: minikube, kind, or k3d. No existing cluster required. |
| **Result to achieve** | A running cluster with at least one control plane node and one worker (or a single-node cluster showing both roles). You can run `kubectl get nodes` and see the node(s) in `Ready`. |
| **What to use** | Install **minikube** (`minikube start`) **or** **kind** (`kind create cluster`) **or** **k3d** (`k3d cluster create`). Configure `kubectl` to use the new cluster (usually automatic). Run `kubectl get nodes`, `kubectl cluster-info`. |

**Sources:** [Install Tools](https://kubernetes.io/docs/tasks/tools/), [minikube](https://minikube.sigs.k8s.io/docs/), [kind](https://kind.sigs.k8s.io/).

---

### Task 2: Inspect control plane components

| | |
|---|---|
| **Initial conditions** | A running local cluster (from Task 1). |
| **Result to achieve** | You have identified where the API server, scheduler, controller manager, and etcd run (e.g. as static Pods or system services), and you can list/describe them. |
| **What to use** | `kubectl get pods -n kube-system` (or `-A` and filter). For **kind** or **kubeadm**: control plane runs as **static Pods** in `kube-system` (e.g. `etcd-*`, `kube-apiserver-*`, `kube-scheduler-*`, `kube-controller-manager-*`). `kubectl describe node <control-plane-node>` to see node labels and conditions. Optional: `kubectl get componentstatuses` (deprecated but may still work) or check node status. |

**Source:** [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/), [Static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/).

---

### Task 3: Trace one `kubectl` command to the API server

| | |
|---|---|
| **Initial conditions** | A running cluster and `kubectl` configured. |
| **Result to achieve** | You see the HTTP request that `kubectl` sends to the API server for a simple command (e.g. `kubectl get pods`). |
| **What to use** | `kubectl get pods -v=6` or `-v=8` to increase verbosity and see the API request. Alternatively, `kubectl proxy` in one terminal, then `curl` the API (e.g. `curl http://127.0.0.1:8001/api/v1/namespaces/default/pods`) to mimic what kubectl does. |

**Source:** [kubectl reference](https://kubernetes.io/docs/reference/kubectl/), [API reference](https://kubernetes.io/docs/reference/kubernetes-api/).

---

### Task 4: Draw the architecture from memory

| | |
|---|---|
| **Initial conditions** | You have read the theory for all sub-topics above. |
| **Result to achieve** | A diagram (on paper or digital) showing: client (kubectl) → API server → etcd; API server ← → scheduler, controller manager; API server ← → kubelet (on each node); kubelet → CRI (containerd); kube-proxy on each node. No need for HA detail; focus on data flow for “create a Pod”. |
| **What to use** | Pencil and paper, or any diagram tool. Compare with [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/) diagram when done. |

**Source:** [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/).

---

## Post-topic questions (confirm completion)

Answer these without looking at the notes. If you can answer clearly, the topic is in good shape.

1. **Flow:** When you run `kubectl apply -f deployment.yaml`, which component first persists the Deployment? Which component assigns a node to the Pods? Which component actually starts the containers?
2. **API server:** Why does no component other than the API server talk to etcd?
3. **Kubelet:** What is the kubelet’s job in one sentence? Who tells the kubelet which Pods to run?
4. **Scheduler:** Does the scheduler start containers? What does it write into the Pod object?
5. **Diagram:** From memory, draw the path of a “create Pod” request from kubectl to running container (components only, no need for every step).

*Answers / notes:*
- *1:* …
- *2:* …
- *3:* …
- *4:* …
- *5:* …

---

## Quizzes (grouped by sub-topic)

All reviewed quiz blocks are ordered: **Sub-topic 1** (attempt, then follow-up), then **Sub-topic 2**, **Sub-topic 3**, **Sub-topic 4**, **Sub-topic 5**, etc.

---

## Quiz — Sub-topic 1: Control plane vs worker nodes — attempt #1 (reviewed)

### Questions and your answers + review

**Q1. If scheduler is down, what still works and what stops?**  
**Your answer:** Running Pods continue; new Pods / replacements are impacted.  
**Review:** **Correct (9/10).** Good production understanding. Nuance: unscheduled Pods stay `Pending` until scheduler returns.

**Q2. If kubelet is down on one worker node, what happens to running Pods, new Pods, and status?**  
**Your answer:** Running containers may keep running; node becomes ineligible; API server eventually marks/recreates elsewhere.  
**Review:** **Partial (7/10).**
- Running containers can continue for a while on that node.
- Node becomes `NotReady` after missed heartbeats.
- Pods are not instantly `Terminated`; they are considered unavailable/unreachable and then evicted/recreated by controllers on healthy nodes (for managed workloads like Deployments/StatefulSets).

**Q3. Can control-plane node run user workloads? Technical vs production answer.**  
**Your answer:** Yes technically; in production mostly avoid, except specific maintenance/monitoring use-cases.  
**Review:** **Correct (9/10).** Good split between technical and operational best practice.

**Q4. Source of truth for Pod state: kubelet or API server/etcd?**  
**Your answer:** etcd is source of truth, kubelet reports actual state, API server updates and reconciliation happens.  
**Review:** **Partial (7/10).**
- Desired and observed cluster state is persisted via API server in etcd.
- Kubelet reports node-local runtime status to API server.
- Reconciliation is done by control loops (controllers + scheduler + kubelet), not by API server “actively fixing” on its own.

**Q5. Worker node hard-crash: which components detect and reschedule (rough order)?**  
**Your answer:** Heartbeats stop -> node lifecycle logic -> grace/eviction -> scheduler places replacements.  
**Review:** **Correct (9/10).** Solid chain and order.

**Q6. "Worker node can’t run control-plane components" fundamental truth or design choice?**  
**Your answer:** Mostly operational design choice; defaults/taints enforce separation but can be changed.  
**Review:** **Correct (10/10).** Exactly right.

**Q7. Single-node labs: why workloads still run? What is changed?**  
**Your answer:** Control-plane taint is removed or workloads tolerate it.  
**Review:** **Correct (10/10).**

---

### Overall score

**8.7 / 10**

Strong practical understanding with good production instincts. Main gaps to tighten:

1. **Kubelet-down behavior details** (NotReady, unreachable, eviction/recreation timing).  
2. **Reconciliation ownership** (controllers/scheduler/kubelet loops vs API server role).

---

### What to read next (targeted)

- Kubernetes Components (roles of scheduler, controller-manager, kubelet, API server):  
  <https://kubernetes.io/docs/concepts/overview/components/>
- Node <-> control-plane communication and node heartbeat model:  
  <https://kubernetes.io/docs/concepts/architecture/control-plane-node-communication/>
- Node status and conditions (`Ready`, heartbeats/leases):  
  <https://kubernetes.io/docs/reference/node/node-status/>
- Controllers and reconciliation model:  
  <https://kubernetes.io/docs/concepts/architecture/controllers/>
- Taints and tolerations (control-plane taint behavior):  
  <https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/>

---

## Quiz — Sub-topic 1: Control plane vs worker nodes — follow-up #2 (reviewed)

**Q1 (kubectl apply flow):**  
**Your answer summary:** API server validates/stores; scheduler picks node; kubelet runs Pods.  
**Review:** **Partial (8/10).**
- Correct high-level sequence.
- Nuance: scheduler does **not** react to Deployment directly. Controllers do: Deployment controller -> ReplicaSet -> Pods. Scheduler only handles **unscheduled Pods**.

**Q2 (why only API server talks to etcd):**  
**Your answer summary:** Architecture + authn/authz boundary via API server.  
**Review:** **Correct (9/10).**
- Exactly: single authoritative API, validation/defaulting/admission, and consistent watch/update semantics.

**Q3 (node crash recovery path):**  
**Your answer summary:** node controller marks unhealthy, eviction after timeout, controllers recreate, scheduler places new Pods.  
**Review:** **Correct (9/10).**
- Good operational flow. Nuance: exact timings are configurable and not required to memorize.

### Score (follow-up)

**8.7 / 10**

### Decision

Topic 2 is in good shape. You can move forward. Keep one memory anchor:

- **Controllers create/update objects (including Pods),**
- **Scheduler binds unscheduled Pods to nodes,**
- **Kubelet makes assigned Pods real on the node.**

---

## Quiz — Sub-topic 2: API server (kube-apiserver) — attempt #1 (reviewed)

### Your answers + review

**Q1. What is API server beyond CRUD?**  
**Your answer summary:** validation/schema/authn/authz and safe accepted writes.  
**Review:** **Correct (9/10).** Strong answer.

**Q2. Write flow of object creation (short).**  
**Your answer summary:** POST -> authn -> authz -> mutate/admission -> validation -> defaulting -> conversion -> persist etcd.  
**Review:** **Mostly correct (8/10).** Good chain. Nuance: exact internal ordering has decode/conversion/defaulting/admission/validation stages; mutating and validating admission are distinct phases, then persistence.

**Q3. Why watch/cache matters?**  
**Your answer summary:** API server can notify controllers and avoid request storms.  
**Review:** **Correct (9/10).** Exactly.

**Q4. What happens if API server is down?**  
**Your answer summary:** existing Pods keep running; cluster control operations pause/paralyze until API server returns.  
**Review:** **Mostly correct (8/10).**
- Existing Pods and node-local processes continue.
- New scheduling/reconciliation and API writes/reads stop.
- Kubelet cannot report status while API server is down; updates resume when it returns.

**Q5. Why multiple API servers in HA?**  
**Your answer summary:** horizontal scaling + LB, one request handled by one instance.  
**Review:** **Correct (9/10).**

**Q6. Quota example (`resource-quota.yaml`) behavior?**  
**Your answer summary:** new objects can be rejected by quota checks once hard limits are hit.  
**Review:** **Correct (9/10).** Good practical example. Nuance: ResourceQuota is namespace-scoped and checked during admission; if limits exceeded, request is rejected (e.g. HTTP 403-like forbidden with quota message).

**Q7. Why `kubectl get pods -n a` works but `-n b` fails?**  
**Your answer summary:** permissions differ by namespace.  
**Review:** **Mostly correct (8/10).** Add precision: this is an **authorization** (RBAC) decision after authentication.

**Q8. Is API server just a dumb proxy?**  
**Your answer summary:** no, does RBAC, mutation, validation, schema/defaulting.  
**Review:** **Correct (9/10).**

---

### Score (Sub-topic 2 attempt #1)

**8.6 / 10**

### Gap fill (small)

1. Keep remembering **authn vs authz vs admission vs validation** as separate concerns.  
2. API server outage behavior: data-plane (existing traffic/processes) may keep flowing, control-plane reconciliation pauses.

### Suggested reading

- API server component overview:  
  <https://kubernetes.io/docs/concepts/overview/components/#kube-apiserver>
- API access control (authn/authz/admission):  
  <https://kubernetes.io/docs/reference/access-authn-authz/controlling-access/>
- Admission controllers:  
  <https://kubernetes.io/docs/reference/access-authn-authz/admission-controllers/>
- Resource quotas (admission enforcement):  
  <https://kubernetes.io/docs/concepts/policy/resource-quotas/>

---

## Quiz — Sub-topic 3: etcd — attempt #1 (reviewed)

### Your answers + review

**Q1. Direct etcd access vs API server**  
**Your answer:** Only API server; bypass loses admission and especially schema validation → corrupted etcd risk.  
**Review:** **Correct (9/10).** Exactly the architectural boundary. Nuance: etcd *could* be touched out-of-band by mistake; the damage is bypassing validation, versioning, and admission.

**Q2. 3-member etcd, 2 members gone**  
**Your answer:** Quorum lost (tolerates 1 failure); etcd stops new ops; recover by stopping API servers, remove failed members, add new ones one by one.  
**Review:** **Mostly correct (8/10).** Fault tolerance and “cluster read-only or unavailable” direction is right. Recovery steps vary by install (kubeadm vs managed); stopping API servers during etcd surgery is common to avoid writers to a broken store.

**Q3. Why odd member counts (3, 5, 7)?**  
**Your answer:** Quorum / Raft; odd avoids split vote like 2 vs 2.  
**Review:** **Mostly correct (7/10).** Raft uses **majority** quorum, not “master/slave votes.” Even-sized clusters (e.g. 4) are usually avoided because **4 nodes still only tolerate 1 failure** (same as 3) but cost more — odd sizes maximize fault tolerance **per node**. Tie-avoidance is a useful intuition but the precise story is majority + efficiency.

**Q4. All etcd data lost, no backup; containers still running**  
**Your answer:** API sees empty cluster; workloads may run until failure; kubelet can resync and clean “zombie”/orphan containers when control plane returns.  
**Review:** **Correct (9/10).** Strong ops answer.

**Q5. Deployment controller — where does it watch?**  
**Your answer:** kube-apiserver only; controllers don’t talk to etcd or other components directly.  
**Review:** **Correct (10/10).**

**Q6. Concurrent conflicting updates — etcd guarantees**  
**Your answer:** Compare-by-revision / ordering; first wins, second fails on stale rev; effectively a queue.  
**Review:** **Partial (7/10).** Good intuition. More precise: etcd is **linearizable** for reads/writes and uses **MVCC** with monotonic **revision**; Kubernetes exposes **resourceVersion** for optimistic concurrency on the API. Updates are atomic transactions; conflicts surface as **conflict errors** to clients, not silent merges.

**Q7. GitOps YAML backup without etcd snapshot**  
**Your answer:** Can rebuild fresh from manifests; restoring *current* cluster state is incomplete — like a new cluster.  
**Review:** **Correct (9/10).** You’re right that **Secrets** are often sourced from **Vault / External Secrets** (etc.) and synced into etcd — so “Git-only” doesn’t always mean “no secret recovery path.” The gap still applies to **runtime state** you named (status, leases, events) and anything **not** in Git **or** the secret store (admission-mutated fields, objects applied ad hoc, some generated tokens/certs).

---

### Score (Sub-topic 3 attempt #1)

**8.5 / 10** *(Q7 revised upward after your Vault/external-secrets nuance.)*

### Suggested reading

- etcd as Kubernetes backing store:  
  <https://kubernetes.io/docs/concepts/overview/components/#etcd>
- Operating / upgrading etcd for Kubernetes:  
  <https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/>
- API concurrency / resourceVersion (optimistic concurrency):  
  <https://kubernetes.io/docs/reference/using-api/api-concepts/#resource-versions>

---

## Quiz — Sub-topic 4: Scheduler (kube-scheduler) — attempt #1 (reviewed)

### Your answers + review

**Q1. Who starts containers; what does scheduler write?**  
**Your answer:** Kubelet runs containers; scheduler only decides placement; unsure on field — maybe `node.selector` / notifies API.  
**Review:** **Partial (7/10).** Kubelet vs scheduler: **correct.** The scheduler **binds** the Pod to a node by setting **`spec.nodeName`** (and during preemption may set **`status.nominatedNodeName`** temporarily). It is **not** `nodeSelector` — that is **user-defined** filtering in the Pod spec.

**Q2. `spec.nodeName` already set**  
**Your answer:** Scheduler skipped; used for testing / edge cases; bypasses scoring → non-optimal.  
**Review:** **Correct (9/10).** Good. Other examples: static placement, some troubleshooting, rare operator patterns.

**Q3. `Pending` + “0/X nodes available” — always scheduler?**  
**Your answer:** Scheduler wouldn’t leave Pod pending without reason; problem is elsewhere (quotas, cluster). Question feels odd.  
**Review:** **Mostly correct (8/10)** — *question was ambiguous; your framing is valid.*  
- **Symptom layer:** For “no eligible node” messages, the **scheduler** is the component that **keeps the Pod unscheduled** (`Pending`) until a node becomes feasible. That is correct scheduler behavior, not a “broken scheduler.”  
- **Root-cause layer:** The **reason** no node is eligible is often **outside** the scheduler binary itself: capacity, **taints**, **affinity**, mis-sized **requests**, nodes **NotReady**, etc. — same idea as “router can’t ping because there is no route.”  
- **What the question meant to test:** Split **`Pending` because scheduling can’t place** vs **`Pending` before scheduling** (e.g. **PVC not bound**, **unresolved init**, some admission paths) — different buckets; use **Pod conditions** (`PodScheduled`, `ContainersReady`, etc.) and **events** to tell them apart.  
- **Lesson:** Poorly scoped question on my side; your other answers show the gap wasn’t “you don’t understand Pending.”

**Q4. Requests vs limits for scheduling**  
**Your answer:** Scheduler uses **requests**; limits for enforcement/OOM at kubelet.  
**Review:** **Correct (9/10).** Primary scheduling fit is **requests** (`resources.requests`).

**Q5. DaemonSet**  
**Your answer:** DaemonSet Pods still go through scheduling; DS doesn’t know node count, wants one per eligible node.  
**Review:** **Correct (8/10).** DaemonSet controller creates Pod objects; default path: **scheduler** assigns each to a node (unless bypassed). Wording “doesn’t know node count” is loose but directionally fine.

**Q6. Second Pod exceeds allocatable on all nodes**  
**Your answer:** Stays **Pending** with “0/X eligible nodes” style events.  
**Review:** **Correct (9/10).**

**Q7. Priority and preemption**  
**Your answer:** Scheduler can evict lower-priority Pods to make room for higher-priority.  
**Review:** **Correct (9/10).** Precise flow: **nominate** node → **preempt** (delete/evict lower priority) → **bind** VIP Pod.

---

### Score (Sub-topic 4 attempt #1)

**8.4 / 10** *(Q3 revised: ambiguous question; your root-cause vs symptom split is correct ops thinking.)*

### Suggested reading

- Kubernetes Scheduler:  
  <https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/>
- Assigning Pods to Nodes (`nodeName`, affinity, etc.):  
  <https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/>
- Pod Priority and Preemption:  
  <https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/>

---

## Quiz — Sub-topic 5: Controller manager (kube-controller-manager) — attempt #1 (reviewed)

### Your answers + review

**Q1. Direct comms; how replicas become running containers**  
**Your answer:** No bypass of API server; flow RS controller → controller-manager → API → scheduler → API → kubelet → containerd; RS only guarantees Pod objects.  
**Review:** **Mostly correct (8.5/10)** — *wording clarified after review.* You meant controllers **as part of** `kube-controller-manager` (logical “through” the manager like traffic via a gateway), not a separate process outside it. Substantively correct: **no** direct kubelet/CRI calls from controllers; **ReplicaSet controller** creates **Pod** objects via API → **scheduler** binds `nodeName` → **kubelet** → CRI. (Deployment path: **Deployment controller** → **ReplicaSet** first.)

**Q2. Deployment `replicas: 3` — controller order**  
**Your answer:** Deployment controller → ReplicaSet objects → ReplicaSet controller → Pod objects.  
**Review:** **Correct (9/10).**

**Q3. Controller-manager down ~5 minutes**  
**Your answer:** Workloads keep running; no reconciles; crashed Pods not replaced; node issues not handled; cluster “paralyzed” for changes.  
**Review:** **Mostly correct (8/10).** Good. Nuance: **API reads** may still work; **writes** and **reconciliation** stall. Node/kubelet **heartbeats** may still update **Node** object, but **node lifecycle / eviction** logic in controller-manager won’t advance until it’s back.

**Q4. Leader election for scheduler / controller-manager**  
**Your answer:** Avoids split-brain; don’t need LB like for API server.  
**Review:** **Correct (8/10).** Right idea: **one active reconciler** per component type avoids duplicate/conflicting control loops. (Users don’t load-balance to these components; HA is **standby + leader election**.)

**Q5. Endpoints / EndpointSlices vs kube-proxy**  
**Your answer:** kube-proxy **watches** EndpointSlices (or Endpoints), does **iptables/IPVS** from them; **controllers** maintain EndpointSlices; CNI may differ.  
**Review:** **Correct (9/10).**

**Q6. Node `NotReady` — who evicts Pods?**  
**Your answer:** Controllers + scheduler involved in eviction.  
**Review:** **Partial (6/10).** **Pod eviction / deletion** from an unhealthy node is primarily **node lifecycle / disruption controllers** in **`kube-controller-manager`** (plus things like **PodDisruptionBudget** semantics), not “the scheduler evicts.” The **scheduler** **places new Pods** after controllers have created **replacement** Pod objects. Don’t conflate **delete/evict** with **schedule**.

**Q7. Desired vs actual for Deployment — one API action?**  
**Your answer:** Desired = spec in etcd; actual = … ReplicaSet-ish; unsure — Deployment controller creates/updates ReplicaSets?  
**Review:** **Partial (7/10).** **Desired:** `Deployment.spec` (template + replica count). **Actual:** running Pods + owning ReplicaSet status. **Reconcile:** Deployment controller **creates/updates ReplicaSet(s)** to match desired; ReplicaSet controller **creates/deletes Pods** to match `replicas`. Not a single magic API call — **observe → diff → patch/create** in a loop.

---

### Score (Sub-topic 5 attempt #1)

**7.9 / 10** *(Q1 revised +0.5 after clarification: controllers live inside kube-controller-manager; you had the flow, not a wrong model.)*

### Suggested reading

- Controllers pattern:  
  <https://kubernetes.io/docs/concepts/architecture/controllers/>
- kube-controller-manager:  
  <https://kubernetes.io/docs/concepts/overview/components/#kube-controller-manager>
- Node pressure / lifecycle (eviction context):  
  <https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/>
- EndpointSlices:  
  <https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/>

---

## Quiz — Sub-topic 6: Kubelet — attempt #1 (reviewed)

### Your answers + review

**Q1. Static Pod vs normal Pod — spec source, mirror pod, who restarts**  
**Your answer:** Pod from kubelet “cannot refer to API objects” but is visible to control plane; kubelet manages/restarts, not control plane; other differences minor.  
**Review:** **Mostly correct (9.5/10).** Matches official guidance: the **spec of a static Pod cannot refer to other API objects** (e.g. ServiceAccount, ConfigMap, Secret) — see [Create static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/). Your points on **mirror Pod visibility**, **kubelet-driven lifecycle** (file watch + restarts per **restartPolicy**), and **not being controlled from the API** (e.g. deleting the mirror Pod does not remove the workload) are on target. **Reviewer correction:** an earlier version of this note wrongly claimed static Pods could reference those objects; the **kubernetes.io** task doc is authoritative here. Minor gap only if you want to name **manifest path / staticPodPath** vs API `create` explicitly.

**Q2. Does kubelet talk to etcd?**  
**Your answer:** No — only API server accesses etcd.  
**Review:** **Correct (10/10).** Kubelet is an API client; etcd stays behind `kube-apiserver`.

**Q3. Kubelet process crashes — containers and node**  
**Your answer:** Containers keep running; node effectively “non-existent” to control plane (no heartbeats); failures won’t be restarted; node not eligible without kubelet.  
**Review:** **Mostly correct (9/10).** Right: **no** probe-driven restarts, **no** status updates, **Node** tends toward **NotReady** / scheduling blocked. Small nuance: “non-existent” is loose — the **Node** object often still exists but is **unhealthy** until heartbeats resume.

**Q4. Who runs liveness/readiness probes?**  
**Your answer:** kubelet.  
**Review:** **Correct (10/10).**

**Q5. Secret volume — kubelet vs container runtime**  
**Your answer:** kubelet (~99%); runtime mainly mount plumbing; kubelet drives CRI to match Pod spec.  
**Review:** **Mostly correct (9/10).** For Pods whose spec **may** reference a Secret volume, kubelet’s **volume manager** talks to the **API server** and prepares the mount; CRI/runtime runs the container with that mount. (Same [static Pod doc](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/) note as Q1: a **static** Pod spec **must not** refer to Secret/ConfigMap/ServiceAccount — so that pattern is for API-managed Pods.)

**Q6. `spec.nodeName` already set — does default scheduler run?**  
**Your answer:** Scheduler skipped; binding to a specific node is better done with taints/affinity than raw `nodeName`.  
**Review:** **Correct (9/10).** **Pre-bound** Pods skip **default scheduling**; admission still applies. Production note: arbitrary binding can violate **NodeRestriction** / policy unless you’re allowed to use that node.

**Q7. API server unreachable from node — new Pods, status**  
**Your answer:** If kubelet already got the assignment before API went down, it can still start the Pod; otherwise no new work (kubelet only learns from API); watch closes → cannot PATCH status until API returns.  
**Review:** **Mostly correct (8.5/10).** Good mental model: **watch/list** stalls → **no new Pod specs** reliably; **status** cannot be persisted at API. Caveat: Pods that need **fresh API reads** (e.g. pulling Secret/ConfigMap after disconnect) may **fail or stall** even if the Pod object was received earlier.

---

### Score (Sub-topic 6 attempt #1)

**9.3 / 10** *(Q1 revised upward after aligning with [static Pod task doc](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/); prior Q1 “correction” in this file was wrong.)*

### Suggested reading

- Kubelet (components overview):  
  <https://kubernetes.io/docs/concepts/overview/components/#kubelet>
- Static Pods:  
  <https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/>
- Control plane ↔ node communication:  
  <https://kubernetes.io/docs/concepts/architecture/control-plane-node-communication/>
- Assigning Pods to nodes (`nodeName`, affinity, etc.):  
  <https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/>
- Container probes:  
  <https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/>
- Nodes (conditions, heartbeats):  
  <https://kubernetes.io/docs/concepts/architecture/nodes/>

---

## Quiz — Sub-topic 7: Kube-proxy — attempt #1 (reviewed)

### Your answers + review

**Q1. vs kubelet — what kube-proxy owns**  
**Your answer:** kubelet does not “do the network part”; iptables/VIPs/DNAT are kube-proxy.  
**Review:** **Mostly correct (8/10).** Right emphasis: **Service VIP / NodePort datapath** (iptables, IPVS, nftables) is kube-proxy’s job. Nuance: **kubelet** still participates in **Pod** networking (CNI hook, sandbox, etc.); it just does **not** implement the **Service** abstraction.

**Q2. Watches — how backends are learned**  
**Your answer:** **EndpointSlices**; hold Pod IPs for Pods matching the Service’s selector (labels in Service spec).  
**Review:** **Correct (9/10).** Controllers maintain **EndpointSlices** (and legacy **Endpoints**) from **Pod selector** ↔ **Service `spec.selector`**. Good call on EndpointSlices as the modern default.

**Q3. ClusterIP path — where is backend chosen?**  
**Your answer:** On the same node, kube-proxy; cross-node involves DNAT “overlay to underlay” and CNI.  
**Review:** **Mostly correct (9/10).** **Reviewer correction:** you meant **kube-proxy on the client Pod’s node** performs **DNAT** to a backend **Pod IP** (not “the remote node’s kube-proxy”); that matches the usual model. I misread your A→B wording as implying the remote kube-proxy — that was my error. Tiny nuance only: “overlay to underlay” is informal; the precise hop is **DNAT to Pod IP**, then **L3 to that IP** (same or different node) via whatever the **CNI / fabric** provides.

**Q4. Headless Service (`clusterIP: None`)**  
**Your answer:** kube-proxy does nothing; DNS gives Pod IPs; clients connect directly; useful for custom discovery / underlay-style designs.  
**Review:** **Correct (9.5/10).** Matches the Service doc: headless Services **“report the endpoint IP addresses of the individual pods via internal DNS records”** ([Headless Services](https://kubernetes.io/docs/concepts/services-networking/service/#headless-services)); **no ClusterIP / no kube-proxy VIP DNAT** for that model. **Reviewer correction:** calling your “reporting” phrasing wrong was incorrect — upstream uses that wording (DNS is the cluster DNS implementation, e.g. CoreDNS).

**Q5. CNI — replace or complement?**  
**Your answer:** Depends on CNI/architecture; e.g. Calico kube-proxy-free / BGP from Pods — no single answer without the scheme.  
**Review:** **Mostly correct (9/10).** **Quiz underspecified:** the relationship is **not universal** — some CNIs / dataplanes **replace** kube-proxy’s job (eBPF, kube-proxy-free BGP, etc.), others sit beside a **classic kube-proxy**. Saying “by default kube-proxy complements CNI” without naming **which** CNI and distribution is too loose for a strict exam answer; your “specify the CNI or the question” pushback is fair.

**Q6. Proxy modes (two + reason)**  
**Your answer:** At least **iptables**, **ipvs**, **nftables**; official doc prefers **nftables** (performance + evolution); **IPVS** scales rule updates / throughput better than **iptables** in large clusters; **iptables** rule churn can hurt.  
**Review:** **Strong (9.5/10).** Aligns with [Virtual IPs and service proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/): **nftables** is the modern direction; **IPVS** helped performance but the doc notes **API / edge-case mismatches** vs full Service semantics, and suggests **nftables** (or improved **iptables**) over **IPVS** on capable kernels. Your “three modes” answer is better than the quiz’s “name two.”

**Q7. kube-proxy process crashes**  
**Your answer:** Kernel rules remain → existing behavior often holds until **Service / EndpointSlice** changes; then rules go **stale** and traffic can break or hit dead backends.  
**Review:** **Correct (9.5/10).** Good: **stale rules** on churn; **new connections** may still work briefly if rules happen to match current backends.

---

### Score (Sub-topic 7 attempt #1)

**9.1 / 10** *(Revised after review: Q3 reviewer misread; Q4 aligned with [headless Services](https://kubernetes.io/docs/concepts/services-networking/service/#headless-services) wording; Q5 quiz scope acknowledged underspecified.)*

### Suggested reading

- kube-proxy (components):  
  <https://kubernetes.io/docs/concepts/overview/components/#kube-proxy>
- Virtual IPs and service proxies (iptables / IPVS / nftables):  
  <https://kubernetes.io/docs/reference/networking/virtual-ips/>
- Service (incl. headless):  
  <https://kubernetes.io/docs/concepts/services-networking/service/>  
  <https://kubernetes.io/docs/concepts/services-networking/service/#headless-services>
- EndpointSlices:  
  <https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/>

---

## Progress log

| Date | Done |
|------|------|
|      |      |

---

## Links / refs

- **Kubernetes Components:** <https://kubernetes.io/docs/concepts/overview/components/>
- **Operating etcd clusters for Kubernetes:** <https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/>
- **API concepts (resourceVersion):** <https://kubernetes.io/docs/reference/using-api/api-concepts/#resource-versions>
- **Communication between Nodes and the Control Plane:** <https://kubernetes.io/docs/concepts/architecture/control-plane-node-communication/>
- **Kubernetes Scheduler:** <https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/>
- **Assigning Pods to Nodes:** <https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/>
- **Pod priority and preemption:** <https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/>
- **Controllers:** <https://kubernetes.io/docs/concepts/architecture/controllers/>
- **EndpointSlices:** <https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/>
- **Node pressure eviction:** <https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/>
- **kube-apiserver:** <https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/>
- **kubelet:** <https://kubernetes.io/docs/reference/command-line-tools-reference/kubelet/>
- **Static Pods:** <https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/>
- **Install Tools (kubectl, minikube, kind):** <https://kubernetes.io/docs/tasks/tools/>
- **Options for Highly Available Topology:** <https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/ha-topology/>


---

