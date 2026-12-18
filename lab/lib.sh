# shellcheck shell=bash
# Helpers shared by the lab scripts.
# Every command is printed before it runs, so the job log reads like a terminal session.
set -u
export LC_ALL=C.UTF-8
LAB_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
OUT="${RUNNER_TEMP:-/tmp}/lab-results.tsv"
IMG=docker.io/library/alpine:3.20
WEB=docker.io/library/nginx:1.27-alpine

group() { echo "::group::$*"; }
endg() { echo "::endgroup::"; }

# c 'command line': print it, run it in bash, print the exit code, return it.
c() {
  printf '$ %s\n' "$1"
  bash -c "$1" 2>&1
  local rc=$?
  printf '[exit %s]\n' "$rc"
  return "$rc"
}

# Kernel log helpers: remember how many lines there are, then show only the
# AppArmor lines that appeared after that.
klog_mark() { sudo dmesg | wc -l; }
klog_since() {
  local lines
  lines=$(sudo dmesg | tail -n +"$(($1 + 1))" | grep 'apparmor=' || true)
  if [ -n "$lines" ]; then printf '%s\n' "$lines"; else echo '(no new AppArmor lines in the kernel log)'; fi
}

record() {
  printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$OUT"
  printf '>>> RESULT %s: %s (%s)\n' "$1" "$2" "$3"
}

summary() {
  {
    echo "### $1"
    echo
    echo '| check | result | detail |'
    echo '|---|---|---|'
    while IFS=$'\t' read -r a b d; do echo "| $a | $b | $d |"; done < "$OUT"
  } >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  echo
  echo '===== RESULTS ====='
  column -t -s $'\t' "$OUT" 2>/dev/null || cat "$OUT"
}

# PIDs of the pasta/passt processes that belong to the current user.
pasta_pids() {
  local p exe
  for p in $(pgrep -u "$(id -u)" . || true); do
    exe=$(readlink "/proc/$p/exe" 2>/dev/null) || continue
    case "$exe" in */pasta|*/pasta.*|*/passt|*/passt.*) echo "$p" ;; esac
  done
}

alive() { [ -d "/proc/$1" ] && ! grep -q '^State:[[:space:]]*Z' "/proc/$1/status" 2>/dev/null; }

show_pasta() {
  local p
  for p in $(pasta_pids); do
    echo "pid=$p ppid=$(awk '/^PPid:/{print $2}' /proc/$p/status) exe=$(readlink /proc/$p/exe) label=$(cat /proc/$p/attr/current 2>&1)"
    echo "  cmdline: $(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-400)"
  done
}

# Put back the profiles exactly as the packages ship them. The runner image can
# carry the runner-images workaround in usr.bin.pasta (actions/runner-images#15184).
pristine_profiles() {
  local d f src changed=0 reload=()
  d=$(mktemp -d)
  (cd "$d" && apt-get download -q \
      "passt=$(dpkg-query -W -f='${Version}' passt)" \
      "apparmor=$(dpkg-query -W -f='${Version}' apparmor)" >/dev/null 2>&1) \
    || { echo 'could not download the packages to compare'; return 1; }
  dpkg-deb -x "$d"/passt_*.deb "$d/x"
  dpkg-deb -x "$d"/apparmor_*.deb "$d/x"
  for f in usr.bin.pasta usr.bin.passt abstractions/pasta abstractions/passt podman; do
    src="$d/x/etc/apparmor.d/$f"
    [ -f "$src" ] || continue
    if ! cmp -s "$src" "/etc/apparmor.d/$f"; then
      echo "--- /etc/apparmor.d/$f is not the packaged file:"
      diff -u "$src" "/etc/apparmor.d/$f" || true
      sudo cp "$src" "/etc/apparmor.d/$f"
      changed=1
    fi
  done
  if [ "$changed" = 1 ]; then
    for f in usr.bin.pasta usr.bin.passt podman; do
      [ -f "/etc/apparmor.d/$f" ] && reload+=("/etc/apparmor.d/$f")
    done
    sudo apparmor_parser -r "${reload[@]}" && echo 'restored the packaged profiles and reloaded them'
  else
    echo 'the profiles match the packages'
  fi
}
