#!/usr/bin/env bash
# Create the lab cluster and tighten the kubelet file permissions kind leaves at 644
# (CIS 4.1.1 and 4.1.9). Run from the repo root. Optional argument: cluster name.
set -euo pipefail
name="${1:-p13}"

# WSL's default of 128 is too low: kube-proxy crashes with "too many open files".
if [ "$(cat /proc/sys/fs/inotify/max_user_instances)" -lt 512 ]; then
  echo "Raise the inotify limit first (see docs/lab-guide.md, step 6)"; exit 1
fi
kind create cluster --name "$name" --config cluster/kind-config.yaml --wait 120s
for node in $(kind get nodes --name "$name"); do
  docker exec "$node" sh -c 'chmod 600 /etc/systemd/system/kubelet.service /etc/systemd/system/kubelet.service.d/*.conf /var/lib/kubelet/config.yaml'
  echo "permissions set on $node"
done
