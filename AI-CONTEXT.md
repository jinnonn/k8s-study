# AI Context — K8s Study Handoff

> **Read this first before asking the user anything.**  
> This file captures all established context, conventions, and current state so you can start working immediately.

---

## ⚠️ MANDATORY — Sources rule (non-negotiable)

**Always ground theory in official docs or authoritative references. Never explain from memory alone.**

- **Primary source:** [kubernetes.io/docs](https://kubernetes.io/docs/) — use it first, always.
- **Secondary sources:** official project docs (etcd, containerd, Prometheus, Helm, Argo CD, etc.), CNCF papers, well-known engineering blogs (e.g. Cloudflare, Datadog, Stripe engineering).
- **Every theory block must include inline links** to the specific doc pages used. Not just a "refs" section at the bottom — link inline where the claim is made.
- **Never paraphrase from memory alone** for factual/technical claims. Find the doc, read it, cite it.
- **If official docs are ambiguous or silent on something**, say so explicitly and note it as "inferred from behavior / community consensus" — don't present it as authoritative.

---

## Who is the user

- **Current level:** Middle++ / Senior- (self-assessed, not yet 100% Senior). Targeting **Senior DevOps / Platform / MLOps engineer** role with higher salary.
- 10+ years-adjacent background — writes at peer DevOps level, skip basics.  
- Practical experience: Docker, CI/CD, Ansible, monitoring stacks, container infra. K8s is the active study area.

---

## Study goal

- **Not academic** — production/business-driven theory. Why things work, trade-offs, what matters at scale and in incidents.
- **Not just K8s for K8s** — context of platform engineering, MLOps infra, multi-tenant clusters, real-world ops.
- Practice is handled via **paid courses** (completed basics; advanced course coming). No need to simulate labs here.

---

## The study flow (follow this exactly)

### Per sub-topic:
1. **AI** provides key framing, sources, and any important nuances (production-relevant, not textbook).
2. **AI** runs a quiz — 5–7 questions, **deep and specific**, production scenarios, incident reasoning. No school-level questions.
3. **User answers** in chat; **AI reviews each answer inline** (score, what's correct, what's missing/nuanced).
4. **AI gives overall score** for the attempt. Target: **≥ 8.0 / 10.0**.
5. If score < 8.0 → follow-up quiz on weak spots → iterate.
6. If score ≥ 8.0 → mark sub-topic done, proceed to next.
7. **AI writes the quiz block** (questions + user answers + reviews + score + suggested reading) directly under the sub-topic in the topic file.

### Difficulty metric:
Number of quiz attempts (revamps) needed to reach ≥ 8.0 / 10.0 — tracked in the progress log of each topic file.

### Per major topic (e.g. Topic 2: Architecture):
After all sub-topics are done → **post-topic "final interview"** — comprehensive questions on the whole topic. Simulates a tech screen. This is the gate to mark the topic as `done`.

---

## Established rules and decisions

- **No spaced repetition schedule** — revisit topics as needed and during interview prep. Don't slow down for this.
- **No practice tasks here** — practice is via paid courses. Manifests in `k8s-practice-course/` are just artifacts from the completed basics course.
- **No temporal tracking** — progress is measured by quiz score trajectory, not time.
- **Quiz depth** — go deep and specific. The user wants maximum knowledge within reasonable scope. Ask production-incident-style questions.
- **File structure** — quizzes live **directly under their sub-topic** in the topic file (not in a separate section at the end).
- **Scores** — always score per-question and give an overall. Be honest, not flattering.
- **Proxychains dir** — ignore it, legacy VPN tooling.

---

## Repo structure

```
k8s-study/
├── LEARNING-PLAN.md          # 10-topic roadmap + progress table
├── AI-CONTEXT.md             # this file
├── 01-Containers_and_runtime.md   # Topic 1 — DONE ✓
├── 02-Architecture_and_control_plane.md  # Topic 2 — IN PROGRESS
└── k8s-practice-course/      # Manifests from completed basics course (reference only)
```

### Topic file format (per 0X-*.md):
- Pre-topic questions (answered)
- Sub-topic N theory → Quiz — Sub-topic N → (follow-up if needed)
- Post-topic final interview questions (unanswered until all sub-topics done)
- Progress log
- Links / refs

---

## Current progress state

### Topic 1: Containers & Runtime — ✅ DONE
File: `01-Containers_and_runtime.md`  
Covered: CRI, containerd vs Docker, cri-dockerd, crictl, Cosign/Sigstore signing (keyless + key-based), Trivy scanning, private network patterns (verify once at boundary, internal registry).

### Topic 2: Architecture & Control Plane — ✅ DONE
File: `02-Architecture_and_control_plane.md`  
Final interview: **8.0/10**.  
**Carry-forward gaps into Topic 3+:** Pending triage (`kubectl describe pod` events first, not logs); rolling update traffic switchover order (readiness → endpoint add → kube-proxy → scale down old RS → SIGTERM); old RS kept after rolling update (not deleted).

| Sub-topic | Theory | Quiz | Status |
|---|---|---|---|
| 1 — Control plane vs worker nodes | ✅ | ✅ attempt #1 + follow-up #2 | 8.7/10 ✓ |
| 2 — API server | ✅ | ✅ attempt #1 | 8.6/10 ✓ |
| 3 — etcd | ✅ | ✅ attempt #1 | 8.5/10 ✓ |
| 4 — Scheduler | ✅ | ✅ attempt #1 | 8.4/10 ✓ |
| 5 — Controller manager | ✅ | ✅ attempt #1 + follow-up #2 | 7.4 → 7.9 → 9.0/10 ✓ |
| 6 — Kubelet | ✅ | ✅ attempt #1 | 9.3/10 ✓ |
| 7 — Kube-proxy | ✅ | ✅ attempt #1 | 9.1/10 ✓ |
| 8 — kubectl command flow | ✅ | ✅ attempt #1 | 8.4/10 ✓ |
| 9 — HA basics | ✅ | ✅ attempt #1 | 8.5/10 ✓ |
| **Post-topic final interview** | ✅ | ✅ done | **8.0/10 ✓ — Topic 2 closed** |

**Next immediate action:** Start Topic 3 — Pods, Labels, Selectors, Namespaces.

### Topics 3–10: pending

---

## Learning plan (10 topics)

| # | Topic | Status |
|---|---|---|
| 1 | Containers & runtime | done |
| 2 | Architecture & control plane | in progress |
| 3 | Pods, labels, namespaces | pending |
| 4 | Workloads | pending |
| 5 | Services & networking | pending |
| 6 | Storage | pending |
| 7 | ConfigMaps & Secrets | pending |
| 8 | Security (RBAC, PSA, NetworkPolicy) | pending |
| 9 | Observability | pending |
| 10 | Helm, GitOps, deployment strategies | pending |

**Post-10 roadmap (rough):** Operator pattern / CRDs, multi-cluster, service mesh (Istio/Linkerd), OPA/Gatekeeper, advanced scheduling.
