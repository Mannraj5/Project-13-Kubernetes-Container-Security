# Image scan: before and after

Trivy 0.77.0, scanned 21 Dec 2026, both images built from the same `app.py`.

| | `notes:before` | `notes:after` | Change |
|---|---|---|---|
| Base image | python:3.13 (Debian 13.8) | distroless python3-debian13:nonroot | |
| Disk size | 1.61 GB | 90.6 MB | -94% |
| Packages (Syft) | 482 | 38 | -92% |
| Critical | 4 | 0 | -100% |
| High | 359 | 41 | -89% |
| **Critical + high** | **363** | **41** | **-89%** |
| Medium | 1095 | 159 | -85% |
| Low | 1386 | 57 | -96% |
| Unknown | 187 | 13 | -93% |
| Total findings | 3031 | 270 | -91% |
| Different critical/high CVEs | 109 | 22 | -80% |
| Critical/high with a fix available | 5 | 0 | |

Trivy counts a CVE once per affected package, so one ImageMagick or Python CVE appears
several times. The "different CVEs" row removes those repeats.

## Why the number dropped

Only 5 of the 363 critical/high findings had a fix, so updating packages would have changed
very little. The drop comes from removing packages the app never needed: compilers, headers,
ImageMagick, the shell and the package manager.

## What is left in the hardened image

All 41 high findings are in Debian packages that ship with Python in the base image. None
had a fixed version in Debian on the scan date, so there was nothing to upgrade to.

| Package | High CVEs | Used by the app code? |
|---|---|---|
| Python 3.13 (4 packages) | 5 | The CVEs are in the HTML parser, TLS, XML and tarfile modules. The app only serves plain HTTP and JSON. |
| libsqlite3 | 6 | No |
| libexpat (XML) | 5 | No |
| util-linux (libuuid1) | 4 | No, the CVEs are in mount and nsenter |
| krb5 (4 packages) | 1 | No |
| ncurses (2 packages) | 1 | No |

"Not used" lowers the risk but does not remove it, so these are accepted for now and not
hidden. The pipeline fails on any critical/high finding that has a fix, and Dependabot
checks for a newer base image every month.

## SBOM

Syft 1.58.0 lists 38 packages in the hardened image, all Debian packages, which matches
the 38 Trivy scanned. The SBOM made in the pipeline is the one that gets signed.

Evidence: [Trivy output](../evidence/01-trivy-before-after.png).
