#!/usr/bin/env bash
# Part F of the guide, command by command, as the guide shows them.
source "$(dirname "$0")/lib.sh"
: > "$OUT"
r() { printf '$ %s\n' "$1"; eval "$1"; local rc=$?; printf '[exit %s]\n' "$rc"; return "$rc"; }

group "Setup (not in the guide: done in parts B and E)"
sudo apt-get update -qq
pristine_profiles
podman pull -q "$IMG" >/dev/null
podman network exists labnet || podman network create labnet >/dev/null
endg

group "F1 Stefano's child profile in local/podman"
r "sudo tee /etc/apparmor.d/local/podman >/dev/null <<'EOF'
/usr/bin/pasta Cx -> pasta,

profile pasta {
  /usr/bin/pasta r,

  signal (receive) set=(\"term\") peer=podman,

  include if exists <abstractions/pasta>
}
EOF"
r 'cat /etc/apparmor.d/local/podman'
r 'sudo apparmor_parser -r /etc/apparmor.d/podman'
r "sudo aa-status | grep -E 'podman|pasta'"
endg

group "F2 does it work?"
r 'podman unshare --rootless-netns true; echo "exit: $?"'
r 'podman run -d --name keep --network labnet docker.io/library/alpine:3.20 sleep 600'
r "ps -eo label,args | grep '[p]asta'"
record F2-label INFO "$(ps -eo label,comm | grep '[p]asta' | awk '{print $1}' | sort -u | tr '\n' ' ')"
r 'podman rm -f -t 0 keep'
endg

group "F3 why: the mode of the parent profile"
r "sudo grep -E 'podman|pasta' /sys/kernel/security/apparmor/profiles"
endg

group "F4 default_allow"
r 'sudo cp /etc/apparmor.d/podman /root/podman.orig'
r "sudo sed -i 's/flags=(unconfined)/flags=(default_allow)/' /etc/apparmor.d/podman"
r 'sudo apparmor_parser -r /etc/apparmor.d/podman'
r "sudo grep -E 'podman|pasta' /sys/kernel/security/apparmor/profiles"
r 'podman unshare --rootless-netns true; echo "exit: $?"'
endg

group "F5 enforce mode with allow all and attach_disconnected"
r 'sudo rm /etc/apparmor.d/local/podman'
r "sudo tee /etc/apparmor.d/podman >/dev/null <<'EOF'
abi <abi/5.0>,
include <tunables/global>

profile podman /usr/bin/podman flags=(attach_disconnected) {
  allow all,
  userns,
  @{exec_path} mr,

  /usr/bin/pasta Cx -> pasta,

  profile pasta flags=(attach_disconnected) {
    /usr/bin/pasta r,
    signal (receive) set=(\"term\") peer=podman,
    include if exists <abstractions/pasta>
    /tmp/** rw,
    owner @{HOME}/** w,
  }

  include if exists <local/podman>
}
EOF"
r 'sudo apparmor_parser -r /etc/apparmor.d/podman'
r "sudo grep -E 'podman|pasta' /sys/kernel/security/apparmor/profiles"
m=$(klog_mark)
r 'podman unshare --rootless-netns true; echo "exit: $?"'
podman unshare --rootless-netns true >/dev/null 2>&1 && record F5-unshare PASS 'allow all + attach_disconnected' || record F5-unshare FAIL 'allow all + attach_disconnected'
r 'podman run -d --name keep --network labnet docker.io/library/alpine:3.20 sleep 600'
r "ps -eo label,args | grep '[p]asta'"
record F5-label INFO "$(ps -eo label,comm | grep '[p]asta' | awk '{print $1}' | sort -u | tr '\n' ' ')"
r 'podman run --rm --network labnet docker.io/library/alpine:3.20 wget -q -O /dev/null http://example.com && echo "red ok"'
r 'podman rm -f -t 0 keep' && record F5-teardown PASS 'podman rm' || record F5-teardown FAIL 'podman rm'
r "sudo dmesg | grep 'apparmor=\"DENIED\"' | tail -n 5"
klog_since "$m"
endg

group "F6 back to the stock profile"
r 'sudo cp /root/podman.orig /etc/apparmor.d/podman'
r 'sudo apparmor_parser -r /etc/apparmor.d/podman'
r "sudo grep -E 'podman|pasta' /sys/kernel/security/apparmor/profiles"
endg

summary "guide part F on $(uname -m)"
