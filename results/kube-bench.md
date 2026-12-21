# CIS Kubernetes Benchmark: before and after

kube-bench v0.17.0 on the kind cluster (Kubernetes v1.37.0), 21 Dec 2026. It ran the
`cis-2.0` profile, chosen by hand because this kube-bench release has no mapping for 1.37.

| Node | | PASS | FAIL | WARN |
|---|---|---|---|---|
| Control plane | before | 46 | 10 | 16 |
| | after | 55 | 2 | 15 |
| Worker | before | 17 | 2 | 6 |
| | after | 19 | 0 | 6 |
| **Total** | **before** | **63** | **12** | **22** |
| | **after** | **74** | **2** | **21** |

"Before" is a default kind cluster. "After" is the same cluster rebuilt with
[`cluster/create.sh`](../cluster/create.sh).

## Fixed (10)

| Check | Problem | Fix |
|---|---|---|
| 1.2.16 - 1.2.19 | No audit log, so no record of who did what | Audit log on, kept 30 days, 10 files of 100 MB, with [a policy](../cluster/audit-policy.yaml) that never logs secret values |
| 1.2.15, 1.3.2, 1.4.1 | Profiling on for the API server, controller manager and scheduler | `profiling=false` |
| 1.2.30 | Service account tokens get an extended lifetime | `service-account-extend-token-expiration=false` |
| 4.1.1, 4.1.9 | Kubelet service and config files readable by every user on the node | `chmod 600` on each node |

The flags are in [`cluster/kind-config.yaml`](../cluster/kind-config.yaml). The audit
policy also moved 3.2.1 from WARN to PASS. After the rebuild the log held entries for
reading secrets and none of them contained a request or response body.

## Accepted (2)

| Check | Why it is left |
|---|---|
| 1.1.12 etcd data directory owned by `etcd:etcd` | kubeadm runs etcd as root and the node has no `etcd` user. The directory is `700 root:root`, so only root can read it. |
| 1.2.5 API server verifies kubelet certificates | Each kubelet makes its own self-signed serving certificate, so there is no shared CA to check against. The nodes only talk over a Docker network on one PC. A real cluster should turn on `serverTLSBootstrap`, approve the certificates and set this flag. |

## Not covered

- The 21 WARNs are manual checks that kube-bench cannot decide. They were not worked
  through one by one. The one that matters most in production is 1.2.27: secrets are not
  encrypted at rest in etcd here.
- Section 5 (policies) was not run because every check in it is manual. The lab tests
  those controls directly in steps 8 to 11.

Evidence: [FAIL lines before and after](../evidence/05-kube-bench-before-after.png).
