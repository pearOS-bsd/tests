#!/bin/bash
# setup2.sh: the dev state of the open panel work on a freshly booted GPU VM (2230): tools, service bundle, FinderKit resources, MyLibraries, Containers, diskarbitrationd with volume keys, jobs
T=$HOME/.pear/tmp/web
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
G() { ssh $K -p 2230 -l root localhost "$@"; }
bash $T/op-prov2.sh
scp -q $K -P 2230 $T/finderkit-res.tar $T/mylib.tar $T/bin/diskarbitrationd.new $T/bin/volprobe $T/bin/attrdump $T/svcall2.d $T/svcattr.d $T/svcfsg.d root@localhost:/root/pf/
G 'sh -s' <<'EOT'
cd /root/pf
for d in $(find /System/Library/PrivateFrameworks/FinderKit.framework -maxdepth 4 -name Resources -type d 2>/dev/null); do tar -C $(dirname $d) -xf finderkit-res.tar 2>/dev/null; done
tar -C /System/Library/CoreServices/Finder.app/Contents/Resources -xf mylib.tar 2>/dev/null
mkdir -p /Users/alex/Library/Containers "/Users/alex/Library/Group Containers"; chown alex /Users/alex/Library/Containers "/Users/alex/Library/Group Containers"
chmod 755 diskarbitrationd.new volprobe attrdump
cp volprobe attrdump /tmp/; cp *.d /tmp/
umount -f /usr/libexec/pearos/diskarbitrationd 2>/dev/null; mount -t nullfs /root/pf/diskarbitrationd.new /usr/libexec/pearos/diskarbitrationd
rm -f /root/jobs/com.apple.backboard.hid-services.xpc.plist
EOT
echo setup2 done
