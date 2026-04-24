# Topic 2: Kubernetes Architecture & Control Plane

**Status:** Done ✓  
**Final interview score:** 8.2/10 | **Carry-forward:** `describe pod` events first for stuck Pods, rolling update traffic switchover order, old RS kept for rollback.

**Quiz sections:** Each quiz lives directly under its sub-topic — theory → attempt #1 → follow-up (if any).

---

## Pre-topic questions (answer before starting)

Use these to check you have enough context. If something is unclear, note it and cover it in the theory.

1. **Containers:** What is the role of the **container runtime** (e.g. containerd) on a Kubernetes node? Who tells it what to run?
2. **Client–server:** When you run `kubectl get pods`, does kubectl talk directly to the nodes where pods run, or to a central service?
3. **State:** Where do you think Kubernetes stores the desired state (e.g. "I want 3 replicas of this Deployment") so that it can keep reconciling the actual state toward it?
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

- **Control plane (master) nodes** run the cluster "brain": API server, scheduler, controller manager, and (usually) etcd. They do not run user workloads by default.
- **Worker nodes** run the **kubelet** and **kube-proxy**, and the container runtime. Pods (your apps) run here.

The **control plane** makes decisions; **workers** execute them. All communication from clients (kubectl) and from workers goes to the **API server**; nothing talks directly to etcd or the scheduler from outside.

**Source:** [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/).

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
- Reconciliation is done by control loops (controllers + scheduler + kubelet), not by API server "actively fixing" on its own.

**Q5. Worker node hard-crash: which components detect and reschedule (rough order)?**  
**Your answer:** Heartbeats stop -> node lifecycle logic -> grace/eviction -> scheduler places replacements.  
**Review:** **Correct (9/10).** Solid chain and order.

**Q6. "Worker node can't run control-plane components" fundamental truth or design choice?**  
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

## Sub-topic 3: etcd

**Theory:**  
etcd is a **consistent, highly available key-value store** used as Kubernetes' **backing store** for all cluster data (objects, state). Only the **API server** talks to etcd; no other component accesses it directly. So: desired state and current metadata live in etcd; the API server is the single reader/writer. For HA, etcd is typically run as a cluster (odd number of nodes, e.g. 3). Backing up etcd is critical for disaster recovery.

