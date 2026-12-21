# Admission tests

Kyverno v1.20.0 on the kind cluster, 21 Dec 2026. Times (UTC) and responses are from the API
server audit log, which was turned on after the [kube-bench scan](kube-bench.md).

| Time | Attempt | Result | Policy |
|---|---|---|---|
| 12:23:40 | Create a privileged pod | Denied | `disallow-privileged-containers` |
| 12:23:42 | Create a pod with no resource requests or limits | Denied | `require-requests-limits` |
| 12:23:50 | Create a pod from an unsigned image (`nginx:stable`) | Denied | `verify-image-signatures` |
| 12:24:05 | `kubectl debug` an unsigned `busybox` into a running app pod | Denied | `verify-image-signatures` |
| after | Restart the signed app | Allowed, 2 new pods running | - |

The pods were created in `kyverno-tests`, where Pod Security only warns, so the refusals
come from Kyverno. No pod was created there.

The `kubectl debug` test is there because the first version of the signature policy missed
it. An unsigned image got into a running pod on a test cluster, and the policy was then
extended to `pods/ephemeralcontainers` ([design notes](../docs/design-notes.md), section 6).

Test pods: [`policies/tests/bad-pods.yaml`](../policies/tests/bad-pods.yaml).

Evidence: [all four refusals and the rollout](../evidence/09-admission-rejected.png).
