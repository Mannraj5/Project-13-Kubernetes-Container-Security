#!/usr/bin/env bash
# Do three suspicious things, then show the Falco alerts they raised.
# Both kind nodes share one kernel, so each Falco pod sees every event. Only the pod on the
# right node can fill in the Kubernetes names, so the output keeps the lines that have them.
start="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
now() { date -u +%H:%M:%S.%3N; }

echo "$(now) 1. open a shell in the outsider pod"
kubectl -n default exec -it outsider -- sh -c 'id; exit'
echo "$(now) 2. try to write to the app's folder"
kubectl -n notes exec deploy/notes -- python3 -c 'open("/app/x", "w")' 2>&1 | grep OSError
echo "$(now) 3. run a renamed program in the app container"
kubectl -n notes exec deploy/notes -- python3 -c \
  'import os; os.execv("/proc/self/exe", ["x", "-c", "print(\"ran\")"])'

sleep 5
echo; echo "Falco alerts:"
kubectl -n falco logs -l app.kubernetes.io/name=falco -c falco --since-time="$start" --tail=-1 |
  grep -E 'k8s_ns_name=(default|notes)' | grep -oE '^[^ ]+ .*(k8s_ns_name=[a-z]+)' |
  sed -E 's/^[0-9-]+T([0-9:]+\.[0-9]{3})[0-9]*\+0000/\1/; s/ \| evt_type.* command=/ | command=/; s/ terminal=.* k8s_pod_name=/ pod=/; s/ container_id=.*//; s/ k8s_ns_name=/ ns=/' | sort
