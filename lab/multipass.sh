#!/usr/bin/env bash
# Try the guide's Multipass workflow on the runner: launch an Ubuntu VM and run
# vm-check.sh inside it. Needs KVM on the runner.
source "$(dirname "$0")/lib.sh"
: > "$OUT"
RELEASE=${1:-26.04}
NAME="lab-${RELEASE//[.:]/-}"

group "Host"
c 'ls -l /dev/kvm'
c 'grep -c -E "vmx|svm" /proc/cpuinfo'
command -v snap >/dev/null || c 'sudo apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq snapd >/dev/null && echo snapd-installed'
c 'snap version'
endg

group "Install Multipass"
c 'time sudo snap install multipass'
for _ in $(seq 1 30); do sudo multipass version >/dev/null 2>&1 && break; sleep 2; done
c 'sudo multipass version'
c 'sudo multipass find'
endg

group "Launch $RELEASE"
if c "time sudo multipass launch $RELEASE --name $NAME --cpus 2 --memory 4G --disk 15G"; then
  record M1-launch PASS "multipass launch $RELEASE"
else
  record M1-launch FAIL "multipass launch $RELEASE"
  summary "multipass $RELEASE"
  exit 0
fi
c 'sudo multipass list'
c "sudo multipass info $NAME"
endg

group "Snapshot of the clean VM"
c "sudo multipass stop $NAME"
c "sudo multipass snapshot $NAME --name limpio" && record M2-snapshot PASS 'snapshot limpio' || record M2-snapshot FAIL 'snapshot limpio'
c "sudo multipass list --snapshots"
c "sudo multipass start $NAME"
endg

group "Copy the lab and run it inside the VM"
c "sudo multipass transfer --help | head -20"
tar -C "$(dirname "$LAB_DIR")" -cz lab | sudo multipass exec "$NAME" -- tar -xz -C /home/ubuntu
c "sudo multipass exec $NAME -- ls /home/ubuntu/lab"
c "sudo multipass exec $NAME -- bash /home/ubuntu/lab/vm-check.sh"
endg

group "Back to the clean snapshot"
c "sudo multipass exec $NAME -- cat /etc/apparmor.d/local/podman"
c "sudo multipass stop $NAME"
c "sudo multipass restore $NAME.limpio --destructive" && record M3-restore PASS 'restore limpio' || record M3-restore FAIL 'restore limpio'
c "sudo multipass start $NAME"
c "sudo multipass exec $NAME -- bash -c 'cat /etc/apparmor.d/local/podman 2>&1; command -v podman || echo podman-not-installed'"
endg

summary "multipass $RELEASE"
