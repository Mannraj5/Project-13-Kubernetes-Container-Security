# Control map

Each control in this lab, the standard it maps to and how it was tested. The test column
is filled in as each lab step is done.

| Control | Where | CIS Kubernetes Benchmark | NSA/CISA Kubernetes Hardening Guide | Tested |
|---|---|---|---|---|
| Minimal, non-root image | `app/Dockerfile` | 5.2.6 / 5.2.7 (non-root, minimise admission of root containers) | Pod security: non-root containers, immutable file systems | step 2 |
| Image scanning gate | `supply-chain.yml` | - | Vulnerability scanning | step 4 |
| SBOM + signed image | `supply-chain.yml` | - | Supply chain (image provenance) | steps 4-5 |
| Only signed images admitted | `verify-image-signatures.yaml` | 5.5.1 (image provenance via admission control) | Supply chain, admission control | step 11 |
| No privileged containers | `disallow-privileged.yaml`, PSA restricted | 5.2.2 | Pod security | step 11 |
| Resource limits | `require-requests-limits.yaml` | - | Resource policies (DoS) | step 11 |
| Pod Security restricted | `k8s/namespaces.yaml` | 5.2.1 (policy control mechanism in place) | Pod security | step 9 |
| Least-privilege RBAC | `k8s/rbac-developer.yaml` | 5.1.1-5.1.6 | Authentication and authorisation | step 8 |
| No SA token mounted | `k8s/app.yaml` | 5.1.6 | Pod security (service account tokens) | step 9 |
| Default-deny NetworkPolicy | `k8s/network-policies.yaml` | 5.3.2 | Network separation and hardening | step 9 |
| Runtime detection | `falco/` | - | Threat detection, logging | step 13 |
| CIS benchmark scan | kube-bench | sections 1-5 | Periodic review | step 7 |

Section numbers follow the CIS Kubernetes Benchmark; confirm them against the version
kube-bench reports in step 7 and correct any that moved.
