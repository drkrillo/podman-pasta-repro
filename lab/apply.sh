#!/usr/bin/env bash
# Change the AppArmor policy for one scenario. Run as root.
#   baseline      nothing: the profiles as Ubuntu ships them
#   workaround    the runner-images rule in pasta's own profile (actions/runner-images#15184)
#   fix-local     Stefano Brivio's child profile (Debian #1100135, msg 31), in local/podman
#   da-only       podman's profile in default_allow mode instead of unconfined, nothing else
#   fix-da        default_allow + Stefano's child profile, in /etc/apparmor.d/podman
#   fix-da-full   default_allow + the child profile with the rest of pasta's own rules
#   fix-allowall  enforce mode + "allow all," + Stefano's child profile
#   fix-aa-ad      enforce mode + "allow all," + attach_disconnected + Stefano's child profile
#   fix-aa-ad-full the same, with the child profile that carries pasta's own flags and rules
set -eu
here=$(cd "$(dirname "$0")" && pwd)
P=/etc/apparmor.d/podman
default_allow() { sed -i 's/flags=(unconfined)/flags=(default_allow)/' "$P"; }
allow_all_ad() {
  sed -i 's/flags=(unconfined)/flags=(attach_disconnected)/' "$P"
  sed -i 's/^  userns,$/  allow all,\n  userns,/' "$P"
}
case "${1:?scenario}" in
  baseline)
    echo 'no changes'
    ;;
  workaround)
    sed -i '$ i\  signal (receive) set=(term) peer=podman,' /etc/apparmor.d/usr.bin.pasta
    apparmor_parser -r /etc/apparmor.d/usr.bin.pasta
    tail -n 5 /etc/apparmor.d/usr.bin.pasta
    ;;
  fix-local)
    sed 's/^  //' "$here/podman-pasta-child.snippet" > /etc/apparmor.d/local/podman
    apparmor_parser -r "$P"
    cat /etc/apparmor.d/local/podman
    ;;
  da-only)
    default_allow
    apparmor_parser -r "$P"
    cat "$P"
    ;;
  fix-da)
    default_allow
    python3 "$here/insert-snippet.py" "$P" podman "$here/podman-pasta-child.snippet"
    apparmor_parser -r "$P"
    cat "$P"
    ;;
  fix-da-full)
    default_allow
    python3 "$here/insert-snippet.py" "$P" podman "$here/podman-pasta-child-full.snippet"
    apparmor_parser -r "$P"
    cat "$P"
    ;;
  fix-allowall)
    sed -i 's/ flags=(unconfined)//' "$P"
    sed -i 's/^  userns,$/  allow all,\n  userns,/' "$P"
    python3 "$here/insert-snippet.py" "$P" podman "$here/podman-pasta-child.snippet"
    apparmor_parser -r "$P"
    cat "$P"
    ;;
  fix-aa-ad)
    allow_all_ad
    python3 "$here/insert-snippet.py" "$P" podman "$here/podman-pasta-child.snippet"
    apparmor_parser -r "$P"
    cat "$P"
    ;;
  fix-aa-ad-full)
    allow_all_ad
    python3 "$here/insert-snippet.py" "$P" podman "$here/podman-pasta-child-full.snippet"
    apparmor_parser -r "$P"
    cat "$P"
    ;;
  *)
    echo "unknown scenario: $1" >&2
    exit 2
    ;;
esac
