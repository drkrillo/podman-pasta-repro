#!/usr/bin/env bash
# Why the child profile needs "m" on /usr/bin/pasta on arm64 and not on x86_64.
here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib.sh"
: > "$OUT"
sudo apt-get update -qq
pristine_profiles

group "The binary and the loader"
c 'uname -m'
c 'ldd --version | head -1'
c 'readelf -n /usr/bin/pasta | grep -i -A1 feature'
c 'readelf -n /usr/bin/sleep | grep -i -A1 feature'
endg

group "Where profiles get m on their own program"
c 'grep -rn exec_path /etc/apparmor.d/abstractions/ | head -20'
c 'grep -n exec_path /etc/apparmor.d/usr.bin.pasta /etc/apparmor.d/podman'
endg

try_child() {
  local id=$1 m
  m=$(klog_mark)
  if c 'sudo aa-exec -p podman//pasta -- /usr/bin/pasta --version | head -1'; then :; fi
  out=$(sudo aa-exec -p podman//pasta -- /usr/bin/pasta --version 2>&1 | head -1)
  case "$out" in pasta*) record "$id" PASS "$out" ;; *) record "$id" FAIL "${out:-no output}" ;; esac
  klog_since "$m"
}

group "The child profile alone, without podman: only r on /usr/bin/pasta"
c "sudo bash $here/apply.sh fix-local"
c "sudo aa-status | grep -E 'podman|pasta'"
try_child W1-child-r
endg

group "The same child with mr"
c "sudo sed -i 's|/usr/bin/pasta r,|/usr/bin/pasta mr,|' /etc/apparmor.d/local/podman"
c 'sudo apparmor_parser -r /etc/apparmor.d/podman'
try_child W2-child-mr
endg

group "The child with an attachment path and only r"
c "sed 's/^  //' $here/podman-pasta-child-attach.snippet | sudo tee /etc/apparmor.d/local/podman"
c 'sudo apparmor_parser -r /etc/apparmor.d/podman'
try_child W3-child-attach-r
endg

group "pasta's own profile, for comparison"
m=$(klog_mark)
out=$(sudo aa-exec -p pasta -- /usr/bin/pasta --version 2>&1 | head -1)
echo "$out"
case "$out" in pasta*) record W4-global PASS "$out" ;; *) record W4-global FAIL "${out:-no output}" ;; esac
klog_since "$m"
endg

sudo rm -f /etc/apparmor.d/local/podman
sudo apparmor_parser -r /etc/apparmor.d/podman
summary "why arm64 needs m, on $(uname -m)"
