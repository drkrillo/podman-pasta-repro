#!/usr/bin/env bash
# One scenario of the lab, on a fresh runner. See apply.sh for the scenarios.
source "$(dirname "$0")/lib.sh"
SCENARIO=${1:?scenario}
: > "$OUT"

group "Setup"
c 'cat /etc/os-release | head -4'
c "dpkg-query -W -f='\${Package} \${Version}\n' apparmor passt podman"
c 'sudo apt-get update -qq'
pristine_profiles
c "podman pull -q $IMG $WEB"
c 'podman network create labnet'
endg

group "Apply: $SCENARIO"
c "sudo bash $LAB_DIR/apply.sh $SCENARIO" || record apply FAIL "apply.sh $SCENARIO failed"
c "sudo aa-status | grep -E 'podman|pasta|passt'"
endg

# Who sends the signals "as podman": an unprivileged user may not be allowed to
# change profile (kernel.apparmor_restrict_unprivileged_unconfined).
group "Sender check"
AS_PODMAN='aa-exec -p podman --'
if [ "$(aa-exec -p podman -- cat /proc/self/attr/current 2>/dev/null)" != 'podman (unconfined)' ]; then
  c 'aa-exec -p podman -- cat /proc/self/attr/current'
  AS_PODMAN='sudo aa-exec -p podman --'
fi
c "$AS_PODMAN cat /proc/self/attr/current"
record sender INFO "signals sent as podman with: $AS_PODMAN"
endg

P=""
start_keep() {
  local before after
  before=$(pasta_pids | sort)
  podman rm -f keep >/dev/null 2>&1 || true
  podman run -d --name keep --network labnet "$IMG" sleep 1800 >/dev/null
  after=$(pasta_pids | sort)
  P=$(comm -13 <(echo "$before") <(echo "$after") | head -1)
  echo "rootless-netns pasta: P=${P:-none}"
  [ -n "$P" ] && show_pasta | grep -A1 "^pid=$P "
}
ensure_p() { if [ -z "$P" ] || ! alive "$P"; then start_keep; fi; }

group "T1 reproducer: podman unshare --rootless-netns true"
m=$(klog_mark)
if c 'podman unshare --rootless-netns true'; then record T1-unshare PASS 'exit 0'; else record T1-unshare FAIL 'non-zero exit'; fi
klog_since "$m"
echo "pasta processes left behind: $(pasta_pids | wc -l)"
show_pasta
endg

group "T2 rootless netns: labels and connectivity"
m=$(klog_mark)
start_keep
c "ps -eo pid,ppid,user,label,args | grep -E '[p]asta|[c]onmon|[p]odman' | cut -c1-220"
if [ -n "$P" ]; then record T2-label INFO "pasta label: $(cat /proc/$P/attr/current 2>&1)"; fi
c 'ps -u "$USER" -o pid,ppid,label,comm'
c "sudo aa-status --json | python3 -c 'import json,sys; print({k: v for k, v in json.load(sys.stdin)[\"profiles\"].items() if \"podman\" in k or \"pasta\" in k})'"
if c "podman run --rm --network labnet $IMG wget -q -O /dev/null http://example.com"; then
  record T2-egress PASS 'bridge network reaches the internet through pasta'
else
  record T2-egress FAIL 'no egress on the bridge network'
fi
c "podman run -d --name webb --network labnet -p 18081:80 $WEB"
sleep 2
code=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:18081/ || true)
echo "curl http://127.0.0.1:18081/ -> $code"
[ "$code" = 200 ] && record T2-ports PASS 'port 18081 on the bridge network' || record T2-ports FAIL "http $code"
c 'podman rm -f webb'
klog_since "$m"
endg

sig_test() {
  local id=$1 who=$2 sig=$3 cmd rc state m
  ensure_p
  [ -n "$P" ] || { record "$id" ERROR 'no pasta process to signal'; return; }
  case "$who" in
    podman) cmd="$AS_PODMAN /usr/bin/kill -s $sig $P" ;;
    user)   cmd="/usr/bin/kill -s $sig $P" ;;
    root)   cmd="sudo /usr/bin/kill -s $sig $P" ;;
  esac
  m=$(klog_mark)
  c "$cmd"; rc=$?
  sleep 1
  if alive "$P"; then state='pasta still running'; else state='pasta stopped'; fi
  klog_since "$m"
  if [ "$rc" -eq 0 ]; then record "$id" delivered "$who $sig -> $state"; else record "$id" refused "$who $sig -> $state"; fi
}

group "T3 signals to pasta"
echo "label of the target: $( [ -n "$P" ] && cat /proc/$P/attr/current 2>&1)"
sig_test S1-podman-USR1 podman USR1
sig_test S2-podman-TERM podman TERM
sig_test S3-user-TERM user TERM
sig_test S4-root-TERM root TERM
sig_test S5-root-KILL root KILL
endg

group "T4 teardown of the rootless netns by podman"
start_keep
m=$(klog_mark)
if c 'podman rm -f keep'; then record T4-teardown PASS 'podman rm -f keep'; else record T4-teardown FAIL 'podman rm -f keep'; fi
sleep 1
if [ -n "$P" ] && alive "$P"; then record T4-leak FAIL "pasta $P still running"; else record T4-leak PASS 'pasta stopped'; fi
klog_since "$m"
endg

group "T5 default rootless network (one pasta per container)"
m=$(klog_mark)
if c "podman run --rm $IMG wget -q -O /dev/null http://example.com"; then record T5-egress PASS 'pasta network'; else record T5-egress FAIL 'pasta network'; fi
c "podman run -d --name web -p 18080:80 $WEB"
sleep 2
code=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:18080/ || true)
echo "curl http://127.0.0.1:18080/ -> $code"
[ "$code" = 200 ] && record T5-ports PASS 'port 18080 through pasta' || record T5-ports FAIL "http $code"
if c 'podman rm -f web'; then record T5-rm PASS 'podman rm -f web'; else record T5-rm FAIL 'podman rm -f web'; fi
klog_since "$m"
endg

group "T6 compose over the Docker-compatible API"
m=$(klog_mark)
c 'systemctl --user start podman.socket'
export DOCKER_HOST="unix://$XDG_RUNTIME_DIR/podman/podman.sock"
mkdir -p /tmp/compose && cd /tmp/compose || exit 1
printf 'services:\n  redis:\n    image: docker.io/library/redis:7-alpine\n' > docker-compose.yml
c 'docker compose up -d'
if c 'docker compose down -v'; then record T6-compose PASS 'docker compose down'; else record T6-compose FAIL 'docker compose down'; fi
unset DOCKER_HOST
cd - >/dev/null || true
klog_since "$m"
endg

group "T7 reproducer again"
m=$(klog_mark)
if c 'podman unshare --rootless-netns true'; then record T7-unshare PASS 'exit 0'; else record T7-unshare FAIL 'non-zero exit'; fi
klog_since "$m"
echo "pasta processes still running at the end:"
show_pasta
endg

group "All AppArmor lines in the kernel log"
c "sudo dmesg | grep 'apparmor=' | grep -v 'STATUS' | tail -60"
endg

summary "$SCENARIO on $(uname -m)"
