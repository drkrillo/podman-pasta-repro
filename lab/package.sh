#!/usr/bin/env bash
# Rebuild Ubuntu's apparmor source package with the child profile, the way an
# Ubuntu patch is prepared, and check the rebuilt package on the runner.
source "$(dirname "$0")/lib.sh"
: > "$OUT"
VARIANT=${1:-fix-da}
case "$VARIANT" in
  fix-da)         MODE="sed -i 's/flags=(unconfined)/flags=(default_allow)/' profiles/apparmor.d/podman"; SNIP=podman-pasta-child.snippet ;;
  fix-da-full)    MODE="sed -i 's/flags=(unconfined)/flags=(default_allow)/' profiles/apparmor.d/podman"; SNIP=podman-pasta-child-full.snippet ;;
  fix-aa-ad-full) MODE="sed -i -e 's/flags=(unconfined)/flags=(attach_disconnected)/' -e 's/^  userns,\$/  allow all,\\n  userns,/' profiles/apparmor.d/podman"; SNIP=podman-pasta-child-full.snippet ;;
  fix-aa-ad-m)    MODE="sed -i -e 's/flags=(unconfined)/flags=(attach_disconnected)/' -e 's/^  userns,\$/  allow all,\\n  userns,/' profiles/apparmor.d/podman"; SNIP=podman-pasta-child-m.snippet ;;
esac
export DEBFULLNAME='Lab Test' DEBEMAIL='lab@example.invalid'
export QUILT_PATCHES=debian/patches QUILT_REFRESH_ARGS='-p ab --no-timestamps --no-index'
W="$RUNNER_TEMP/pkg"
mkdir -p "$W" && cd "$W" || exit 1
CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")

group "Source repositories"
c 'cat /etc/apt/sources.list.d/ubuntu.sources'
c "sudo sed -i 's/^Types: deb\$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources"
c 'sudo apt-get update -qq'
pristine_profiles
c 'apt-cache policy apparmor | head -8'
c "apt-cache showsrc apparmor | grep -E '^(Package|Binary|Version|Maintainer|Original-Maintainer|Vcs-Git|Vcs-Browser|Homepage):'"
endg

group "Tools and build dependencies"
c 'time sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends devscripts quilt lintian dpkg-dev fakeroot build-essential ubuntu-dev-tools >/dev/null && echo tools-ok'
c 'time sudo DEBIAN_FRONTEND=noninteractive apt-get build-dep -y -qq apparmor >/dev/null && echo build-deps-ok'
endg

group "Get the source"
c 'apt-get source apparmor 2>&1 | tail -20'
c 'ls -la'
SRC=$(find . -maxdepth 1 -mindepth 1 -type d -name 'apparmor-*' | head -1)
cd "$SRC" || exit 1
OLD=$(dpkg-parsechangelog -S Version)
c 'dpkg-parsechangelog'
c 'head -40 debian/changelog'
c 'cat debian/patches/series'
c 'ls debian/patches | wc -l'
c 'grep -rn podman debian/ | head -20'
c 'cat profiles/apparmor.d/podman'
c 'diff -u profiles/apparmor.d/podman /etc/apparmor.d/podman && echo "same as the installed file"'
c "grep -n -E '^(Source|Maintainer|XSBC-Original-Maintainer|Uploaders|Vcs-|Homepage|Standards-Version)' debian/control"
c 'ls debian/'
c 'grep -rn "apparmor.d" debian/*.install debian/rules 2>/dev/null | head -20'
c "grep -n -E '^[a-zA-Z_-]+:' profiles/Makefile | head -40"
c 'ls debian/tests 2>/dev/null && cat debian/tests/control 2>/dev/null'
endg

group "Patch with quilt"
c 'quilt push -a | tail -3'
c 'quilt new ubuntu/lp2154379-podman-pasta-child-profile.patch'
c 'quilt add profiles/apparmor.d/podman'
c "$MODE"
c "python3 $LAB_DIR/insert-snippet.py profiles/apparmor.d/podman podman $LAB_DIR/$SNIP"
c 'quilt diff'
c 'apparmor_parser -Q -K profiles/apparmor.d/podman && echo "the profile parses"'
c 'quilt refresh'
quilt header -r <<'HDR'
Description: run pasta in a child profile of podman
 Since podman got its own profile, the SIGTERM it sends to pasta when it
 tears down a rootless network namespace carries the label "podman", and
 pasta's profile refuses it. Run pasta in a child profile of podman that
 accepts SIGTERM from podman. The podman profile has to leave unconfined
 mode for this, because unconfined mode ignores exec transition rules.
Author: Lab Test <lab@example.invalid>
Bug-Ubuntu: https://bugs.launchpad.net/ubuntu/+source/passt/+bug/2154379
Bug-Debian: https://bugs.debian.org/1100135
Forwarded: no
Last-Update: 2026-12-21
---
HDR
c 'quilt header'
c 'quilt pop -a | tail -2'
c 'tail -3 debian/patches/series'
c 'cat debian/patches/ubuntu/lp2154379-podman-pasta-child-profile.patch'
endg

