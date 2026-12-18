#!/usr/bin/env bash
# Change the AppArmor policy for one scenario. Run as root.
#   baseline    nothing: the profiles as Ubuntu ships them
#   workaround  the runner-images rule in pasta's own profile (actions/runner-images#15184)
#   fix-main    Stefano Brivio's child profile, added to /etc/apparmor.d/podman
#   fix-local   the same child profile, in /etc/apparmor.d/local/podman
set -eu
here=$(cd "$(dirname "$0")" && pwd)
case "${1:?scenario}" in
  baseline)
    echo 'no changes'
    ;;
  workaround)
    sed -i '$ i\  signal (receive) set=(term) peer=podman,' /etc/apparmor.d/usr.bin.pasta
    apparmor_parser -r /etc/apparmor.d/usr.bin.pasta
    tail -n 5 /etc/apparmor.d/usr.bin.pasta
    ;;
  fix-main)
    python3 "$here/insert-snippet.py" /etc/apparmor.d/podman podman "$here/podman-pasta-child.snippet"
    apparmor_parser -r /etc/apparmor.d/podman
    cat /etc/apparmor.d/podman
    ;;
  fix-local)
    if [ -e /etc/apparmor.d/local/podman ]; then
      echo "--- existing /etc/apparmor.d/local/podman:"
      cat /etc/apparmor.d/local/podman
    fi
    sed 's/^  //' "$here/podman-pasta-child.snippet" > /etc/apparmor.d/local/podman
    apparmor_parser -r /etc/apparmor.d/podman
    cat /etc/apparmor.d/local/podman
    ;;
  *)
    echo "unknown scenario: $1" >&2
    exit 2
    ;;
esac
