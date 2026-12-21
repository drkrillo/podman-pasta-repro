#!/usr/bin/env bash
# The exact source lines and texts the guide quotes, read from the projects themselves.
here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib.sh"
: > "$OUT"
cd "$(mktemp -d)"

group "AppArmor parser: default_allow and @{exec_path}"
c 'git clone -q --depth 1 https://gitlab.com/apparmor/apparmor.git && git -C apparmor log -1 --format="%h %cd" --date=short'
c 'grep -n -B3 -A3 dominance apparmor/parser/profile.h'
c 'grep -n -B1 -A6 -E "default_allow|B<unconfined>" apparmor/parser/apparmor.d.pod | head -80'
c 'grep -rn "exec_path" apparmor/parser/*.c apparmor/parser/*.cc apparmor/parser/*.h 2>/dev/null | head -20'
c 'grep -n exec_path apparmor/profiles/apparmor.d/abstractions/base'
endg

group "Kernel: exec from a profile in unconfined mode"
c 'git clone -q --depth 1 --filter=blob:none --sparse https://github.com/torvalds/linux.git && git -C linux sparse-checkout set security/apparmor kernel Documentation/admin-guide/sysctl && git -C linux log -1 --format="%h %cd" --date=short'
c "awk '/^static struct aa_label \\*profile_transition/,/^}/' linux/security/apparmor/domain.c | head -90"
c 'grep -n "profile_unconfined" linux/security/apparmor/include/policy.h linux/security/apparmor/domain.c | head'
endg

group "Kernel: audit records in the kernel log are rate limited"
c "awk '/^static void kauditd_printk_skb/,/^}/' linux/kernel/audit.c"
c 'grep -n -A8 "^printk_ratelimit$" linux/Documentation/admin-guide/sysctl/kernel.rst'
endg

group "pasta: when its namespace goes away"
c 'pasta --help 2>&1 | grep -n -A2 -i netns-quit'
c 'zcat /usr/share/man/man1/pasta.1.gz 2>/dev/null | grep -n -B1 -A8 "no-netns-quit" | head -24'
endg

group "PID namespaces: signals to the init process"
c 'sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq manpages >/dev/null 2>&1; echo installed'
c 'zcat /usr/share/man/man7/pid_namespaces.7.gz | grep -n -B2 -A14 "has established a handler" | head -50'
endg

group "Source packages: passt and apparmor"
c "sudo sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources && sudo apt-get update -qq && echo deb-src"
c "apt-cache showsrc passt | grep -E '^(Package|Version|Maintainer|Original-Maintainer|Uploaders|Vcs-Git|Vcs-Browser|Section):'"
c "apt-cache showsrc apparmor | grep -E '^(Version|Section):'"
c 'apt-cache show passt apparmor | grep -E "^(Package|Version|Section):"'
endg

group "Launchpad: the bug today, related bugs and SRU precedents"
for b in 2154379 2165739 2174446 2165771 2163559; do
  c "python3 $here/api.py bug $b"
  c "python3 $here/api.py tasks $b"
done
c "python3 $here/api.py messages 2154379 3"
endg
summary "sources"
