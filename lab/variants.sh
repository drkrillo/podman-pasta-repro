#!/usr/bin/env bash
# Rootless and rootful podman with the candidate profile and two variants of it.
here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib.sh"
: > "$OUT"
sudo apt-get update -qq
pristine_profiles
unset XDG_RUNTIME_DIR
sudo sysctl -w kernel.printk_ratelimit=0
podman pull -q "$IMG" >/dev/null
sudo podman pull -q "$IMG" >/dev/null
podman network exists labnet || podman network create labnet >/dev/null
mkdir -p /tmp/bctx && printf 'FROM %s\nRUN echo built > /built\n' "$IMG" > /tmp/bctx/Containerfile

run_checks() {
  local tag=$1 m out
  m=$(klog_mark)
  if c 'podman unshare --rootless-netns true'; then record "$tag-unshare" PASS 'rootless netns teardown'; else record "$tag-unshare" FAIL 'rootless netns teardown'; fi
  out=$(podman run --rm "$IMG" cat /proc/self/attr/current 2>&1); echo "rootless container: $out"; record "$tag-rootless-label" INFO "$out"
  c "podman run -d --name keep --network labnet $IMG sleep 600"
  c "ps -eo label,comm | grep -E 'pasta|conmon|catatonit|aardvark|sleep' | sort | uniq -c"
  if c 'podman rm -f -t 0 keep'; then record "$tag-teardown" PASS 'podman rm'; else record "$tag-teardown" FAIL 'podman rm'; fi
  if c 'podman build -q -t labbuild /tmp/bctx'; then record "$tag-build" PASS 'rootless build'; else record "$tag-build" FAIL 'rootless build'; fi
  out=$(sudo podman run --rm "$IMG" cat /proc/self/attr/current 2>&1); echo "rootful container: $out"; record "$tag-rootful-label" INFO "$out"
  if c "sudo podman run --rm $IMG wget -q -O /dev/null http://example.com"; then record "$tag-rootful-net" PASS 'rootful network'; else record "$tag-rootful-net" FAIL 'rootful network'; fi
  if c 'sudo podman build -q -t labbuild /tmp/bctx'; then record "$tag-rootful-build" PASS 'rootful build'; else record "$tag-rootful-build" FAIL 'rootful build'; fi
  klog_since "$m"
}

for v in stock cand-nocrun candidate cand-cp; do
  group "Profile: $v"
  if [ "$v" = stock ]; then
    c "sudo grep -E 'podman|crun' /sys/kernel/security/apparmor/profiles"
  else
    c "sudo bash $here/apply.sh $v" || { record "$v-load" FAIL 'profile does not load'; endg; continue; }
  fi
  run_checks "$v"
  endg
done
summary "variants on $(uname -m)"
