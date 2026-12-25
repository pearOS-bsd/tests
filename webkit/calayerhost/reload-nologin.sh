#!/bin/bash
# reload-dk.sh KO: swap darwinator.ko on the booted GPU VM (stop the stack, kill the Darwin processes, kldunload, kldload KO, sysctls, restart the stack, sign in)
B=$HOME/.pear/glass/tabfix; E=$B/apps/finder-cocoa/test/e2e
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
G() { ssh $K -p 2224 root@localhost "$@"; }
G 'mkdir -p /root/dk'; scp -q $K -P 2224 "$1" root@localhost:/root/dk/darwinator.ko || exit 1
G 'sh -s' <<'EOT'
/usr/libexec/pearos/boot/macdesktop onestop >/dev/null 2>&1; /usr/libexec/pearos/boot/wsbsd_macstack onestop >/dev/null 2>&1
pkill -9 -f 'boot/macdesktop' 2>/dev/null; pkill -9 -f 'boot/wsbsd_macstack' 2>/dev/null
for r in 1 2 3; do for p in /sbin/launchd /usr/libexec/ /System/ /tmp/big/ /usr/sbin/notifyd WindowServer /tmp/wkwin /tmp/ctx; do pkill -9 -f "$p" 2>/dev/null; done; sleep 2; done
for p in $(ps ax -o pid= -o command= | awk '$1 > 1000 && $0 !~ /sshd|ps ax|awk|zsh|sh -s|tcsh/ {print $1}'); do kill -9 $p 2>/dev/null; done
sleep 2
umount -f /System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer 2>/dev/null
kldunload darwinator 2>&1; kldstat | grep darwinator
kldload /root/dk/darwinator.ko 2>&1; kldstat | grep darwinator
sysctl kern.darwinator.dyld=1 kern.darwinator.two_volumes=2 kern.darwinator.entitlements=1
W=/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer
[ -s /root/mg4/WindowServer ] && mount -t nullfs /root/mg4/WindowServer $W; md5 -q $W
(/usr/libexec/pearos/boot/wsbsd_macstack onestart; /usr/libexec/pearos/boot/macdesktop onestart) >/root/deploy-dk.log 2>&1 &
EOT
sleep 90; echo reloaded
