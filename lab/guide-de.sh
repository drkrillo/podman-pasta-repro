#!/usr/bin/env bash
# Parts A (user namespaces), D and E of the guide, block by block, as the guide shows them.
here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib.sh"
source "$here/blocks.sh"
group "Setup: the state that part B leaves"
sudo apt-get update -qq
pristine_profiles
podman pull -q "$IMG" >/dev/null
podman network create labnet >/dev/null
podman run -d --name solo "$IMG" sleep 600 >/dev/null
podman run -d --name keep --network labnet "$IMG" sleep 600 >/dev/null
podman ps --format '{{.Names}} {{.Networks}}'
endg
run_blocks "$here/guide-de.blocks"
