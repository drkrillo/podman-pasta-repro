#!/usr/bin/env bash
# Runs inside a fresh Ubuntu VM (Multipass): the same steps the guide asks for.
source "$(dirname "$0")/lib.sh"
: > "$OUT"

group "VM: system"
c 'cat /etc/os-release | head -5; uname -r'
c 'sudo apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq podman >/dev/null && echo podman-installed'
c "dpkg-query -W -f='\${Package} \${Version}\n' apparmor passt podman"
c 'sysctl kernel.apparmor_restrict_unprivileged_userns kernel.apparmor_restrict_unprivileged_unconfined'
c "sudo aa-status | grep -E 'podman|pasta|passt|unprivileged_userns'"
c 'grep -m1 -o -w avx2 /proc/cpuinfo || echo "no avx2"'
endg

group "VM: the bug"
c "podman pull -q $IMG"
m=$(klog_mark)
if c 'podman unshare --rootless-netns true'; then record V1-unshare PASS 'stock profiles'; else record V1-unshare FAIL 'stock profiles'; fi
klog_since "$m"
endg

group "VM: the child profile in local/podman"
c "sudo bash $LAB_DIR/apply.sh fix-local"
c "sudo aa-status | grep -E 'podman|pasta'"
m=$(klog_mark)
if c 'podman unshare --rootless-netns true'; then record V2-unshare PASS 'with the child profile'; else record V2-unshare FAIL 'with the child profile'; fi
c 'podman network create labnet'
c "podman run -d --name keep --network labnet $IMG sleep 600"
show_pasta
if c "podman run --rm --network labnet $IMG wget -q -O /dev/null http://example.com"; then record V3-egress PASS 'bridge egress'; else record V3-egress FAIL 'bridge egress'; fi
if c 'podman rm -f keep'; then record V4-teardown PASS 'bridge teardown'; else record V4-teardown FAIL 'bridge teardown'; fi
klog_since "$m"
endg

summary "vm on $(uname -m)"
