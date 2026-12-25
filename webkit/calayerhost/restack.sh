#!/bin/bash
# restack.sh: restart the stack on the booted GPU VM (jobs are read again) and sign in; the kernel module stays
B=$HOME/.pear/glass/tabfix; E=$B/apps/finder-cocoa/test/e2e
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
G() { ssh $K -p 2224 root@localhost "$@"; }
G 'sh -s' <<'EOT'
/usr/libexec/pearos/boot/macdesktop onestop >/dev/null 2>&1; /usr/libexec/pearos/boot/wsbsd_macstack onestop >/dev/null 2>&1
pkill -9 -f 'boot/macdesktop' 2>/dev/null; pkill -9 -f 'boot/wsbsd_macstack' 2>/dev/null
for r in 1 2 3; do for p in /sbin/launchd /usr/libexec/ /System/ /tmp/big/ /usr/sbin/notifyd WindowServer /tmp/wkwin /tmp/ctx; do pkill -9 -f "$p" 2>/dev/null; done; sleep 2; done
sleep 2
(/usr/libexec/pearos/boot/wsbsd_macstack onestart; /usr/libexec/pearos/boot/macdesktop onestart) >/root/deploy-dk.log 2>&1 &
EOT
sleep 75
for k in p e a r ret; do python3 -I "$E/mon.py" "$HOME/.pear/dyldvm/monitor.sock" "sendkey $k"; done
for i in $(seq 1 60); do sleep 5; G 'pgrep -x Finder >/dev/null && pgrep -x Dock >/dev/null' 2>/dev/null && { echo "session up"; sleep 30; exit 0; }; done
echo "no session"; exit 1
