#!/usr/bin/env bash
# Run the guide's blocks in order, in one shell, the way the reader runs them.
#   guide-run.sh BLOCKS-FILE [runner]
# "runner" restores the packaged AppArmor profiles first: the GitHub runner
# image ships a modified usr.bin.pasta.
here=$(cd "$(dirname "$0")" && pwd)
if [ "${2:-}" = runner ]; then
  source "$here/lib.sh"
  sudo apt-get update -qq
  pristine_profiles
  # The runner's sudo keeps XDG_RUNTIME_DIR, so "sudo podman" would put root-owned
  # files in the user's runtime directory. A normal Ubuntu sudo drops it.
  unset XDG_RUNTIME_DIR
fi
set +u
export USER=${USER:-$(id -un)}
source "$here/blocks.sh"
cd "$HOME" || exit 1
echo "user: $(id -un)  home: $HOME  arch: $(uname -m)  release: $(. /etc/os-release && echo "$VERSION_ID")"
run_blocks "$here/$1"
echo "##[group]AppArmor lines in the kernel log at the end"
sudo dmesg | grep -E 'apparmor="(DENIED|AUDIT)"' | tail -n 80
echo "##[endgroup]"
