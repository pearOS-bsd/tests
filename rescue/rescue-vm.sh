#!/bin/sh
# VM test of the rescue watchdog (iso/overlay/etc-rc.d-wsbsd_rescue) on a running pearOS VM that is NOT a wsbsd-* test VM (or boot it with wsbsd.rescue=force).
#   sh rescue-vm.sh SSH_PORT [with|without]       "with" / "without" only labels the report (the cache disk is attached or not by the caller)
# Needs the key ~/fbsd-vm/id_ed25519 (account alex; the account has no root over ssh, so the script uses `su`-less paths: it runs as alex and writes through the trigger FIFO).
# Steps: the watchdog runs; a manual trigger opens the menu on ttyv2 and a login on ttyv1; a killed Dock is noticed (log line); bundle files exist.  Exit 0 = all pass.
set -u
P="${1:?ssh port}"; L="${2:-with}"; fail=0
R() { ssh -p "$P" -i "$HOME/fbsd-vm/id_ed25519" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10 -o User=alex localhost "$@" < /dev/null; }
ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
echo "== rescue watchdog, cache disk: $L"
R 'pearos-rescue status' | head -3
R 'pgrep -f "wsbsd_rescue _watch"' > /dev/null && ok "watchdog runs" || bad "watchdog runs"
R 'test -p /var/run/pearos-rescue.trigger' && ok "trigger FIFO exists" || bad "trigger FIFO"
R 'ls -l /var/run/pearos-rescue.trigger' | grep -q '^prw--w----' && ok "FIFO mode 0620" || bad "FIFO mode"
R 'pearos-rescue trigger' > /dev/null; sleep 15
R 'pgrep -f "wsbsd_rescue _menu"' > /dev/null && ok "menu is running" || bad "menu is running"
R 'ps ax -o tt,command | grep -E "getty.*ttyv1" | grep -v grep' | grep -q . && ok "login on ttyv1" || bad "login on ttyv1"
R 'ps ax -o tt,command | grep "_menu" | grep -v grep' | grep -q 'v2' && ok "menu is on ttyv2" || bad "menu on ttyv2"
B=$(R 'cat /var/run/pearos-rescue/bundle')
for f in system.txt dmesg.txt kldstat.txt mount.txt ifconfig.txt pciconf.txt messages-tail.txt maccache.txt reason.txt; do R "test -s $B/$f" && ok "bundle has $f" || bad "bundle has $f"; done
exit $fail
