#!/usr/bin/env bash
# Run the guide's blocks inside a fresh Multipass VM, like the reader's.
#   guide-vm.sh RELEASE BLOCKS-FILE
source "$(dirname "$0")/lib.sh"
: > "$OUT"
RELEASE=${1:-26.04}
BLOCKS=${2:-guide.blocks}
NAME="guide-${RELEASE//[.:]/-}"

group "Install Multipass"
command -v snap >/dev/null || c 'sudo apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq snapd >/dev/null && echo snapd-installed'
c 'sudo snap install multipass'
for _ in $(seq 1 30); do sudo multipass version >/dev/null 2>&1 && break; sleep 2; done
c 'sudo multipass version'
endg

group "Launch $RELEASE"
c "sudo multipass launch $RELEASE --name $NAME --cpus 2 --memory 4G --disk 15G" || exit 1
c "sudo multipass info $NAME"
tar -C "$(dirname "$LAB_DIR")" -cz lab | sudo multipass exec "$NAME" -- tar -xz -C /home/ubuntu
endg

sudo multipass exec "$NAME" -- bash /home/ubuntu/lab/guide-run.sh "$BLOCKS"
