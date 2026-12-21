# AppArmor lab: podman, pasta and the SIGTERM

Tests for [LP: #2154379](https://bugs.launchpad.net/ubuntu/+source/passt/+bug/2154379) on Ubuntu 26.04 runners (x86_64 and arm64).
The workflow `.github/workflows/lab-apparmor.yml` runs on pushes to `lab/**` branches.

| Job | What it does |
|---|---|
| `facts` | Versions, AppArmor setup, the profiles involved, process labels, and a mini lab that reproduces the bug with a copy of `sleep`. |
| `guide-vm` | The whole guide, block by block, in a fresh Multipass VM with 26.04 (`guide-run.sh` runs `guide.blocks`, generated from the guide). |
| `guide-arm` | The same blocks on an arm64 runner. |
| `guide-devel` | Part H for the development series, in a fresh 27.04 VM (`guide-devel.blocks`). |
| `variants` | Rootless and rootful podman (run, network, build, labels) with the stock profile, the candidate (`podman.candidate`) and two variants of it. |
| `rootful` | Rootful podman and container labels, with the stock profile and with the candidate (`rootful.sh`). |
| `guide-de` | Parts A, D and E of the guide, block by block (`blocks.sh` runs `guide-de.blocks`). |
| `guide-f` | Part F of the guide, block by block (`guide-f.blocks`). |
| `why-arm` | Why the child profile needs `m` on `/usr/bin/pasta` on arm64. |
| `sources` | The source lines and texts the guide quotes, read from AppArmor, the kernel, pasta, man pages and Launchpad. |
| `scenario` | The same tests under several policies: `baseline` (as shipped), `workaround` (rule in pasta's profile, as in actions/runner-images#15184), `fix-local` (the child profile proposed in Debian #1100135, in `local/podman`), and variants where podman's profile leaves unconfined mode (`default_allow`, or enforce mode with `allow all,` and `attach_disconnected`) so that its exec transition to the child profile can apply. |
| `package` | Rebuilds Ubuntu's `apparmor` source package with a child-profile variant, then installs and tests it. |
| `upstream` | Where the podman profile comes from upstream, related merge requests, Ubuntu series and archive versions. |
| `multipass` | The same checks inside fresh Ubuntu VMs. |

Every script prints each command before running it, so the job logs read like a terminal session.
