# Design notes

Decisions made while setting up the lab, and why.

## 1. kind inside WSL2, not minikube or Docker Desktop

Docker Engine already runs in WSL2 Ubuntu for the Project 9 SIEM, and VirtualBox cannot
use VT-x on this PC because Windows Memory Integrity is on. kind runs each node as a
container on that same engine, so nothing new has to be installed on Windows. Trade-off:
the WSL VM is capped at 8 GB, so the Project 9 Elastic containers are stopped during lab
sessions.

## 2. The app uses the standard library only

With no pip dependencies, every vulnerability in the image scan comes from the base image.
That makes the before/after comparison about the base image and user choice, which is the
point of the step.

## 3. Distroless, non-root, read-only root filesystem

`gcr.io/distroless/python3-debian13:nonroot`: no shell and no package manager, UID 65532.
In the pod, `readOnlyRootFilesystem`, all capabilities dropped, no privilege escalation,
RuntimeDefault seccomp and no service account token. It also means a shell inside the app
container is impossible, which is why the Falco custom rule flags *any* process other than
Python in the notes namespace.

## 4. Keyless signing with cosign

No signing key to create, store or rotate. The signature is bound to the GitHub Actions
OIDC identity of `supply-chain.yml` on `refs/heads/main` and logged in Rekor. The Kyverno
policy trusts exactly that identity, so an image built on a branch, in a fork or on my PC
is rejected.

cosign v3 writes signatures in the new Sigstore bundle format by default. Kyverno 1.20
reads it without extra settings (checked 21 Dec 2026).

## 5. Kyverno ValidatingPolicy / ImageValidatingPolicy, not ClusterPolicy

Kyverno 1.20 treats `ClusterPolicy` as legacy (deprecation warnings). The new CEL-based
types are used instead. Policies only apply to namespaces labelled
`lab.harbourline/policy=enforce` (and `signed-images=required` for signatures), so
kube-system, Kyverno and Falco are not affected.

## 6. Two layers at admission

Pod Security Admission `restricted` on `notes` and Kyverno on top. In `kyverno-tests`
PSA only warns, so the admission tests prove the Kyverno policies block on their own.

**Gap found while testing:** the first version of the signature policy only matched `pods`.
`kubectl debug` adds a container through `pods/ephemeralcontainers`, so an unsigned busybox
image got into a running notes pod. The policy now matches that resource as well: unsigned
debug images are rejected and signed ones still work. Kyverno also needed read access to it
for background reports (`policies/kyverno/reports-rbac.yaml`).

The first NetworkPolicy test had a similar flaw. Its "blocked" pod was in `lab-client`, which
has its own default deny, so it proved nothing about the app's policy. The `outsider` pod now
sits in a namespace with no policies.

## 7. Falco with the modern eBPF probe

No kernel module to build against the WSL kernel. The WSL2 kernel (6.18) has BTF
(`/sys/kernel/btf/vmlinux` present, checked 20 Dec 2026), which the modern probe needs.

Two problems found while testing the custom rules:

- The write rule used Falco's `open_write` macro, which only matches writes that succeed.
  The app's file system is read-only, so every attempt fails and the rule could never fire.
  It now matches the attempt itself.
- The process rule also fired on `runc init`, which runs at every container start. That is
  now excluded.

## 8. Accepted Trivy config findings (`.trivyignore`)

| ID | Finding | Why accepted |
|---|---|---|
| KSV-0125 | Image from an untrusted registry (GHCR, curlimages) | Registry name is a weak signal. The notes namespace only admits images signed by this repo's workflow, which is a stronger control. |
| KSV-0048 | Developer role can update/patch Deployments | Shipping the app is the role's purpose. It cannot create pods directly, exec, read Secrets or leave the namespace, and every pod it causes still passes PSA restricted and Kyverno. |

## Tool versions used

| Tool | Version |
|---|---|
| kind | v0.33.0 (node image v1.37.0) |
| kubectl | v1.37.4 |
| Helm | v4.3.3 |
| Docker Engine (WSL2) | 29.10.1 |
| Trivy | 0.77.0 |
| Syft | v1.58.0 |
| cosign | v3.1.7 |
| Kyverno | v1.20.0 |
| Falco chart | falco-9.2.2 (Falco 0.45.2) |
| kube-bench | v0.17.0 |
