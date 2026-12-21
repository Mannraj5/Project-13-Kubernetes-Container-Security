#!/usr/bin/env bash
# Give developer sam.dev a client certificate that expires after 24 hours, and a kubeconfig.
# The private key and kubeconfig stay in ~/.kube, outside the repo. Run from the repo root
# after applying k8s/namespaces.yaml and k8s/rbac-developer.yaml.
set -euo pipefail
umask 077
user=sam.dev
out="$HOME/.kube/sam.kubeconfig"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# CN becomes the Kubernetes user name, O becomes the group the RoleBinding points at
openssl req -new -newkey rsa:3072 -nodes -keyout "$tmp/sam.key" -out "$tmp/sam.csr" \
  -subj "/O=harbourline:developers/CN=$user" 2>/dev/null

kubectl delete csr "$user" --ignore-not-found >/dev/null
kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: $user
spec:
  request: $(base64 -w0 < "$tmp/sam.csr")
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400
  usages: ["client auth"]
EOF
kubectl certificate approve "$user"

for _ in $(seq 30); do
  kubectl get csr "$user" -o jsonpath='{.status.certificate}' | base64 -d > "$tmp/sam.crt"
  [ -s "$tmp/sam.crt" ] && break
  sleep 1
done
[ -s "$tmp/sam.crt" ] || { echo "The certificate was not issued"; exit 1; }

server="$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')"
kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' \
  | base64 -d > "$tmp/ca.crt"

rm -f "$out"
export KUBECONFIG="$out"
kubectl config set-cluster p13 --server="$server" --certificate-authority="$tmp/ca.crt" --embed-certs=true
kubectl config set-credentials "$user" --client-certificate="$tmp/sam.crt" --client-key="$tmp/sam.key" --embed-certs=true
kubectl config set-context "$user" --cluster=p13 --user="$user" --namespace=notes
kubectl config use-context "$user"
openssl x509 -in "$tmp/sam.crt" -noout -subject -enddate
echo "kubeconfig: $out"
