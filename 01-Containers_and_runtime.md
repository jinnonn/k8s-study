# Topic 1: Containers & Container Runtime Fundamentals

**Status:** Done ✓  
~~Focus gaps: Runtimes, Image signing & scanning~~ (closed)

---

## What you already have

- **Multi-stage builds:** e.g. Node.js build stage → copy artifacts → nginx serve (smaller, no build tools in prod).
- **Docker:** Daily use, Dockerfiles, registries.

---

## Self-check (answer mentally or in notes)

Use these to confirm foundations; if anything is fuzzy, skim the “Refresher” below.

1. **Layers:** Why does `COPY package*.json ./` before `RUN npm ci` improve cache reuse compared to `COPY . .` then `RUN npm ci`?
2. **Multi-stage:** What is the main security/runtime benefit of not including the build stage image in the final image?
3. **Root:** What does “running as root” in a container mean for host security, and what’s one way to avoid it (Dockerfile or runtime)?
4. **Registry:** What do `docker pull` and `docker push` do in terms of layers (do you always push every layer)?

*Answers / notes:*

- **1.** npm ci makes clear install of listed packages. If we make changes to app, but without adding new, or upgrading old modules, docker can take that layer from cache and it will shorten build time. And for npm ci we only need package*.json file.  
  *(Correct.)*

- **2.** Security — we can build our image in one stage/image, that will contain a lot of packages needed for proper app building, but usually many packages means many vulnerabilities, so to solve that, we can run our app in second stage, that will be almost empty, or even distroless image, so it will give us full control of runtime environment. And even that, we can add layer of security testing/scanning between build and runtime, that security layer can check app for vulnerabilities after it built. About runtime it simpler: usually build images are quite heavy, but perfect for app building. And we don’t need that extra modules and packages to run our app, so we build it and then move to runtime image, which is usually very lightweight, so we win both in runtime and final image weight.  
  *(Correct.)*

- **3.** Root user has the same UID:GID across almost all distros, so if we run as root in container it occasionally can get access to host system as root. And on top of that — all the other vulnerabilities of unnecessary used root privileges. The only way to solve that is to run in container as different, non-root user.  
  *One nuance: with **user namespace remapping** (e.g. Docker/containerd userns-remap), container root can be mapped to a non-root host UID—so the host risk is lower. By default there is no remapping, so container root = host root; running as non-root in the image is still best practice.*

- **4.** Registry usually have cache (if it isn’t the first time of pushing that image), so if there is some new layers, or layers got some updates, they will be pushed. And, as I remember, docker will check layers of remote image before pushing, but I might be wrong.  
  *You’re right: the client checks what the registry already has (by **content digest**). Only layers whose digest the registry doesn’t have are pushed; identical layers are reused across images and not re-uploaded.*

---

## Refresher (only if needed)

- **Layers:** Each instruction that changes the filesystem creates a layer. Order matters for cache: change less often first (deps), then app code.
- **Multi-stage:** Final image = last stage only. Build tools, source, and build-only deps are not in the image → smaller and fewer attack surfaces.
- **Root:** Container root is (by default) mapped to host uid 0 in the user namespace; escape or breakout can mean host root. Use `USER` in Dockerfile or run as non-root (numeric uid).
- **Registry:** Push/pull are layer-based; only missing layers are transferred; same layers across images are deduplicated by digest.

---

## Gap 1: Runtimes — containerd & CRI-O

Kubernetes doesn’t talk to Docker directly. It uses the **CRI (Container Runtime Interface)**. The “Docker” you use locally is Docker Engine (build + run + API). In K8s:

