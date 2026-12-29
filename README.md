# Kubernetes and Container Security Lab

[![supply-chain](https://github.com/Mannraj5/Project-13-Kubernetes-Container-Security/actions/workflows/supply-chain.yml/badge.svg)](https://github.com/Mannraj5/Project-13-Kubernetes-Container-Security/actions/workflows/supply-chain.yml)
[![ci](https://github.com/Mannraj5/Project-13-Kubernetes-Container-Security/actions/workflows/ci.yml/badge.svg)](https://github.com/Mannraj5/Project-13-Kubernetes-Container-Security/actions/workflows/ci.yml)

**Video walkthrough (8 min):** [youtu.be/pWFDAbOi5n0](https://youtu.be/pWFDAbOi5n0)

[![Video walkthrough: Kubernetes and Container Security](https://img.youtube.com/vi/pWFDAbOi5n0/hqdefault.jpg)](https://youtu.be/pWFDAbOi5n0)

**Problem:** a container can be secure at build time and still be run as privileged,
swapped for an unsigned image, or exploited at run time. This lab secures one small app
across the whole lifecycle (build, deploy, run) on a local Kubernetes cluster, at no cost.

**Status:** complete, tested on 20-22 December 2026.

## What it covers

- **Build:** a hardened distroless, non-root image; Trivy before/after scan; SBOM with Syft.
- **Supply chain:** one GitHub Actions workflow tests, scans, publishes to GHCR, and signs
  the image keyless with cosign. The SBOM is attached as a signed attestation.
- **Deploy:** kind cluster, kube-bench (CIS Kubernetes Benchmark), Pod Security
  `restricted`, least-privilege RBAC for a developer, default-deny NetworkPolicies.
- **Admission:** Kyverno blocks privileged pods, pods without resource limits, and any
  image not signed by this repo's pipeline.
- **Run time:** Falco with the default rules plus custom rules for the distroless app.

## Results

| Check | Result |
|---|---|
| Image findings (critical/high), before -> after | 363 -> 41 (-89%), 0 critical left ([details](results/image-scan.md)) |
| Image size, before -> after | 1.61 GB -> 90.6 MB (-94%) |
| kube-bench (CIS) FAILs, before -> after | 12 -> 2, both accepted with reasons ([details](results/kube-bench.md)) |
| Image signature | verified for the pipeline on `main`, rejected for any other branch ([evidence](evidence/04-cosign-verify.png)) |
| Developer access (RBAC) | can update the app; secrets, exec, role changes and other namespaces refused ([evidence](evidence/07-rbac-denied.png)) |
| NetworkPolicies | allowed client connects; other namespaces and outbound internet blocked ([evidence](evidence/08-netpol.png)) |
| Privileged pod at admission | rejected by Kyverno ([details](results/admission-tests.md)) |
| Unsigned image at admission | rejected, as a new pod and through `kubectl debug` ([details](results/admission-tests.md)) |
| Falco alerts at run time | shell in a container detected within 1 second; write attempt and unknown program also detected ([details](results/falco-alerts.md)) |

## What testing found

Three of my own controls did not work as first written. Testing them showed it:

- The signature policy missed `kubectl debug`, so an unsigned image could be added to a
  running pod. The policy now covers it.
- A Falco rule for writes to the app folder could never fire, because it only counted
  writes that succeed and the file system is read-only.
- The first NetworkPolicy test used a pod that was already blocked by its own namespace, so
  it would have passed even with a broken app policy.

Details are in the [design notes](docs/design-notes.md) and [lab guide](docs/lab-guide.md).

## Architecture

```mermaid
flowchart LR
  subgraph GH["GitHub"]
    A[push to main] --> B[supply-chain.yml<br/>test, Trivy gate, build]
    B --> C[(GHCR image)]
    B --> D[Syft SBOM]
    B --> E[cosign keyless sign<br/>+ SBOM attestation]
    E --> R[(Rekor log)]
  end
  subgraph PC["My PC: WSL2 + kind"]
    K[Kyverno admission] -->|signed, limits,<br/>not privileged| N[notes namespace<br/>PSA restricted, default deny]
    F[Falco modern eBPF] -.watches.-> N
    L[lab-client] -->|HTTP 8080 only| N
  end
  C --> K
  R --> K
```

## Presentation

Slides with the talk track in the speaker notes:
[kubernetes-container-security.pptx](docs/presentation/kubernetes-container-security.pptx).
GitHub cannot preview it, so use **Download raw file** at the top right of the file view.
The recorded version is the [video walkthrough](https://youtu.be/pWFDAbOi5n0).

## Repo layout

| Path | What |
|---|---|
| `app/` | the notes API, unit tests, `Dockerfile` (hardened) and `Dockerfile.before` |
| `cluster/` | kind config, audit policy, create script, kube-bench job |
| `k8s/` | namespaces, deployment, RBAC, NetworkPolicies, test client |
| `policies/kyverno/` | admission policies; `policies/tests/` holds pods that must be rejected |
| `falco/` | Helm values, custom rules and the alert test |
| `.github/workflows/` | `supply-chain.yml` (build, scan, SBOM, sign) and `ci.yml` (config scan, gitleaks) |
| `docs/` | [lab guide](docs/lab-guide.md), [design notes](docs/design-notes.md), [control map](docs/control-map.md) |
| `docs/presentation/` | slide deck with the talk track in the notes |
| `results/`, `evidence/` | scan summaries and redacted screenshots |

## Run it

Needs WSL2 with Docker Engine and about 5 GB of free RAM. Follow the
[lab guide](docs/lab-guide.md); teardown is `kind delete cluster --name p13`.
