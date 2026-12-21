#!/usr/bin/env bash
# Everything the guide needs to know about a stock Ubuntu 26.04 runner:
# versions, the AppArmor setup, the profiles involved and how labels look.
source "$(dirname "$0")/lib.sh"
: > "$OUT"

group "System"
c 'cat /etc/os-release'
c 'uname -a'
c 'nproc; free -h | head -2'
c "dpkg-query -W -f='\${Package} \${Version}\n' apparmor apparmor-utils libapparmor1 passt podman crun runc conmon netavark aardvark-dns containers-common uidmap catatonit slirp4netns docker-ce docker-compose-plugin 2>/dev/null"
c 'podman version'
c 'pasta --version | head -3'
c 'ls -l /usr/bin/pasta* /usr/bin/passt*'
c 'grep -m1 -o -w avx2 /proc/cpuinfo || echo "no avx2"'
c 'id; grep "^$USER:" /etc/subuid /etc/subgid'
c 'kill -TERM 1'
endg

group "podman info"
c "podman info --format '{{.Host.RootlessNetworkCmd}}'"
podman info --format json > /tmp/info.json
c "python3 $LAB_DIR/podinfo.py /tmp/info.json"
endg

group "AppArmor in the kernel"
c 'cat /sys/module/apparmor/parameters/enabled'
c 'cat /sys/kernel/security/lsm; echo'
c 'ls /sys/kernel/security/apparmor/features/'
c 'cat /sys/kernel/security/apparmor/features/signal/mask'
c 'sysctl kernel.apparmor_restrict_unprivileged_userns kernel.apparmor_restrict_unprivileged_unconfined kernel.apparmor_restrict_unprivileged_io_uring kernel.unprivileged_userns_clone'
c 'sudo aa-status | head -8'
c 'cat /proc/self/attr/current; echo'
c 'apparmor_parser --version | head -1'
c 'systemctl is-active apparmor; systemctl cat apparmor | head -40'
endg

group "The profiles involved"
c 'dpkg -S /etc/apparmor.d/podman /etc/apparmor.d/usr.bin.pasta /etc/apparmor.d/abstractions/pasta /etc/apparmor.d/unprivileged_userns'
c 'dpkg -L passt | grep apparmor'
for f in podman usr.bin.pasta usr.bin.passt abstractions/pasta abstractions/passt unprivileged_userns local/podman local/usr.bin.pasta local/README; do
  c "cat /etc/apparmor.d/$f"
done
c 'ls /etc/apparmor.d/local/ | head -40'
c 'ls /etc/apparmor.d | wc -l'
c 'grep -l "flags=(unconfined)" /etc/apparmor.d/* 2>/dev/null | wc -l'
c 'grep -l "flags=(unconfined)" /etc/apparmor.d/* 2>/dev/null | head -30'
c 'grep -rln "pasta" /etc/apparmor.d/'
c 'grep -n include /etc/apparmor.d/abstractions/pasta /etc/apparmor.d/abstractions/passt'
c 'grep -n signal /etc/apparmor.d/abstractions/base'
c 'grep -rn "peer=" /etc/apparmor.d/usr.bin.pasta /etc/apparmor.d/abstractions/pasta /etc/apparmor.d/abstractions/passt 2>/dev/null'
c 'dpkg --verify passt apparmor; echo "verify rc=$?"'
c "dpkg-query -W -f='\${Conffiles}\n' passt apparmor | grep -E 'pasta|podman'"
c 'sudo apt-get update -qq'
pristine_profiles
endg

group "Profiles loaded in the kernel"
c "sudo aa-status | grep -E 'podman|pasta|passt|unprivileged_userns'"
c "sudo cat /sys/kernel/security/apparmor/profiles | grep -E 'podman|pasta|passt|unprivileged'"
endg

group "User namespaces and labels"
m=$(klog_mark)
c 'unshare --user id'
c 'unshare --user cat /proc/self/attr/current'
c 'unshare --user --map-root-user id'
c 'unshare --user --map-root-user --net ip -brief link'
c 'unshare -Ur cat /proc/self/attr/current'
c 'unshare -Ur id'
c 'unshare -Urn ip link add lab0 type dummy && echo created'
c 'aa-exec -p podman -- cat /proc/self/attr/current'
c 'sudo aa-exec -p podman -- cat /proc/self/attr/current'
c 'aa-exec -p podman -- unshare -Urn sh -c "ip link add lab0 type dummy && echo created"'
c 'sudo aa-exec -p podman -- setpriv --reuid="$(id -u)" --regid="$(id -g)" --init-groups unshare -Urn sh -c "cat /proc/self/attr/current; ip link add lab0 type dummy && echo created"'
c 'podman unshare cat /proc/self/attr/current'
c 'podman unshare --rootless-netns cat /proc/self/attr/current'
klog_since "$m"
endg

group "Labels of running processes"
m=$(klog_mark)
c "podman pull -q $IMG"
c 'podman network create labnet'
c "podman run -d --name keep --network labnet $IMG sleep 600"
c "ps -eo pid,ppid,user,label,args | grep -E '[p]asta|[c]onmon|[p]odman|[c]atatonit' | cut -c1-240"
show_pasta
c "sudo aa-status | sed -n '/processes are in enforce mode/,\$p' | head -40"
c "podman run -d --name solo $IMG sleep 600"
echo '--- after a container on the default network:'
show_pasta
c 'pgrep -a pasta'
c 'podman unshare --rootless-netns ip -brief addr'
c 'ps -u "$USER" -o pid,ppid,label,comm'
klog_since "$m"
endg

group "The bug from the guide (E1-E3)"
m=$(klog_mark)
c 'podman rm -f keep solo'
c 'pgrep -a pasta'
c "sudo dmesg | grep 'apparmor=\"DENIED\"' | tail -n 1"
c 'podman unshare --rootless-netns true; echo "exit: $?"'
c 'pgrep -a pasta'
klog_since "$m"
endg

group "Kernel log so far"
c "sudo dmesg | grep 'apparmor=' | grep -v STATUS | tail -40"
endg

bash "$LAB_DIR/minilab.sh"

summary "facts on $(uname -m)"