**K8s vs Docker Swarm:** Swarm uses **Docker Engine** directly. K8s talks to the cluster via the **CRI**; the CRI implementation can be **containerd**, **CRI-O**, or **Docker Engine** (with the **cri-dockerd** adapter). So: *K8s → CRI → containerd | CRI-O | cri-dockerd → Docker Engine*. The *built-in* Docker integration (**dockershim**) was removed in 1.24; to use Docker as the runtime you install [cri-dockerd](https://github.com/Mirantis/cri-dockerd) and point the kubelet at its CRI socket (e.g. `/run/cri-dockerd.sock`). You still *build* images with Docker and push to a registry; the cluster can *run* them via containerd, CRI-O, or Docker+cri-dockerd.

**Source:** [Container Runtimes | Kubernetes](https://kubernetes.io/docs/setup/production-environment/container-runtimes/#docker) (Docker Engine, cri-dockerd).

- **containerd:** Very common. Docker Engine can use containerd under the hood; many K8s distros use containerd alone (no Docker). Daemon: `containerd`. CLI: `ctr` (namespace `k8s.io` for K8s) or **nerdctl** (Docker-like).
- **CRI-O:** Red Hat / OCP style. CRI-only, no Docker API. Daemon: `crio`. CLI: `crictl` (works with any CRI runtime).

So: **Docker** = great for local build and dev; **containerd / CRI-O** = what the cluster uses to run containers. Images you build with Docker are OCI-compatible and work in both.

### What to learn

- **containerd:** Install containerd (or use a K8s node that has it). List images: `ctr -n k8s.io images ls`. Pull/run: `ctr -n k8s.io images pull ...`, `ctr -n k8s.io run ...`. Or use **nerdctl** (same image/container commands as Docker).
- **CRI-O:** Same idea: `crictl images`, `crictl pull`, `crictl run` (or use with a pod YAML). Know that `crictl` is for debugging; normally K8s creates pods/containers via the API.
- **Why it matters:** When a node runs “Pulling” or “ImagePullBackOff”, you’re dealing with the CRI runtime and its config (e.g. `containerd` config.toml, registries, auth).

**Best practice:** Build images with Docker (or any OCI builder); run them in the cluster with containerd. No need to install containerd locally or deep-dive into `ctr`/nerdctl — you debug with kubectl and, on the node, `crictl` if needed.

**Containerd / runtimes in K8s — what you need to know (no deep dive):**

- **Which runtime a node uses:** Kubelet config or node labels; on the node, which CRI socket is in use. For node-level container/image inspection use **crictl** (works with containerd and CRI-O): `crictl ps`, `crictl images`, `crictl logs <container-id>`.
- **Where config lives:** containerd → `/etc/containerd/config.toml`. You touch it when fixing registry auth, mirrors, or cgroup driver.
- **Private registry auth:** Either imagePullSecrets in the pod spec, or node-level config in containerd (registry auth in config.toml). See [Pull an Image from a Private Registry](https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/).
- **cgroup driver:** Must match kubelet (usually `systemd`). Misconfiguration can cause instability under resource pressure. [Configure a cgroup driver](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/configure-cgroup-driver/).
- **Sandbox (pause) image:** K8s uses a small "pause" container per pod. In air-gapped or private-registry setups you may need to override it in containerd config (`sandbox_image`). [containerd config](https://kubernetes.io/docs/setup/production-environment/container-runtimes/#containerd) (Overriding the sandbox (pause) image).

### Practical tasks

- [ ] ~~On a machine with containerd: pull an image with `ctr`…~~ *Optional; skip if you're not installing containerd locally.*
- [ ] On a K8s node (or kind/minikube node): use `crictl` to list images and pods/containers (if available).
- [ ] When you hit ImagePullBackOff: trace it (private registry? auth? correct image name?) and fix via imagePullSecrets or node containerd config.

---

## Gap 2: Image signing & scanning

- **Signing:** Proves “this image is what the publisher built.” Usually **Cosign** (Sigstore) or **Docker Content Trust** (Notary). You sign with a key or keyless (Sigstore OIDC); consumers verify before run. In K8s: admission or policy (e.g. Connaisseur, Kyverno, OPA) can block unsigned or wrongly signed images.
- **Scanning:** Finds CVEs and bad stuff in layers. **Trivy** (CLI and in CI), **Snyk**, **Grype**, **Clair**. Output: list of vulns, often with severity and fix version. Used in CI to fail or warn, and in clusters (e.g. Trivy operator) to report on running images.

### What to learn

- **Signing:** Generate a keypair (or use keyless). Sign an image with Cosign; verify with `cosign verify`. Concept: “verified” = tag/digest + signature in registry.
- **Scanning:** Run Trivy on an image (`trivy image <image>`). Interpret output (CRITICAL/HIGH/MEDIUM/LOW). Optionally: Trivy in CI, or Trivy operator in cluster.

### Signing and verification workflow (Sigstore/Cosign) — in detail

**Roles:**

- **Fulcio** — Sigstore’s certificate authority (CA). Issues short-lived certificates that bind a public key to an identity (from an OIDC token).
- **Rekor** — Transparency log. Immutable, append-only record of signing events (artifact digest + signature + certificate).
- **Cosign** — Client. Creates keys, talks to Fulcio and Rekor, signs artifacts, verifies signatures.

---

**Signing (keyless flow)**

1. **Obtain identity token.**  
   You prove who you are via OIDC (e.g. browser login to Google/GitHub, or in CI a token from GitHub Actions / GCP, etc.). The token contains a claim like your email or `https://github.com/org/repo/.github/workflows/foo.yml@refs/heads/main`.

2. **Create ephemeral keypair.**  
   Cosign generates a short-lived keypair (in memory). Only the **public key** is used in the next step; the **private key** never leaves the machine.

3. **Request certificate from Fulcio.**  
   Cosign sends to Fulcio:
   - a **certificate signing request (CSR)** containing the **public key**;
   - the **OIDC identity token**.  
   Fulcio verifies the token (signature, issuer, expiry). If valid, it **issues a certificate** that says: “This public key belongs to this identity (e.g. this email or this GitHub workflow).” The certificate is **signed by Fulcio’s CA**. Fulcio never sees your private key.

4. **Sign the artifact.**  
   Cosign signs the **image digest** (or blob) with the **private key**. The **signature** and the **certificate** (with the public key inside) are the outputs. Optionally, Cosign also builds a “bundle” (signature + cert + chain) for offline verification.

5. **Record in Rekor (witness).**  
   Cosign sends to Rekor: artifact digest, signature, certificate (and related data). Rekor appends a **timestamped entry** to the transparency log and returns an inclusion proof. Anyone can later check that this signing event happened and when.

6. **Store signature and certificate.**  
   Cosign pushes the signature (and usually the certificate) to the OCI registry next to the image (e.g. as an image tag like `sha256-<digest>.sig` or in a referrer). The **private key is then discarded**.

7. **Result.**  
   The image (or tag/digest) is now “signed”: there is a signature and a certificate stored (registry + Rekor). No long-lived private key exists anymore.

---

**Verification**

The verifier (e.g. another engineer, CI, or a K8s admission controller) wants to check: “Was this image signed by an identity I trust?”

1. **Fetch the signature and certificate.**  
   Cosign retrieves them from the registry (from the image’s signature index / referrers) or, if needed, from Rekor using the image digest.

2. **Verify the certificate chain.**  
   The certificate was issued by Fulcio. The verifier checks that:
   - the certificate is signed by Fulcio’s CA (or a chain up to Sigstore’s root);
   - it hasn’t expired;
   - the chain is valid against Sigstore’s **root of trust** (distributed e.g. via TUF).  
   So: “This certificate is genuine and was issued by Sigstore’s CA.”

3. **Check the identity in the certificate.**  
   The certificate’s subject (or SAN) contains the identity from the OIDC token (e.g. email or workflow URL). The verifier checks that this matches what they expect, e.g.:
   - `--certificate-identity` (e.g. `user@example.com` or a regex);
   - `--certificate-oidc-issuer` (e.g. `https://token.actions.githubusercontent.com`).  
   So: “The signer is who I trust.”

4. **Verify the signature.**  
   The verifier uses the **public key from the certificate** to verify that the **signature** was produced by the corresponding private key over the **artifact digest**. So: “This exact image digest was signed by that identity.”

5. **Optional: verify Rekor inclusion.**  
   The verifier can also check that the signing event is in Rekor and get a timestamp. That gives a public, tamper-evident record and helps detect misuse of an identity.

6. **Result.**  
   If all steps pass: the image is verified as “signed by the expected identity and unchanged since signing.” If any step fails, verification fails (e.g. wrong identity, tampered image, expired cert, or missing Rekor entry when required).

---

**Summary**

| Step | Signing | Verification |
|------|--------|----------------|
| 1 | Get OIDC token | Fetch signature + cert (registry / Rekor) |
| 2 | Create ephemeral keypair | Verify cert chain (Fulcio → root of trust) |
| 3 | Send public key + token → Fulcio, get cert | Check identity in cert matches policy |
| 4 | Sign digest with private key | Verify signature with public key from cert |
| 5 | Send to Rekor (timestamped entry) | Optional: verify Rekor inclusion |
| 6 | Push sig + cert to registry; discard private key | Accept or reject image |

**Sources:** [Sigstore — How Sigstore works](https://docs.sigstore.dev/), [Cosign signing overview](https://docs.sigstore.dev/cosign/signing/overview/), [Cosign verifying](https://docs.sigstore.dev/cosign/verifying/verify/).

---

**Private / internal use (no public OIDC, internal registry)**

Your reading is right: the **default** Sigstore setup (public Fulcio + Rekor + Google/GitHub OIDC) is aimed at public or internet-facing workflows and shared images. For a **fully private** environment (VPN, internal registry only, no DMZ exposure), you have two practical options:

1. **Key-based Cosign (no Fulcio, no Rekor, no OIDC)**  
   Generate a keypair (`cosign generate-key-pair`), sign with the private key, verify with the public key. Everything stays inside your network; no external services. Good for: internal-only images, air-gapped or locked-down networks. You distribute the public key to verifiers (e.g. in a ConfigMap or policy) and use it in `cosign verify --key cosign.pub <image>`.

2. **Bring-your-own Sigstore stack (your own CA like Fulcio)**  
   You can run **your own Fulcio** (as your internal CA), **your own OIDC** (e.g. Keycloak, Okta, Azure AD, internal IdP), and optionally **your own Rekor**. Then you get the same “keyless” flow: internal identities (e.g. CI service account, LDAP user) get certificates from **your** Fulcio; verification uses **your** root of trust. No dependency on public Sigstore or public OIDC.  
   **Docs:** [Configuring Cosign with custom components](https://docs.sigstore.dev/cosign/system_config/custom_components/) (custom Fulcio, Rekor, TUF root); [sigstore/scaffolding](https://github.com/sigstore/scaffolding) to deploy a custom stack.

So: **public Sigstore = public OIDC + public-good instance**. **Internal use = key-based Cosign** (simplest) or **your own Fulcio + OIDC** (identity-based, “game changer” for internal keyless signing).

---

**Trivy (scanning) — mental model**

Trivy scans:

- **Image “inners”** — filesystem layers: OS packages (e.g. apk, apt), language deps (npm, pip, etc.), and **secrets** that were committed or leaked into the image. Output: CVEs with severity (CRITICAL/HIGH/MEDIUM/LOW), fix versions, and any detected secrets.
- **Image metadata/config** — image config/manifest: user (e.g. root), exposed ports, env vars, entrypoint, etc. Trivy applies **misconfig** rules (linter-like): e.g. “running as root”, “sensitive env var”, “inappropriate capability”. So misconfig = policy/linter checks on image metadata and (optionally) filesystem config files.

After the image is built, `trivy image <your_image>` is enough for a basic scan (pull if needed, scan, print results). For CI you’ll often add:
- `--exit-code 1` — fail the pipeline if there are findings (e.g. severity ≥ HIGH).
- `--severity CRITICAL,HIGH` — only fail on those.
- `--format table` (default) or `--format json`, `--format sarif` for integration.

So: **Trivy = scanner for vulns + secrets + misconfig**; `trivy image <image>` gets you going; tune exit code and severity for pipelines.

**Source:** [Trivy](https://aquasecurity.github.io/trivy/), [Trivy docs](https://aquasecurity.github.io/trivy/docs/).

---

**Private network: verify once at the boundary, then use internal registry**

Verifying every pull (or depending on public Sigstore at deploy time) is unnecessary overhead in a private environment. Best practice:

1. **Run your own image/artifact registry** inside the private network.
2. **Pull** Kubernetes release artifacts (and other upstream images) **once** from the internet (or a controlled egress/DMZ).
3. **Verify once** (e.g. `cosign verify` with the expected certificate identity for K8s releases).
4. **Optionally scan** (e.g. Trivy) for vulns/misconfig/secrets.
5. **Push** the verified (and optionally scanned) artifacts into your **internal registry**.
6. **From then on**, all consumers (clusters, CI, CD) pull **only from the internal registry**. No repeated verification at deploy time — trust was established at the **import/curation** boundary.

So: verification and scanning happen at **onboarding**; runtime just uses the trusted internal registry. No per-pull Sigstore dependency, no repeated overhead.

### Where to read

**Image signing (Cosign / Sigstore)**  
- [Sigstore overview](https://docs.sigstore.dev/) — what Sigstore is, keyless signing, transparency logs.  
- [Cosign signing overview](https://docs.sigstore.dev/cosign/signing/overview/) — keyless vs key-based, identity-based signing.  
- [Cosign: sign a container](A) — CLI workflow for images.  
- [Cosign: verify](https://docs.sigstore.dev/cosign/verifying/verify/) — verification workflow.  
- [Cosign Quick Start](https://docs.sigstore.dev/quickstart/quickstart-cosign/) — try signing/verifying quickly.  
- [Cosign GitHub](https://github.com/sigstore/cosign) — install, releases, README examples.

**Image scanning (Trivy)**  
- [Trivy](https://aquasecurity.github.io/trivy/) — main site and overview.  
- [Trivy User Guide (docs)](https://aquasecurity.github.io/trivy/docs/) — full docs; use left nav for Scanners, Kubernetes, etc.

**Kubernetes / supply chain**  
- [Verify Signed Kubernetes Artifacts](https://kubernetes.io/docs/tasks/administer-cluster/verify-signed-artifacts/) — K8s release signing; same “verify before use” idea.  
- [Sigstore](https://www.sigstore.dev/) — project home, transparency logs, verification in pipelines/clusters.

**Optional (Docker / Notary)**  
- [Docker Content Trust](https://docs.docker.com/engine/security/trust/content_trust/) — Docker’s built-in signing (Notary). Note: Docker is [retiring DCT](https://www.docker.com/blog/retiring-docker-content-trust/) for official images; consider Sigstore or Notation instead.

### Practical tasks

- [ ] Install Trivy; scan your bank’s typical base image (e.g. `node:20-alpine`) and one app image. Note CRITICAL/HIGH; check if you’d block in CI.
- [ ] Install Cosign; sign a test image (e.g. local or Docker Hub); verify with `cosign verify`. (Keyless is fine: `cosign sign --yes <image>`, `cosign verify <image>`.)

---

## Progress log

| Date       | Done |
|-----------|------|
| —         | Gap 1 (runtimes) closed: CRI, containerd vs Docker+cri-dockerd, best practice, crictl, cgroup driver, config/registry/pause. |
| —         | Gap 2 (signing & scanning) closed: Sigstore/Cosign workflow, keyless vs key-based, private (own CA, internal registry, verify once at boundary), Trivy vulns/secrets/misconfig. |
| —         | **Topic 1 closed.** Understanding of flow sufficient; real practice = internal registry + verify/scan at import, key-based or own Fulcio for internal. |

---

## Links / refs

- **K8s official — Container Runtimes (containerd, CRI-O, Docker Engine, cri-dockerd):** <https://kubernetes.io/docs/setup/production-environment/container-runtimes/>
- containerd: <https://containerd.io/>
- nerdctl: <https://github.com/containerd/nerdctl>
- CRI-O: <https://cri-o.io/>
- Cosign (Sigstore): <https://docs.sigstore.dev/> and <https://docs.sigstore.dev/quickstart/quickstart-cosign/>
- Trivy: <https://aquasecurity.github.io/trivy/>
