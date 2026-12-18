#!/usr/bin/env bash
# Where the podman profile comes from upstream, whether anyone already proposed
# a change, and where the Ubuntu series and packages stand.
source "$(dirname "$0")/lib.sh"
: > "$OUT"
cd "$RUNNER_TEMP" || exit 1

group "Upstream AppArmor"
c 'git clone -q --depth 500 https://gitlab.com/apparmor/apparmor.git && git -C apparmor log -1 --format="%h %cd %s" --date=short'
c 'git -C apparmor log --format="%h %ad %an %s" --date=short -- profiles/apparmor.d/podman'
c 'cat apparmor/profiles/apparmor.d/podman'
c 'diff -u apparmor/profiles/apparmor.d/podman /etc/apparmor.d/podman && echo "same as Ubuntu 26.04"'
c 'git -C apparmor tag --sort=-creatordate | head -8'
c 'ls apparmor/profiles/apparmor.d | wc -l'
c 'grep -l "flags=(unconfined)" apparmor/profiles/apparmor.d/* | wc -l'
c 'grep -rn -E "[Cc]x( |,)|Cx ->" apparmor/profiles/apparmor.d | head -30'
c 'grep -rln -E "pasta|passt" apparmor/ | head -20'
c 'ls apparmor/profiles/apparmor.d/abstractions | head -80'
c 'sed -n "1,80p" apparmor/README.md'
c 'ls apparmor/; ls apparmor/profiles; grep -n -E "^[a-zA-Z_-]+:" apparmor/profiles/Makefile | head -30'
endg

group "Merge requests and issues about pasta or podman"
for q in pasta podman; do
  c "python3 $LAB_DIR/api.py gitlab-mrs $q"
  c "python3 $LAB_DIR/api.py gitlab-issues $q"
done
endg

group "Launchpad"
c "python3 $LAB_DIR/api.py series"
c "python3 $LAB_DIR/api.py bug"
c "python3 $LAB_DIR/api.py tasks"
c "python3 $LAB_DIR/api.py team ubuntu-sponsors"
c "python3 $LAB_DIR/api.py team ubuntu-sru"
endg

group "Archive versions"
c 'sudo apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends devscripts >/dev/null && echo ok'
c 'rmadison -u ubuntu apparmor passt podman'
c 'rmadison -u debian apparmor passt podman'
endg

summary "upstream"
