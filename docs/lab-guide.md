# Lab guide

Everything runs on my PC: kind inside the WSL2 Ubuntu that already has Docker Engine
(set up in Project 9). Cost: US$0. One step per session block; each step ends with what
to record and which screenshot to take for `evidence/`.

Commands are run in the WSL shell (`wsl -d Ubuntu-26.04`) from the repo folder:
`cd /mnt/d/projects/project-13-kubernetes-container-security`.

## Before every session: free RAM

WSL is capped at 8 GB (`.wslconfig`). The Project 9 Elastic containers start on their own
and use about 4 GB, so stop them first and start them again only when Project 9 needs them.

```bash
docker stop kibana-local-dev es-local-dev     # Project 9 SIEM, safe to stop
free -g                                        # want 5+ GB free before creating the cluster
```

## Step 1 - Install the tools in WSL (checksum verified) - done 20 Dec 2026

Pinned versions (latest on 20 Dec 2026). Each one is downloaded from its GitHub release
and checked against the release checksums file before it goes into `/usr/local/bin`.

| Tool | Version | Why |
|---|---|---|
| kind | v0.33.0 | local cluster (node image v1.37.0) |
| kubectl | v1.37.4 | match the cluster version |
| helm | v4.3.3 | install Kyverno and Falco |
| trivy | 0.77.0 | image and config scanning |
| syft | v1.58.0 | SBOM |
| cosign | v3.1.7 | verify signatures locally |
| kyverno CLI | v1.20.0 | test policies offline before they reach the cluster |

Record: `kind version`, `kubectl version --client`, etc. in `docs/design-notes.md`.

## Step 2 - Before/after image scan

```bash
docker build -f app/Dockerfile.before -t notes:before app
docker build -f app/Dockerfile -t notes:after app
trivy image --severity CRITICAL,HIGH,MEDIUM,LOW notes:before > scan/before.txt
trivy image --severity CRITICAL,HIGH,MEDIUM,LOW notes:after  > scan/after.txt
docker image ls notes                                    # size before vs after
```

Record: counts by severity and image size for both, in `results/image-scan.md`. Explain
where the remaining findings in `after` come from (base image packages, fixed or not).
Evidence: `01-trivy-before-after.png`.

## Step 3 - SBOM

```bash
syft notes:after -o spdx-json=scan/sbom-local.spdx.json
syft notes:after -o table | head -40
```

Record: package count. The CI SBOM (step 4) is the one that gets signed.

## Step 4 - Publish the repo and run the pipeline (needs my OK)

1. Create the public GitHub repo `Project-13-Kubernetes-Container-Security` and push.
2. Watch the `supply-chain` workflow: tests, before/after table, gate, push to GHCR,
   SBOM, keyless sign, SBOM attestation, verify.
3. GitHub -> Packages -> `harbourline-notes` -> Package settings -> change visibility to
   **Public** (so kind can pull it and Kyverno can read the signature without credentials).

Evidence: `02-pipeline-run.png` (run summary with the scan table), `03-ghcr-package.png`.

## Step 5 - Verify the signature from my PC

```bash
DIGEST=ghcr.io/mannraj5/harbourline-notes@sha256:<from the run summary>
cosign verify "$DIGEST" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/Mannraj5/Project-13-Kubernetes-Container-Security/.github/workflows/supply-chain.yml@refs/heads/main
cosign verify-attestation --type spdxjson "$DIGEST" --certificate-oidc-issuer ... --certificate-identity ...
```

Also try the wrong identity (for example `@refs/heads/dev`) and record that it fails.
Evidence: `04-cosign-verify.png`.

## Step 6 - Create the cluster

