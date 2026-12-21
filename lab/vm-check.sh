#!/usr/bin/env bash
# Runs inside a fresh Ubuntu VM (Multipass): the bug with the stock profiles,
# then the enforce + "allow all," + attach_disconnected variants of the child profile.
source "$(dirname "$0")/lib.sh"
: > "$OUT"

group "VM: system"
c 'cat /etc/os-release | head -5; uname -r'
c 'sudo apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq podman >/dev/null && echo podman-installed'
c "dpkg-query -W -f='\${Package} \${Version}\n' apparmor passt podman"
c 'sysctl kernel.apparmor_restrict_unprivileged_userns kernel.apparmor_restrict_unprivileged_unconfined'
c "sudo aa-status | grep -E 'podman|pasta|passt|unprivileged_userns'"
c 'grep -m1 -o -w avx2 /proc/cpuinfo || echo "no avx2"'
c "podman pull -q $IMG"
sudo cp /etc/apparmor.d/podman /root/podman.orig
endg

check() {
  local tag=$1 m
  m=$(klog_mark)
  if c 'podman unshare --rootless-netns true'; then record "$tag-unshare" PASS 'exit 0'; else record "$tag-unshare" FAIL 'non-zero exit'; fi
  c 'podman network exists labnet || podman network create labnet'
  c "podman run -d --name keep --network labnet $IMG sleep 600"
  show_pasta
  record "$tag-label" INFO "pasta: $(for p in $(pasta_pids); do cat /proc/$p/attr/current; done | sort -u | tr '\n' ' ')"
  if c "podman run --rm --network labnet $IMG wget -q -O /dev/null http://example.com"; then record "$tag-egress" PASS 'bridge egress'; else record "$tag-egress" FAIL 'bridge egress'; fi
  if c "podman run --rm $IMG wget -q -O /dev/null http://example.com"; then record "$tag-pasta-net" PASS 'default network'; else record "$tag-pasta-net" FAIL 'default network'; fi
  if c 'podman rm -f -t 0 keep'; then record "$tag-teardown" PASS 'bridge teardown'; else record "$tag-teardown" FAIL 'bridge teardown'; fi
  klog_since "$m"
}

group "VM: stock profiles"
check V1
endg

group "VM: allow all + attach_disconnected + Stefano's child profile with m"
c "sudo bash $LAB_DIR/apply.sh fix-aa-ad-m"
c "sudo aa-status | grep -E 'podman|pasta'"
check V2
endg

group "VM: allow all + attach_disconnected + the full child profile with m"
sudo cp /root/podman.orig /etc/apparmor.d/podman
c "sudo bash $LAB_DIR/apply.sh fix-aa-ad-full-m"
check V3
endg

summary "vm on $(uname -m)"
