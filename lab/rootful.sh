#!/usr/bin/env bash
# Rootful podman and container labels, with the stock profile and with the candidate.
here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib.sh"
: > "$OUT"
sudo apt-get update -qq
pristine_profiles
sudo podman pull -q "$IMG" >/dev/null
podman pull -q "$IMG" >/dev/null

check() {
  local tag=$1 out
  c "sudo podman info --format '{{.Host.Security.AppArmorEnabled}}'"
  out=$(sudo podman run --rm "$IMG" cat /proc/self/attr/current 2>&1)
  echo "rootful container label: $out"
  record "$tag-rootful-label" INFO "$out"
  if c "sudo podman run --rm $IMG wget -q -O /dev/null http://example.com"; then record "$tag-rootful-net" PASS 'rootful network'; else record "$tag-rootful-net" FAIL 'rootful network'; fi
  c "sudo podman run -d --name rf $IMG sleep 600"
  c "ps -eo label,comm | grep -E 'conmon|sleep|catatonit' | sort | uniq -c"
  if c 'sudo podman rm -f -t 0 rf'; then record "$tag-rootful-rm" PASS 'rootful rm'; else record "$tag-rootful-rm" FAIL 'rootful rm'; fi
  out=$(podman run --rm "$IMG" cat /proc/self/attr/current 2>&1)
  echo "rootless container label: $out"
  record "$tag-rootless-label" INFO "$out"
}

group "Stock profile"
c "sudo grep -E 'podman|pasta|containers|crun' /sys/kernel/security/apparmor/profiles"
check R1
endg

group "Candidate profile"
c "sudo bash $here/apply.sh candidate"
check R2
endg
summary "rootful on $(uname -m)"