Raise the file watcher limit once (WSL's default of 128 makes kube-proxy crash):

```bash
echo 'fs.inotify.max_user_instances=512' | sudo tee /etc/sysctl.d/99-kind.conf && sudo sysctl --system
```

```bash
bash cluster/create.sh
kubectl get nodes -o wide
```

## Step 7 - kube-bench (CIS Kubernetes Benchmark)

Run kube-bench as a Job on the control-plane node (job manifest from the kube-bench
v0.17.0 release, read before applying). Save the summary (PASS/FAIL/WARN per section) to
`results/kube-bench.md`. Sort each FAIL into: fixed, does not apply to a local kind
cluster (and why), or accepted. Re-run after fixes and record the new counts.
Evidence: `05-kube-bench-before-after.png`.

## Step 8 - Namespaces, Pod Security and developer RBAC

```bash
kubectl apply -f k8s/namespaces.yaml -f k8s/rbac-developer.yaml
```

Give `sam.dev` (group `harbourline:developers`) a 24-hour client certificate, signed through
a Kubernetes CertificateSigningRequest. The key and kubeconfig stay in `~/.kube`:

```bash
bash cluster/dev-access.sh
```

Test as that user:

```bash
export KUBECONFIG=~/.kube/sam.kubeconfig
kubectl auth whoami
kubectl get pods -n notes                      # allowed (empty until step 9)
kubectl get secrets -n notes                   # expect Forbidden
kubectl get pods -n kube-system                # expect Forbidden
for c in "patch deployments" "create pods/exec" "create rolebindings"; do echo "$c: $(kubectl auth can-i $c -n notes)"; done   # yes, no, no
unset KUBECONFIG
```

Client certificates cannot be revoked, which is why this one is short-lived. CIS 3.1.1 says
to use an identity provider (OIDC) for real users.

Evidence: `07-rbac-denied.png`.

## Step 9 - Deploy the app and test NetworkPolicies

`k8s/app.yaml` uses the signed digest from the pipeline. Deploy, test, add the policies and
run the same test again:

```bash
kubectl apply -f k8s/app.yaml -f k8s/lab-client.yaml
kubectl -n notes rollout status deploy/notes --timeout=5m
kubectl wait --for=condition=Ready pod/notes-client -n lab-client --timeout=5m
kubectl wait --for=condition=Ready pod/outsider -n default --timeout=5m
bash k8s/test-network.sh                       # all three connect
kubectl apply -f k8s/network-policies.yaml
bash k8s/test-network.sh                       # only notes-client connects
```

Evidence: `08-netpol.png`.

## Step 10 - Kyverno

Install (chart 3.10.0 is Kyverno v1.20.0), check the two pod policies offline, then apply:

```bash
# The chart's pre-install check gives up after 2 minutes, so download its image first
docker exec p13-worker crictl pull reg.kyverno.io/kyverno/kyverno-cli:v1.20.0
helm install kyverno kyverno --repo https://kyverno.github.io/kyverno --version 3.10.0 -n kyverno --create-namespace --wait --timeout 15m
kyverno apply policies/kyverno/disallow-privileged.yaml policies/kyverno/require-requests-limits.yaml --resource policies/tests/bad-pods.yaml -f policies/tests/values.yaml   # 2 fail
kubectl apply -f policies/kyverno/
kubectl get validatingpolicies,imagevalidatingpolicies     # all READY true after a few seconds
```

The values file gives the CLI the namespace labels; without it every policy is skipped.
Signatures are tested on the cluster in step 11.

## Step 11 - Admission tests

```bash
kubectl apply -f policies/tests/bad-pods.yaml 2>&1 | grep -v Warning    # all three rejected
POD=$(kubectl -n notes get pod -l app=notes -o name | head -1)
kubectl -n notes debug $POD --image=busybox:1.37 --profile=restricted -- sleep 5    # rejected
kubectl -n notes rollout restart deploy/notes    # signed app still admitted
kubectl -n notes rollout status deploy/notes
```

Evidence: `09-admission-rejected.png`.

## Step 12 - Falco

Chart 9.2.2 is Falco 0.45.2:

```bash
helm install falco falco --repo https://falcosecurity.github.io/charts --version 9.2.2 -n falco --create-namespace -f falco/values.yaml --set-file 'customRules.notes-rules\.yaml=falco/rules/notes-rules.yaml' --wait --timeout 20m
kubectl -n falco get pods
kubectl -n falco logs ds/falco -c falco | grep -iE 'modern|notes-rules'    # driver open, rules loaded
```

## Step 13 - Runtime detection

```bash
bash falco/test-alerts.sh
```

It opens a shell in a pod (default Falco rule), then tries to write to the app's read-only
folder and runs a program that is not the app (custom rules). Compare the time of each
action with its alert. Evidence: `11-falco-alerts.png`.

## Step 14 - Write-up

Fill `docs/control-map.md` (CIS Kubernetes Benchmark + NSA/CISA Hardening Guide),
`results/`, the README results table and the architecture diagram.

## Teardown (end of every session or at the end)

```bash
kind delete cluster --name p13
docker start es-local-dev kibana-local-dev     # only if Project 9 is needed
```

Nothing runs in the cloud except GitHub Actions and GHCR (free for public repos).
