#!/usr/bin/env bash
# The same bug in miniature: a copy of sleep with its own profile, and signals
# sent from an unconfined shell and from the label "podman".
source "$(dirname "$0")/lib.sh"

group "Mini lab: one profile, two senders"
c 'ls /etc/apparmor.d/abi/'
ABI=$(ls /etc/apparmor.d/abi/ | sort -V | tail -1)
c 'sudo cp /usr/bin/sleep /usr/local/bin/lab-sleep'
sudo tee /etc/apparmor.d/lab-sleep >/dev/null <<EOF
abi <abi/$ABI>,
include <tunables/global>

profile lab-sleep /usr/local/bin/lab-sleep {
  include <abstractions/base>
}
EOF
c 'cat /etc/apparmor.d/lab-sleep'
c 'sudo apparmor_parser -r /etc/apparmor.d/lab-sleep'

m=$(klog_mark)
/usr/local/bin/lab-sleep 600 & pid=$!
sleep 0.5
echo "\$ cat /proc/$pid/attr/current"; cat "/proc/$pid/attr/current"; echo
c "/usr/bin/kill -s TERM $pid" && record mini-user-TERM delivered 'unconfined -> lab-sleep' || record mini-user-TERM refused 'unconfined -> lab-sleep'
wait "$pid" 2>/dev/null

/usr/local/bin/lab-sleep 600 & pid=$!
sleep 0.5
c "sudo aa-exec -p podman -- /usr/bin/kill -s TERM $pid" && record mini-podman-TERM delivered 'podman -> lab-sleep' || record mini-podman-TERM refused 'podman -> lab-sleep'
klog_since "$m"

c "sudo sed -i 's|  include <abstractions/base>|  include <abstractions/base>\n  signal (receive) set=(term) peer=podman,|' /etc/apparmor.d/lab-sleep"
c 'cat /etc/apparmor.d/lab-sleep'
c 'sudo apparmor_parser -r /etc/apparmor.d/lab-sleep'
echo "the same process ($pid) is still running: $(cat /proc/$pid/attr/current)"
m=$(klog_mark)
c "sudo aa-exec -p podman -- /usr/bin/kill -s USR1 $pid" && record mini-podman-USR1-after delivered 'after adding the rule' || record mini-podman-USR1-after refused 'after adding the rule'
c "sudo aa-exec -p podman -- /usr/bin/kill -s TERM $pid" && record mini-podman-TERM-after delivered 'after adding the rule' || record mini-podman-TERM-after refused 'after adding the rule'
wait "$pid" 2>/dev/null
klog_since "$m"

c 'sudo apparmor_parser -R /etc/apparmor.d/lab-sleep'
c 'sudo rm /etc/apparmor.d/lab-sleep /usr/local/bin/lab-sleep'
endg