group "Changelog"
# The next SRU version has to be higher than anything already in the series,
# -proposed included (a version string can only be uploaded once).
c "rmadison -u ubuntu -s $CODENAME,$CODENAME-updates,$CODENAME-security,$CODENAME-proposed apparmor"
LATEST=$OLD
for v in $(rmadison -u ubuntu -s "$CODENAME,$CODENAME-updates,$CODENAME-security,$CODENAME-proposed" apparmor 2>/dev/null | awk -F'|' '/source/ {gsub(/ /,"",$2); print $2}'); do
  dpkg --compare-versions "$v" gt "$LATEST" && LATEST=$v
done
NEW=$(python3 -c "
import re, sys
v = sys.argv[1]
m = re.search(r'(\\d+)$', v)
print(v[:m.start()] + str(int(m.group(1)) + 1) if m and re.search(r'(ubuntu\\d+\\.|~\\d+\\.\\d+\\.)\\d+$', v) else v + '.1')
" "$LATEST")
echo "source version: $OLD  newest in $CODENAME: $LATEST"
echo "old version: $OLD  new version: $NEW  series: $CODENAME"
c "dch -v '$NEW' -D '$CODENAME' --force-distribution 'd/p/u/lp2154379-podman-pasta-child-profile.patch: run pasta in a child profile of podman that accepts SIGTERM from it, so podman can tear down rootless network namespaces again (LP: #2154379)'"
c 'head -12 debian/changelog'
endg

group "Source package and debdiff"
c 'dpkg-buildpackage -S -us -uc -d 2>&1 | tail -15'
c 'ls -la ..'
OLDV=${OLD#*:}
NEWV=${NEW#*:}
c "debdiff ../apparmor_${OLDV}.dsc ../apparmor_${NEWV}.dsc > ../lp2154379.debdiff; cat ../lp2154379.debdiff"
endg

group "Binary build"
c 'time DEB_BUILD_OPTIONS="nocheck parallel=$(nproc)" dpkg-buildpackage -b -us -uc > ../build.log 2>&1; echo "build rc=$?"; tail -30 ../build.log'
c 'ls -la ../*.deb'
c "dpkg-deb -c ../apparmor_${NEWV}_*.deb | grep -E 'apparmor.d/(podman|local)'"
c "dpkg-deb -f ../apparmor_${NEWV}_*.deb Package Version Depends"
endg

group "Lintian"
c "lintian ../apparmor_${NEWV}_source.changes 2>&1 | head -40"
c "lintian ../apparmor_${NEWV}_$(dpkg --print-architecture).changes 2>&1 | head -40"
endg

group "Install the rebuilt packages"
debs=()
for d in ../*.deb; do
  p=$(dpkg-deb -f "$d" Package)
  if dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed'; then debs+=("$d"); fi
done
echo "rebuilt packages that are installed here: ${debs[*]}"
c "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --allow-downgrades ${debs[*]} 2>&1 | tail -15"
c 'apt-cache policy apparmor | head -4'
c 'cat /etc/apparmor.d/podman'
c "sudo aa-status | grep -E 'podman|pasta'"
endg

group "Test the rebuilt package"
c "podman pull -q $IMG"
m=$(klog_mark)
if c 'podman unshare --rootless-netns true'; then record P1-unshare PASS 'exit 0 with the rebuilt package'; else record P1-unshare FAIL 'non-zero exit'; fi
c 'podman network create labnet'
c "podman run -d --name keep --network labnet $IMG sleep 600"
show_pasta
record P2-label INFO "pasta: $(for p in $(pasta_pids); do cat /proc/$p/attr/current; done | sort -u | tr '\n' ' ')"
if c "podman run --rm --network labnet $IMG wget -q -O /dev/null http://example.com"; then record P3-egress PASS 'bridge egress'; else record P3-egress FAIL 'bridge egress'; fi
if c "podman run --rm $IMG wget -q -O /dev/null http://example.com"; then record P4-pasta-net PASS 'default network'; else record P4-pasta-net FAIL 'default network'; fi
if c 'podman rm -f -t 0 keep'; then record P5-teardown PASS 'bridge teardown'; else record P5-teardown FAIL 'bridge teardown'; fi
klog_since "$m"
endg

group "Artifacts for the guide"
mkdir -p "$RUNNER_TEMP/out"
cp ../lp2154379.debdiff debian/patches/ubuntu/lp2154379-podman-pasta-child-profile.patch "$RUNNER_TEMP/out/" 2>/dev/null
c "ls -la $RUNNER_TEMP/out"
endg

summary "package ($VARIANT) on $(uname -m)"
