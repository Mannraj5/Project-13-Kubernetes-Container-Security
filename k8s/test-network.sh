#!/usr/bin/env bash
# Try three connections. Run before and after applying k8s/network-policies.yaml.
url=http://notes.notes/healthz

try() { # label, command...
  local label="$1" out; shift
  if out="$("$@" 2>&1)"; then echo "$label: CONNECTED"
  elif grep -qiE 'timed out|timeout' <<<"$out"; then echo "$label: BLOCKED (timed out)"
  else echo "$label: ERROR: $(tail -n1 <<<"$out")"; fi
}

try "notes-client -> app " kubectl -n lab-client exec notes-client -- curl -sS -f -m 5 -o /dev/null "$url"
try "outsider     -> app " kubectl -n default exec outsider -- curl -sS -f -m 5 -o /dev/null "$url"
try "app -> internet     " kubectl -n notes exec deploy/notes -- python3 -c \
  'import socket; socket.create_connection(("1.1.1.1", 443), 5).close()'
