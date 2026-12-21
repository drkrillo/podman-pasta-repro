#!/usr/bin/env bash
# Part F of the guide, block by block, as the guide shows them.
here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib.sh"
source "$here/blocks.sh"
group "Setup: stock profiles, image and network"
sudo apt-get update -qq
pristine_profiles
podman pull -q "$IMG" >/dev/null
podman network create labnet >/dev/null
endg
run_blocks "$here/guide-f.blocks"