**Source:** [Kubernetes Components — etcd](https://kubernetes.io/docs/concepts/overview/components/#etcd).

---

## Quiz — Sub-topic 3: etcd — attempt #1 (reviewed)

### Your answers + review

**Q1. Direct etcd access vs API server**  
**Your answer:** Only API server; bypass loses admission and especially schema validation → corrupted etcd risk.  
**Review:** **Correct (9/10).** Exactly the architectural boundary. Nuance: etcd *could* be touched out-of-band by mistake; the damage is bypassing validation, versioning, and admission.

**Q2. 3-member etcd, 2 members gone**  
**Your answer:** Quorum lost (tolerates 1 failure); etcd stops new ops; recover by stopping API servers, remove failed members, add new ones one by one.  
**Review:** **Mostly correct (8/10).** Fault tolerance and "cluster read-only or unavailable" direction is right. Recovery steps vary by install (kubeadm vs managed); stopping API servers during etcd surgery is common to avoid writers to a broken store.

**Q3. Why odd member counts (3, 5, 7)?**  
**Your answer:** Quorum / Raft; odd avoids split vote like 2 vs 2.  
**Review:** **Mostly correct (7/10).** Raft uses **majority** quorum, not "master/slave votes." Even-sized clusters (e.g. 4) are usually avoided because **4 nodes still only tolerate 1 failure** (same as 3) but cost more — odd sizes maximize fault tolerance **per node**. Tie-avoidance is a useful intuition but the precise story is majority + efficiency.

**Q4. All etcd data lost, no backup; containers still running**  
**Your answer:** API sees empty cluster; workloads may run until failure; kubelet can resync and clean "zombie"/orphan containers when control plane returns.  
**Review:** **Correct (9/10).** Strong ops answer.

**Q5. Deployment controller — where does it watch?**  
**Your answer:** kube-apiserver only; controllers don't talk to etcd or other components directly.  
**Review:** **Correct (10/10).**

**Q6. Concurrent conflicting updates — etcd guarantees**  
**Your answer:** Compare-by-revision / ordering; first wins, second fails on stale rev; effectively a queue.  
**Review:** **Partial (7/10).** Good intuition. More precise: etcd is **linearizable** for reads/writes and uses **MVCC** with monotonic **revision**; Kubernetes exposes **resourceVersion** for optimistic concurrency on the API. Updates are atomic transactions; conflicts surface as **conflict errors** to clients, not silent merges.

**Q7. GitOps YAML backup without etcd snapshot**  
**Your answer:** Can rebuild fresh from manifests; restoring *current* cluster state is incomplete — like a new cluster.  
**Review:** **Correct (9/10).** You're right that **Secrets** are often sourced from **Vault / External Secrets** (etc.) and synced into etcd — so "Git-only" doesn't always mean "no secret recovery path." The gap still applies to **runtime state** you named (status, leases, events) and anything **not** in Git **or** the secret store (admission-mutated fields, objects applied ad hoc, some generated tokens/certs).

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

## Sub-topic 4: Scheduler (kube-scheduler)

**Theory:**  
The scheduler watches for **Pods** that have no **nodeName** (unscheduled). It chooses a **node** for each such Pod based on resource requests, affinity/anti-affinity, taints/tolerations, etc. It only **assigns** the node (writes `nodeName` into the Pod spec via the API server); it does not start containers. The **kubelet** on the chosen node then sees the Pod and runs it.

**Source:** [Kubernetes Components — kube-scheduler](https://kubernetes.io/docs/concepts/overview/components/#kube-scheduler), [Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/).

---

## Quiz — Sub-topic 4: Scheduler (kube-scheduler) — attempt #1 (reviewed)

### Your answers + review

**Q1. Who starts containers; what does scheduler write?**  
**Your answer:** Kubelet runs containers; scheduler only decides placement; unsure on field — maybe `node.selector` / notifies API.  
**Review:** **Partial (7/10).** Kubelet vs scheduler: **correct.** The scheduler **binds** the Pod to a node by setting **`spec.nodeName`** (and during preemption may set **`status.nominatedNodeName`** temporarily). It is **not** `nodeSelector` — that is **user-defined** filtering in the Pod spec.

**Q2. `spec.nodeName` already set**  
**Your answer:** Scheduler skipped; used for testing / edge cases; bypasses scoring → non-optimal.  
**Review:** **Correct (9/10).** Good. Other examples: static placement, some troubleshooting, rare operator patterns.

**Q3. `Pending` + "0/X nodes available" — always scheduler?**  
**Your answer:** Scheduler wouldn't leave Pod pending without reason; problem is elsewhere (quotas, cluster). Question feels odd.  
**Review:** **Mostly correct (8/10)** — *question was ambiguous; your framing is valid.*  
- **Symptom layer:** For "no eligible node" messages, the **scheduler** is the component that **keeps the Pod unscheduled** (`Pending`) until a node becomes feasible. That is correct scheduler behavior, not a "broken scheduler."  
- **Root-cause layer:** The **reason** no node is eligible is often **outside** the scheduler binary itself: capacity, **taints**, **affinity**, mis-sized **requests**, nodes **NotReady**, etc. — same idea as "router can't ping because there is no route."  
- **What the question meant to test:** Split **`Pending` because scheduling can't place** vs **`Pending` before scheduling** (e.g. **PVC not bound**, **unresolved init**, some admission paths) — different buckets; use **Pod conditions** (`PodScheduled`, `ContainersReady`, etc.) and **events** to tell them apart.  
- **Lesson:** Poorly scoped question on my side; your other answers show the gap wasn't "you don't understand Pending."

**Q4. Requests vs limits for scheduling**  
**Your answer:** Scheduler uses **requests**; limits for enforcement/OOM at kubelet.  
**Review:** **Correct (9/10).** Primary scheduling fit is **requests** (`resources.requests`).

**Q5. DaemonSet**  
**Your answer:** DaemonSet Pods still go through scheduling; DS doesn't know node count, wants one per eligible node.  
**Review:** **Correct (8/10).** DaemonSet controller creates Pod objects; default path: **scheduler** assigns each to a node (unless bypassed). Wording "doesn't know node count" is loose but directionally fine.

**Q6. Second Pod exceeds allocatable on all nodes**  
**Your answer:** Stays **Pending** with "0/X eligible nodes" style events.  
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

## Sub-topic 5: Controller manager (kube-controller-manager)

**Theory:**  
The controller manager runs **controllers** that reconcile desired state (from API/etcd) with actual state. Examples: ReplicationController keeps Pod counts correct; Node controller reacts to node failures; Endpoints controller updates Endpoints for Services. Each controller watches the API server (and sometimes local state) and issues create/update/delete calls back to the API server. They do not talk to nodes or run containers directly.

**Source:** [Kubernetes Components — kube-controller-manager](https://kubernetes.io/docs/concepts/overview/components/#kube-controller-manager), [Controllers](https://kubernetes.io/docs/concepts/architecture/controllers/).

---

## Quiz — Sub-topic 5: Controller manager (kube-controller-manager) — attempt #1 (reviewed)

### Your answers + review

**Q1. Direct comms; how replicas become running containers**  
**Your answer:** No bypass of API server; flow RS controller → controller-manager → API → scheduler → API → kubelet → containerd; RS only guarantees Pod objects.  
**Review:** **Mostly correct (8.5/10)** — *wording clarified after review.* You meant controllers **as part of** `kube-controller-manager` (logical "through" the manager like traffic via a gateway), not a separate process outside it. Substantively correct: **no** direct kubelet/CRI calls from controllers; **ReplicaSet controller** creates **Pod** objects via API → **scheduler** binds `nodeName` → **kubelet** → CRI. (Deployment path: **Deployment controller** → **ReplicaSet** first.)

**Q2. Deployment `replicas: 3` — controller order**  
**Your answer:** Deployment controller → ReplicaSet objects → ReplicaSet controller → Pod objects.  
**Review:** **Correct (9/10).**

**Q3. Controller-manager down ~5 minutes**  
**Your answer:** Workloads keep running; no reconciles; crashed Pods not replaced; node issues not handled; cluster "paralyzed" for changes.  
**Review:** **Mostly correct (8/10).** Good. Nuance: **API reads** may still work; **writes** and **reconciliation** stall. Node/kubelet **heartbeats** may still update **Node** object, but **node lifecycle / eviction** logic in controller-manager won't advance until it's back.

**Q4. Leader election for scheduler / controller-manager**  
**Your answer:** Avoids split-brain; don't need LB like for API server.  
**Review:** **Correct (8/10).** Right idea: **one active reconciler** per component type avoids duplicate/conflicting control loops. (Users don't load-balance to these components; HA is **standby + leader election**.)

**Q5. Endpoints / EndpointSlices vs kube-proxy**  
**Your answer:** kube-proxy **watches** EndpointSlices (or Endpoints), does **iptables/IPVS** from them; **controllers** maintain EndpointSlices; CNI may differ.  
**Review:** **Correct (9/10).**

**Q6. Node `NotReady` — who evicts Pods?**  
**Your answer:** Controllers + scheduler involved in eviction.  
**Review:** **Partial (6/10).** **Pod eviction / deletion** from an unhealthy node is primarily **node lifecycle / disruption controllers** in **`kube-controller-manager`** (plus things like **PodDisruptionBudget** semantics), not "the scheduler evicts." The **scheduler** **places new Pods** after controllers have created **replacement** Pod objects. Don't conflate **delete/evict** with **schedule**.

**Q7. Desired vs actual for Deployment — one API action?**  
**Your answer:** Desired = spec in etcd; actual = … ReplicaSet-ish; unsure — Deployment controller creates/updates ReplicaSets?  
**Review:** **Partial (7/10).** **Desired:** `Deployment.spec` (template + replica count). **Actual:** running Pods + owning ReplicaSet status. **Reconcile:** Deployment controller **creates/updates ReplicaSet(s)** to match desired; ReplicaSet controller **creates/deletes Pods** to match `replicas`. Not a single magic API call — **observe → diff → patch/create** in a loop.

---

### Score (Sub-topic 5 attempt #1)

**Initial: 7.4 / 10 → Revised: 7.9 / 10** *(Q1 +0.5 after clarification: controllers live inside kube-controller-manager; you had the flow, not a wrong model.)*

> ⚠️ Score below 8.0 threshold — follow-up quiz needed on: eviction vs scheduling ownership, and Deployment desired/actual reconcile loop.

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

## Quiz — Sub-topic 5: Controller manager — follow-up #2 (reviewed)

Targeted re-test on two weak spots from attempt #1: eviction chain ownership and Deployment reconcile loop.

### Your answers + review

**Q1. NotReady node 5 min, Deployment Pods — who evicts and who reschedules (chain)**

*Attempt #1 answer:* "Controllers + scheduler involved in eviction" — too vague; conflated disruption controller with node lifecycle controller; called scheduler the one that "redeploys." (7/10)

**Corrected answer:** Node lifecycle controller gets no heartbeats → adds `NoExecute` taint → after 300s (default) Pods evicted → RS controller detects desired > actual → creates new Pod objects → scheduler assigns `nodeName` → kubelet starts containers. PDB/disruption controller correctly excluded (it handles voluntary disruptions only, not node failures).  
**Review:** **Correct (9/10).** Clean chain, right components, right order. Anchor: PodDisruptionBudget = voluntary disruptions (drain, rolling update); node lifecycle controller = involuntary failure eviction.

📄 [Taint-based evictions](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/#taint-based-evictions), [Node pressure eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)

**Q2. 2 Pods OOMKilled and deleted, Deployment replicas: 3 — full reconcile**

*Attempt #1 answer:* Flow correct but "desired < current" miswording; CrashLoopBackOff nuance noted correctly. (8.5/10)

**Corrected answer:** OOMKill → kubelet restarts container in-place per `restartPolicy` (Pod object stays, RS still sees 3 Pods, does nothing). If crashes are repeated → CrashLoopBackOff but Pod still exists. Pod only "gone" when kubelet-level eviction deletes it (memory pressure) or Pod crashes unrecoverably. Then: **current < desired** → RS controller creates new Pod objects → scheduler assigns → kubelet starts containers.  
**Review:** **Correct (9/10).** The CrashLoopBackOff note shows solid understanding of the in-place restart vs pod deletion distinction — that is the key production nuance here.

📄 [ReplicaSet](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/), [Container restart policy](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#restart-policy)

---

### Score (Sub-topic 5 follow-up #2)

| Q | Attempt #1 | Follow-up #2 |
|---|---|---|
| Q1 — eviction chain | 7/10 | **9/10** |
| Q2 — OOMKill reconcile | 8.5/10 | **9/10** |
| **Overall** | 7.75/10 | **9.0 / 10 ✓** |

Sub-topic 5 cleared on follow-up. Key anchors:
- **Node lifecycle controller** owns involuntary eviction (taint + timer). Not the disruption controller.
- **RS controller** detects gap and creates Pods. **Scheduler** only assigns `nodeName`. Never conflate them.
- OOMKill → container restart in-place first. Pod deletion only when eviction kicks in at the kubelet/node level.

---

## Sub-topic 6: Kubelet


**Theory:**  
The kubelet is the **node agent** that runs on **every** node (control plane and workers). It:

- Registers the node with the API server.
- Watches for **PodSpecs** assigned to its node (by the scheduler).
- Ensures the containers for those Pods are running (talks to the **container runtime** via CRI).
- Reports Pod and node status back to the API server.
- Can run **static Pods** (e.g. control plane components) from a local directory.

So: kubelet = "make sure the pods assigned to this node are running"; it uses the CRI (containerd, CRI-O, etc.) to create/start/stop containers.

**Source:** [Kubernetes Components — kubelet](https://kubernetes.io/docs/concepts/overview/components/#kubelet), [kubelet](https://kubernetes.io/docs/reference/command-line-tools-reference/kubelet/).

---

## Quiz — Sub-topic 6: Kubelet — attempt #1 (reviewed)

### Your answers + review

**Q1. Static Pod vs normal Pod — spec source, mirror pod, who restarts**  
**Your answer:** Pod from kubelet "cannot refer to API objects" but is visible to control plane; kubelet manages/restarts, not control plane; other differences minor.  
**Review:** **Mostly correct (9.5/10).** Matches official guidance: the **spec of a static Pod cannot refer to other API objects** (e.g. ServiceAccount, ConfigMap, Secret) — see [Create static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/). Your points on **mirror Pod visibility**, **kubelet-driven lifecycle** (file watch + restarts per **restartPolicy**), and **not being controlled from the API** (e.g. deleting the mirror Pod does not remove the workload) are on target. **Reviewer correction:** an earlier version of this note wrongly claimed static Pods could reference those objects; the **kubernetes.io** task doc is authoritative here. Minor gap only if you want to name **manifest path / staticPodPath** vs API `create` explicitly.

**Q2. Does kubelet talk to etcd?**  
**Your answer:** No — only API server accesses etcd.  
**Review:** **Correct (10/10).** Kubelet is an API client; etcd stays behind `kube-apiserver`.

**Q3. Kubelet process crashes — containers and node**  
**Your answer:** Containers keep running; node effectively "non-existent" to control plane (no heartbeats); failures won't be restarted; node not eligible without kubelet.  
**Review:** **Mostly correct (9/10).** Right: **no** probe-driven restarts, **no** status updates, **Node** tends toward **NotReady** / scheduling blocked. Small nuance: "non-existent" is loose — the **Node** object often still exists but is **unhealthy** until heartbeats resume.

**Q4. Who runs liveness/readiness probes?**  
**Your answer:** kubelet.  
**Review:** **Correct (10/10).**

**Q5. Secret volume — kubelet vs container runtime**  
**Your answer:** kubelet (~99%); runtime mainly mount plumbing; kubelet drives CRI to match Pod spec.  
**Review:** **Mostly correct (9/10).** For Pods whose spec **may** reference a Secret volume, kubelet's **volume manager** talks to the **API server** and prepares the mount; CRI/runtime runs the container with that mount. (Same [static Pod doc](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/) note as Q1: a **static** Pod spec **must not** refer to Secret/ConfigMap/ServiceAccount — so that pattern is for API-managed Pods.)

**Q6. `spec.nodeName` already set — does default scheduler run?**  
**Your answer:** Scheduler skipped; binding to a specific node is better done with taints/affinity than raw `nodeName`.  
**Review:** **Correct (9/10).** **Pre-bound** Pods skip **default scheduling**; admission still applies. Production note: arbitrary binding can violate **NodeRestriction** / policy unless you're allowed to use that node.

**Q7. API server unreachable from node — new Pods, status**  
**Your answer:** If kubelet already got the assignment before API went down, it can still start the Pod; otherwise no new work (kubelet only learns from API); watch closes → cannot PATCH status until API returns.  
**Review:** **Mostly correct (8.5/10).** Good mental model: **watch/list** stalls → **no new Pod specs** reliably; **status** cannot be persisted at API. Caveat: Pods that need **fresh API reads** (e.g. pulling Secret/ConfigMap after disconnect) may **fail or stall** even if the Pod object was received earlier.

---

### Score (Sub-topic 6 attempt #1)

**9.3 / 10** *(Q1 revised upward after aligning with [static Pod task doc](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/); prior Q1 "correction" in this file was wrong.)*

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

## Sub-topic 7: Kube-proxy

**Theory:**  
Kube-proxy runs on every node and implements the **Service** abstraction (virtual IP, load balancing to Pods). It configures **iptables** or **IPVS** rules so that traffic to a Service IP/port is forwarded to the correct backend Pods. It watches the API server for Service and Endpoints changes and updates the rules accordingly.

**Source:** [Kubernetes Components — kube-proxy](https://kubernetes.io/docs/concepts/overview/components/#kube-proxy).

---

## Quiz — Sub-topic 7: Kube-proxy — attempt #1 (reviewed)

### Your answers + review

**Q1. vs kubelet — what kube-proxy owns**  
**Your answer:** kubelet does not "do the network part"; iptables/VIPs/DNAT are kube-proxy.  
**Review:** **Mostly correct (8/10).** Right emphasis: **Service VIP / NodePort datapath** (iptables, IPVS, nftables) is kube-proxy's job. Nuance: **kubelet** still participates in **Pod** networking (CNI hook, sandbox, etc.); it just does **not** implement the **Service** abstraction.

**Q2. Watches — how backends are learned**  
**Your answer:** **EndpointSlices**; hold Pod IPs for Pods matching the Service's selector (labels in Service spec).  
**Review:** **Correct (9/10).** Controllers maintain **EndpointSlices** (and legacy **Endpoints**) from **Pod selector** ↔ **Service `spec.selector`**. Good call on EndpointSlices as the modern default.

**Q3. ClusterIP path — where is backend chosen?**  
**Your answer:** On the same node, kube-proxy; cross-node involves DNAT "overlay to underlay" and CNI.  
**Review:** **Mostly correct (9/10).** **Reviewer correction:** you meant **kube-proxy on the client Pod's node** performs **DNAT** to a backend **Pod IP** (not "the remote node's kube-proxy"); that matches the usual model. I misread your A→B wording as implying the remote kube-proxy — that was my error. Tiny nuance only: "overlay to underlay" is informal; the precise hop is **DNAT to Pod IP**, then **L3 to that IP** (same or different node) via whatever the **CNI / fabric** provides.

**Q4. Headless Service (`clusterIP: None`)**  
**Your answer:** kube-proxy does nothing; DNS gives Pod IPs; clients connect directly; useful for custom discovery / underlay-style designs.  
**Review:** **Correct (9.5/10).** Matches the Service doc: headless Services **"report the endpoint IP addresses of the individual pods via internal DNS records"** ([Headless Services](https://kubernetes.io/docs/concepts/services-networking/service/#headless-services)); **no ClusterIP / no kube-proxy VIP DNAT** for that model. **Reviewer correction:** calling your "reporting" phrasing wrong was incorrect — upstream uses that wording (DNS is the cluster DNS implementation, e.g. CoreDNS).

**Q5. CNI — replace or complement?**  
**Your answer:** Depends on CNI/architecture; e.g. Calico kube-proxy-free / BGP from Pods — no single answer without the scheme.  
**Review:** **Mostly correct (9/10).** **Quiz underspecified:** the relationship is **not universal** — some CNIs / dataplanes **replace** kube-proxy's job (eBPF, kube-proxy-free BGP, etc.), others sit beside a **classic kube-proxy**. Saying "by default kube-proxy complements CNI" without naming **which** CNI and distribution is too loose for a strict exam answer; your "specify the CNI or the question" pushback is fair.

**Q6. Proxy modes (two + reason)**  
**Your answer:** At least **iptables**, **ipvs**, **nftables**; official doc prefers **nftables** (performance + evolution); **IPVS** scales rule updates / throughput better than **iptables** in large clusters; **iptables** rule churn can hurt.  
**Review:** **Strong (9.5/10).** Aligns with [Virtual IPs and service proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/): **nftables** is the modern direction; **IPVS** helped performance but the doc notes **API / edge-case mismatches** vs full Service semantics, and suggests **nftables** (or improved **iptables**) over **IPVS** on capable kernels. Your "three modes" answer is better than the quiz's "name two."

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

## Quiz — Sub-topic 8: How a `kubectl` command flows — attempt #1 (reviewed)

### Your answers + review

**Q1. `kubectl apply` vs `kubectl create` — functional difference and when to prefer apply in GitOps**  
**Your answer:** `create` = POST, fails if object exists, no metadata tracking; `apply` = PATCH, idempotent, manages metadata/state. Good cases for `create`: dry-run, YAML generation, initial bootstrap.  
**Review:** **Mostly correct (8/10).**
- POST/PATCH distinction and idempotency: correct.
- "Won't fill metadata fields" needs precision: `create` does set `name`, `namespace`, labels — what it **does not** set is the `kubectl.kubernetes.io/last-applied-configuration` annotation that CSA uses for 3-way merge tracking. That annotation is the actual mechanism.
- `resourceVersion` and `generation` are set by the API server on **any** object write — not uniquely by `apply`.
- YAML generation use case: spot on — `kubectl create deployment myapp --image=nginx --dry-run=client -o yaml` is the canonical scaffolding pattern.

📄 [kubectl apply](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_apply/), [kubectl create](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/)

**Q2. What is Server-Side Apply, why does it exist, what problem does it solve vs CSA**  
**Your answer:** CSA = 3-way merge (new + current + last-applied) → can overwrite controller-managed fields. SSA = field ownership per field manager → touching unowned field = conflict unless `--force-conflicts`. HPA `spec.replicas` example correct. Best practices: omit field from manifest, or `ignoreDifferences` in ArgoCD.  
**Review:** **Excellent (9.5/10).** Canonical, production-accurate description.
- HPA + `spec.replicas` example: this is exactly what the SSA docs use as the motivating case.
- Nuance: **omit the field entirely** — not set to `1`. If you explicitly set `replicas: 1`, you still assert ownership in SSA and HPA still conflicts. Omitting = never asserting ownership → HPA takes it cleanly.
- ArgoCD `ignoreDifferences`: correct, but SSA is the cleaner long-term fix — ownership is tracked at the server, not papered over at the GitOps layer.

📄 [Server-Side Apply](https://kubernetes.io/docs/reference/using-api/server-side-apply/)

**Q3. `kubectl exec -it mypod -- bash` — full path from terminal to shell**  
**Your answer:** kubectl → API server → kubelet → CRI. (auth/authz assumed OK.)  
**Review:** **Correct direction, one layer missing (8/10).**
- Path is right. The nuance: this is **not** a standard REST request — kubectl negotiates an **HTTP upgrade to SPDY or WebSocket** with the API server, which proxies the upgraded connection to kubelet's `/exec` endpoint.
- The "CRI" step: kubelet doesn't hand off to CRI as a separate network hop. Kubelet calls the CRI (containerd etc.) **locally** to exec into the container namespace. Network path: `kubectl ↔ API server ↔ kubelet ↔ (local) container runtime`.
- Auth note: API server checks RBAC for the `pods/exec` **subresource** — a separate permission from `pods` get/list. Relevant for production RBAC design.

📄 [Control Plane-Node Communication — API Server to Node, Pod, and Service](https://kubernetes.io/docs/concepts/architecture/control-plane-node-communication/#api-server-to-node-pod-and-service)

**Q4. `--dry-run=client` succeeds, real apply fails with admission webhook rejection — why and fix**  
**Your answer:** `--dry-run=client` makes zero API calls → manifest never hits admission chain. Fix: `--dry-run=server`. Client-side = YAML/JSON structure validation only.  
**Review:** **Correct (9/10).**
- Addition worth knowing: `--dry-run=server` also catches **quota violations**, **defaulting** (you see what API server would actually store), and **webhook mutations** (you see the mutated object). Substantially more useful than client-side for anything beyond syntax.

📄 [API Concepts — Dry-run](https://kubernetes.io/docs/reference/using-api/api-concepts/#dry-run)

**Q5. Colleague gets stale data (deleted pod still shows). Cause and how to guarantee fresh read**  
**Your answer:** API server serves GET/LIST from watch cache (syncs from etcd with slight lag). Colleague hit staleness window. Fix: bypass cache by specifying resource version.  
**Review:** **Mostly correct, fix imprecise (7.5/10).**
- Root cause: correct. The API server maintains an in-memory cache populated by a watch stream **from etcd** (reflector pattern). It's the API server's own cache — not "etcd's watch list."
- "Specifying resource version" — right direction, but the precise mechanism per the [API docs](https://kubernetes.io/docs/reference/using-api/api-concepts/#resource-versions):
  - `resourceVersion` **unset** (kubectl default) → serves from cache, may be stale.
  - `resourceVersion=""` (explicitly empty string) → **Most Recent** — API server reads from etcd directly, guaranteed fresh.
  - `resourceVersion="0"` → **Any** — cache is explicitly acceptable.
- Precise fix: set `resourceVersion=""` to force etcd-direct read.

📄 [API Concepts — Resource Versions](https://kubernetes.io/docs/reference/using-api/api-concepts/#resource-versions)

---

### Score (Sub-topic 8 attempt #1)

| Q | Score |
|---|---|
| Q1 — apply vs create | 8/10 |
| Q2 — Server-Side Apply | 9.5/10 |
| Q3 — exec path | 8/10 |
| Q4 — dry-run modes | 9/10 |
| Q5 — stale cache / fresh read | 7.5/10 |
| **Overall** | **8.4 / 10 ✓** |

Score above 8.0 threshold. Key anchors to carry:
- `last-applied-configuration` annotation = actual CSA mechanism.
- SSA: **omit the field entirely** to avoid ownership conflicts, don't set it to any value.
- `kubectl exec` = HTTP upgrade (SPDY/WebSocket); RBAC must cover `pods/exec` subresource.
- `resourceVersion=""` (explicit empty) = force etcd-direct read; unset = cache acceptable.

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

## Quiz — Sub-topic 9: High Availability — attempt #1 (reviewed)

### Your answers + review

**Q1. 3 AZs, tolerate losing 1 entire AZ — control plane design**  
**Your answer:** 3 CP nodes, 1 per AZ, stacked etcd. Losing 1 AZ → 2 nodes remain → quorum intact. 3 is the minimum; more is mostly redundant given 3 AZ constraint.  
**Review:** **Correct (9/10).**
- AZ-level fault tolerance logic: correct — 1 node per AZ, any single AZ loss leaves 2 members (quorum maintained). ✓
- Stacked etcd on limited resources: pragmatic and correct.
- Note on 2-2-1 vs 1-1-1: for **AZ-level** tolerance only, 2-2-1 gives zero advantage; 5-node clusters are relevant only when designing for node-level tolerance within AZs — a different HA goal. Question was scoped to AZ-level, so your answer was precise.
- Missing: a **load balancer (L4/TCP)** in front of all API servers is required — all clients point to a single VIP. Without it, clients hardcode one API server and HA breaks instantly. On-prem: HAProxy/keepalived. Cloud: provider NLB.

📄 [HA Topology](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/ha-topology/), [HA with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/high-availability/)

**Q2. 5-node etcd, 2 simultaneous failures — cluster state and recovery**  
**Your answer:** Cluster fully operational (5 tolerates 2). Recovery: if nodes recoverable, bring up one at a time, wait for replication, then next. If nodes gone (disk failure), recreate and rejoin same way.  
**Review:** **Correct (9/10).**
- Quorum math and operational behavior: correct. ✓
- Recovery sequencing: correct — one at a time, wait for replication sync.
- Operational footnote: when adding a **new** member (recreate path), run `etcdctl member add` **before** starting etcd on the new node. Starting first causes a conflict.

📄 [Operating etcd — Replacing a failed etcd member](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#replacing-a-failed-etcd-member)

**Q3. Why scheduler can't be load-balanced like API servers**  
**Your answer:** It's stateful and self-maintained — watches Pods automatically, processes aren't request-driven. Running multiple instances leads to conflicts.  
**Review:** **Correct direction (8/10).**
- "Not request-driven" + "multiple instances → conflicts": right. ✓
- More precise articulation: two simultaneous schedulers both watch the same unscheduled Pod and both race to write `spec.nodeName`. First write wins (etcd optimistic concurrency), second gets a conflict and retries — potentially binding to a different node. Same problem for controller-manager: two ReplicaSet controllers both create Pods to fill a gap → double Pods. **Concurrent decision-making with global side effects must be serialized** — that's why leader election exists, not generic "statefulness."

📄 [Leases — Leader Election](https://kubernetes.io/docs/concepts/architecture/leases/#leader-election)

**Q4. Junior proposes 3 independent single-node etcd clusters, 1 per CP node — what's wrong**  
**Your answer:** Each API server would need to send to all 3 etcds (~3x network load). Each etcd has no fault tolerance — data goes stale on restart, lost on disk failure.  
**Review:** **Right problem, one argument off (7.5/10).**
- No fault tolerance and data loss on failure: correct core problem. ✓
- Network load argument is wrong: each API server talks to **its local etcd only** — not all three. Network load does not multiply.
- **The actual primary failure:** each API server reads/writes only from its local etcd, which is never synced to the others. Requests load-balanced across CP nodes get **different answers about cluster state**. That's **split brain**: different API servers disagree on what Pods, Services, and Deployments exist. Cluster state is undefined per-request.

📄 [etcd Clustering Guide](https://etcd.io/docs/v3.5/op-guide/clustering/)

**Q5. Control plane fully down, node running payment service crashes**  
**Your answer:** Replicas on surviving nodes continue serving traffic. Crashed Pod can't be rescheduled. If replicas exist on surviving nodes, payments continue. External LB with health checks handles stale backends.  
**Review:** **Correct (9/10).**
- Surviving replicas continue running and serving. ✓
- No rescheduling without scheduler. ✓
- Stale iptables endpoint note acknowledged, but external LB (cloud NLB/ALB with health probes) is standard defense-in-depth for payment-grade services — dead backends removed before serving traffic regardless of kube-proxy state. Valid production reasoning. ✓

📄 [Control Plane-Node Communication](https://kubernetes.io/docs/concepts/architecture/control-plane-node-communication/)

---

### Score (Sub-topic 9 attempt #1)

| Q | Score | Notes |
|---|---|---|
| Q1 — AZ design | 9/10 | Question scope was ambiguous; AZ-level logic correct |
| Q2 — 5-node etcd failures | 9/10 | Clean |
| Q3 — scheduler LB | 8/10 | Intent correct; split-brain articulation could be sharper |
| Q4 — 3 independent etcds | 7.5/10 | Core right; network load wrong; split brain not named |
| Q5 — CP down, node crash | 9/10 | External LB argument accepted |
| **Overall** | **8.5 / 10 ✓** | Above threshold |

Key anchors to carry:
- CP HA always needs an **L4 LB in front of API servers** — single VIP for all clients.
- Scheduler/ctrl-manager HA = leader election, not LB — concurrent decisions → split brain without serialization.
- 3 independent etcds = 3 different truths = **split brain at cluster state level**.
- Data plane survives control plane outage; control plane outage = no rescheduling, no reconciliation.

---

## Sub-topic scores summary

| # | Sub-topic | Attempts | Final score | Status |
|---|---|---|---|---|
| 1 | Control plane vs worker nodes | 2 (attempt + follow-up) | 8.7/10 | ✓ |
| 2 | API server | 1 | 8.6/10 | ✓ |
| 3 | etcd | 1 | 8.5/10 | ✓ |
| 4 | Scheduler | 1 | 8.4/10 | ✓ |
| 5 | Controller manager | 2 (attempt + follow-up) | 7.4 → 7.9 → **9.0/10** | ✓ |
| 6 | Kubelet | 1 | 9.3/10 | ✓ |
| 7 | Kube-proxy | 1 | 9.1/10 | ✓ |
| 8 | kubectl command flow | 1 | 8.4/10 | ✓ |
| 9 | High availability | 1 | 8.5/10 | ✓ |

---

## Post-topic questions (confirm completion)


Answer these without looking at the notes. If you can answer clearly, the topic is in good shape.

1. **Flow:** When you run `kubectl apply -f deployment.yaml`, which component first persists the Deployment? Which component assigns a node to the Pods? Which component actually starts the containers?
2. **API server:** Why does no component other than the API server talk to etcd?
3. **Kubelet:** What is the kubelet's job in one sentence? Who tells the kubelet which Pods to run?
4. **Scheduler:** Does the scheduler start containers? What does it write into the Pod object?
5. **Diagram:** From memory, draw the path of a "create Pod" request from kubectl to running container (components only, no need for every step).

## Final Interview — Topic 2 (reviewed)

**Format:** Tech-screen style, cross-cutting, 6 questions.

**Q1. Full rolling update — every component, traffic switchover included**  
**Your answer summary:** PATCH → API server → etcd → Deployment controller → new RS → RS controller manages Pod objects → scheduler assigns → kubelet runs → SIGTERM via CRI → EndpointSlices updated before old Pod terminates.  
**Review: 8.5/10.** Solid chain. Two gaps: (1) Old RS is scaled to 0 but **kept** (not deleted) — required for `kubectl rollout undo`. (2) Traffic switchover order: new Pod readiness → EndpointSlice add → kube-proxy update → *then* Deployment scales down old RS → old Pod Terminating → readiness false → EndpointSlice remove → kube-proxy update → SIGTERM.  
📄 [Rolling Update](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment), [Pod Termination](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#pod-termination)

**Q2. etcd p99 write latency 800ms — blast radius and triage**  
**Your answer summary:** Write ops slow, watch streams lag, controllers/kubelet status stale. WAL sync → disk I/O → queue → node metrics. Don't start new deployments/releases until resolved.  
**Review: 8/10.** Correct. Key add: **data plane is unaffected** — running workloads continue; it's control plane operations (scheduling, reconciliation, scaling) that degrade. Also check `etcd_server_proposals_pending` and inter-member Raft latency.  
📄 [etcd Hardware](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#hardware-recommendations)

**Q3. Pod stuck Pending 10 minutes — systematic triage**  
**Your answer summary:** Check manifest (taints/affinities, quotas, HPA/PDB), then Deployment/RS/Pod logs. Covers scheduling, image pull, readiness issues.  
**Review: 8/10.** *(Revised from 7/10 — image pull in Pending is valid per official docs.)* Pending phase per [Pod Lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#pod-phase) covers both scheduling wait AND image download time — including long pulls or connection issues. Initial review incorrectly stated image pull is not a Pending cause. Real gap: "logs" → should be `kubectl describe pod` **Events** as primary tool (Pending pods have no logs; Events show scheduler rejection reason or image pull failure directly). Triage order: `describe pod` events → resource requests vs allocatable → taints/tolerations → affinity → PVC bound? → ResourceQuota limit? → scheduler health.  
📄 [Pod Lifecycle — Pod Phase](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#pod-phase), [Debugging Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)

**Q4. 3-node stacked HA, node 3 crashes mid-upgrade of node 2**  
**Your answer summary:** Quorum lost (1/3 remaining). etcd stops writes. Revive node 3 or provision new member. Restore from snapshot as last resort.  
**Review: 8.5/10.** Correct quorum math and recovery priorities. Two adds: (1) **Data plane is fine** — running Pods continue, it's a control plane outage not a full outage. (2) Assessment of node 2's etcd state before proceeding — it was mid-upgrade and may be inconsistent; may need its etcd stopped/restored before rejoining.  
📄 [Replacing a failed etcd member](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#replacing-a-failed-etcd-member)

**Q5. Service black hole after scale-to-0, connection refused for 40s**  
**Your answer summary:** EndpointSlice controller hasn't updated yet. Stale entries cause traffic to dead Pod IPs. Self-resolves when controller updates and kube-proxy rewrites rules.  
**Review: 8/10.** Correct root cause. Full chain: Pod Terminating → readiness false → EndpointSlice controller removes endpoint → **kube-proxy watch fires → kube-proxy rewrites iptables**. Kube-proxy is the last enforcement point — both the EndpointSlice update and kube-proxy reconciliation contribute to the delay window.  
📄 [Virtual IPs and Service Proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/)

**Q6. Cluster design — 3 constraints**  
**Your answer summary:** (1) CP taints + block SA tolerations. (2) LimitRange + dedicated node pools. (3) PDB + PriorityClass + HPA minReplicas=5 + topology spread 5 nodes.  
**Review: 8/10.** Right mechanisms throughout. Precision gaps: (1) "Block SA tolerations" = not native K8s; use ValidatingAdmissionWebhook or Kyverno/OPA policy. (2) Add **ResourceQuota** per namespace alongside LimitRange for total team resource cap. (3) PDB covers voluntary disruptions only — node crash resilience = replica count + spread. HPA minReplicas=5 works but Deployment `replicas: 5` is the guaranteed static floor irrespective of HPA decisions.  
📄 [ResourceQuota](https://kubernetes.io/docs/concepts/policy/resource-quotas/), [Topology Spread](https://kubernetes.io/docs/concepts/scheduling-eviction/topology-spread-constraints/), [PDB](https://kubernetes.io/docs/tasks/run-application/configure-pdb/)

---

### Final Interview Score

| Q | Score | Key gap |
|---|---|---|
| Q1 — Rolling update | 8.5/10 | Old RS kept; traffic switchover order |
| Q2 — etcd incident | 8/10 | Data plane unaffected; blast radius framing |
| Q3 — Pod Pending triage | **8/10** | Revised: image pull valid per docs; gap = describe/events vs logs |
| Q4 — HA upgrade disaster | 8.5/10 | Data plane resilience; node 2 state assessment |
| Q5 — Service black hole | 8/10 | kube-proxy as last enforcement point |
| Q6 — Cluster design | 8/10 | Admission webhook; ResourceQuota; HPA intent accepted |
| **Overall** | **8.2 / 10 ✓** | **Topic 2 complete** |

**Carry-forward:** `kubectl describe pod` events first for any stuck Pod (Pending includes scheduling AND image pull phases); rolling update traffic switchover order; old RS kept for rollback.

---

## Progress log

| Date | Done |
|------|------|
| 2026-04-24 | Topic 2 complete. All sub-topics quizzed (sub-topic 5 needed follow-up). Final interview **8.2/10** (revised from 8.0 — Q3 image-pull-in-Pending valid per official docs). Carry-forward: `describe pod` events first for stuck Pods, rolling update traffic switchover order, old RS kept for rollback. |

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
