# AppArmor lab: podman, pasta and the SIGTERM

Tests for [LP: #2154379](https://bugs.launchpad.net/ubuntu/+source/passt/+bug/2154379) on Ubuntu 26.04 runners (x86_64 and arm64).
The workflow `.github/workflows/lab-apparmor.yml` runs on pushes to `lab/**` branches.

| Job | What it does |
|---|---|
| `facts` | Versions, AppArmor setup, the profiles involved, process labels, and a mini lab that reproduces the bug with a copy of `sleep`. |
| `scenario` | The same tests under four policies: `baseline` (as shipped), `workaround` (rule in pasta's profile, as in actions/runner-images#15184), `fix-main` (child profile in `/etc/apparmor.d/podman`, as proposed in Debian #1100135) and `fix-local` (the same child profile in `local/podman`). |
| `package` | Rebuilds Ubuntu's `apparmor` source package with the child profile, then installs and tests it. |
| `upstream` | Where the podman profile comes from upstream, related merge requests, Ubuntu series and archive versions. |
| `multipass` | The same checks inside fresh Ubuntu VMs. |

Every script prints each command before running it, so the job logs read like a terminal session.
