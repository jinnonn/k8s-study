# Topic 2: Kubernetes Architecture & Control Plane

**Status:** In progress  
**Focus:** Control plane components, data flow, how `kubectl` works, HA basics.

---

## Pre-topic questions (answer before starting)

Use these to check you have enough context. If something is unclear, note it and cover it in the theory.

1. **Containers:** What is the role of the **container runtime** (e.g. containerd) on a Kubernetes node? Who tells it what to run?
2. **Client–server:** When you run `kubectl get pods`, does kubectl talk directly to the nodes where pods run, or to a central service?
3. **State:** Where do you think Kubernetes stores the desired state (e.g. “I want 3 replicas of this Deployment”) so that it can keep reconciling the actual state toward it?
4. **Nodes:** What is the difference between a **control plane node** and a **worker node** in one sentence?

*Answers / notes:*
- *1:* …
- *2:* …
- *3:* …
- *4:* …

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

## Progress log

| Date | Done |
|------|------|
|      |      |

---

## Links / refs

- **Kubernetes Components:** <https://kubernetes.io/docs/concepts/overview/components/>
- **Communication between Nodes and the Control Plane:** <https://kubernetes.io/docs/concepts/architecture/control-plane-node-communication/>
- **Kubernetes Scheduler:** <https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/>
- **Controllers:** <https://kubernetes.io/docs/concepts/architecture/controllers/>
- **kube-apiserver:** <https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/>
- **kubelet:** <https://kubernetes.io/docs/reference/command-line-tools-reference/kubelet/>
- **Static Pods:** <https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/>
- **Install Tools (kubectl, minikube, kind):** <https://kubernetes.io/docs/tasks/tools/>
- **Options for Highly Available Topology:** <https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/ha-topology/>
