# Runtime alerts

Falco 0.45.2 (modern eBPF probe) on the kind cluster, 22 Dec 2026, run with
[`falco/test-alerts.sh`](../falco/test-alerts.sh). Times are UTC.

| Action | Command started | Falco alert | Rule |
|---|---|---|---|
| Open a shell in the `outsider` pod | 11:45:50.4 | 11:45:51.4, Notice | Falco default: terminal shell in a container |
| Write to the app's read-only folder | 11:45:51.4 | 11:46:17.5, Warning | Custom: write to notes app directory |
| Run a program that is not the app | 11:46:26.6 | 11:46:27.3, Warning | Custom: unexpected process in notes app |

The shell and program alerts came within 1 second of starting the command. The write took
26 seconds from start to alert. The script only records when `kubectl exec` was started, not
when the write happened, so that figure is an upper limit and not Falco's delay.

The write itself failed with "Read-only file system", and the alert shows it (`EROFS`). The
shell test uses the curl pod because the app image has no shell to open.

## Limits

- Alerts only go to Falco's own log. A real setup would send them to a SIEM.
- Falco detects here, it does not block. Prevention comes from the image, Pod Security and
  Kyverno.
- Two faults in the custom rules were found and fixed before this run
  ([design notes](../docs/design-notes.md), section 7).

Evidence: [actions and alerts](../evidence/10-falco-alerts.png).
