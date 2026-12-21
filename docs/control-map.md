# Control map

Each control in this lab, the standard it maps to and how it was tested. The test column
is filled in as each lab step is done.

| Control | Where | CIS Kubernetes Benchmark | NSA/CISA Kubernetes Hardening Guide | Tested |
|---|---|---|---|---|
| Minimal, non-root image | `app/Dockerfile` | 5.2.7 (minimise admission of root containers) | Pod security: non-root containers, immutable file systems | step 2 |
| Image scanning gate | `supply-chain.yml` | - | Vulnerability scanning | step 4 |
| SBOM + signed image | `supply-chain.yml` | - | Supply chain (image provenance) | steps 4-5 |
| Only signed images admitted | `verify-image-signatures.yaml` | 5.5.1 (image provenance, done with Kyverno instead of ImagePolicyWebhook) | Supply chain, admission control | step 11: [denied](../results/admission-tests.md) |
| No privileged containers | `disallow-privileged.yaml`, PSA restricted | 5.2.2 | Pod security | step 11: [denied](../results/admission-tests.md) |
| Resource limits | `require-requests-limits.yaml` | - | Resource policies (DoS) | step 11: [denied](../results/admission-tests.md) |
| Pod Security restricted | `k8s/namespaces.yaml` | 5.2.1 (policy control mechanism in place) | Pod security | step 9 |
| Least-privilege RBAC | `k8s/rbac-developer.yaml` | 5.1.1-5.1.6 | Authentication and authorisation | step 8: [denied as expected](../evidence/07-rbac-denied.png) |
| No SA token mounted | `k8s/app.yaml` | 5.1.6 | Pod security (service account tokens) | step 9 |
| Default-deny NetworkPolicy | `k8s/network-policies.yaml` | 5.3.2 | Network separation and hardening | step 9: [2 of 3 connections blocked](../evidence/08-netpol.png) |
| Runtime detection | `falco/` | - | Threat detection, logging | step 13 |
| API audit log | `cluster/audit-policy.yaml` | 1.2.16-1.2.19, 3.2.1 | Audit logging | step 7: 5 checks now pass |
| CIS benchmark scan | `cluster/kube-bench.yaml` | sections 1-4 | Periodic review | step 7: [12 -> 2 FAIL](../results/kube-bench.md) |

Section numbers follow the `cis-2.0` profile in kube-bench v0.17.0.
