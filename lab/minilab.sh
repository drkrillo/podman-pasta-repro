#!/usr/bin/env bash
# The same bug in miniature, with the exact commands of the guide: a copy of
# sleep with its own profile, and SIGTERM from an unconfined shell and from
# the label "podman". Runs in one shell so that $! keeps working.
source "$(dirname "$0")/lib.sh"
r() { printf '$ %s\n' "$1"; eval "$1"; local rc=$?; printf '[exit %s]\n' "$rc"; return "$rc"; }

group "Mini lab: one profile, two senders"
r 'sudo cp /usr/bin/sleep /usr/local/bin/lab-sleep'
printf '$ %s\n' "sudo tee /etc/apparmor.d/lab-sleep >/dev/null <<'EOF' ... EOF"
sudo tee /etc/apparmor.d/lab-sleep >/dev/null <<'PROFILE'
abi <abi/5.0>,
include <tunables/global>

profile lab-sleep /usr/local/bin/lab-sleep {
  include <abstractions/base>
}
PROFILE
r 'cat /etc/apparmor.d/lab-sleep'
r 'sudo apparmor_parser -r /etc/apparmor.d/lab-sleep'
r 'lab-sleep 600 &'
sleep 0.5
r 'cat /proc/$!/attr/current; echo'
r 'kill -TERM $!' && record mini-user-TERM delivered 'unconfined -> lab-sleep' || record mini-user-TERM refused 'unconfined -> lab-sleep'
wait 2>/dev/null
r 'lab-sleep 600 &'
sleep 0.5
r 'sudo aa-exec -p podman -- kill -TERM $!' && record mini-podman-TERM delivered 'podman -> lab-sleep' || record mini-podman-TERM refused 'podman -> lab-sleep'
r "sudo dmesg | grep 'apparmor=\"DENIED\"' | tail -n 1"
r "sudo sed -i 's|  include <abstractions/base>|  include <abstractions/base>\n  signal (receive) set=(term) peer=podman,|' /etc/apparmor.d/lab-sleep"
r 'sudo apparmor_parser -r /etc/apparmor.d/lab-sleep'
r 'cat /proc/$!/attr/current; echo'
r 'sudo aa-exec -p podman -- kill -USR1 $!' && record mini-podman-USR1-after delivered 'after adding the rule' || record mini-podman-USR1-after refused 'after adding the rule'
r 'sudo aa-exec -p podman -- kill -TERM $!' && record mini-podman-TERM-after delivered 'after adding the rule' || record mini-podman-TERM-after refused 'after adding the rule'
wait 2>/dev/null
r 'sudo apparmor_parser -R /etc/apparmor.d/lab-sleep'
r 'sudo rm /etc/apparmor.d/lab-sleep /usr/local/bin/lab-sleep'
endg
