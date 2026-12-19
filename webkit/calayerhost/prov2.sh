#!/bin/bash
# prov.sh: after a fresh boot of the GPU VM: the dev tools, Apple's panel service bundle (dev only), the jobs, darwinator module and diskarbitrationd of this work; restart the stack and sign in
T=$HOME/.pear/tmp/web
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
G() { ssh $K -p 2224 -l root localhost "$@"; }
G 'mkdir -p /root/pf /root/dk /root/jobs'
scp -q $K -P 2224 $T/bin/openpanel $T/bin/symaddr $T/bin/dadump $T/bin/fsprobe $T/bin/attrprobe $T/bin/csprobe root@localhost:/tmp/
scp -q $K -P 2224 $T/jobs/*.plist root@localhost:/root/pf/
scp -q $K -P 2224 $T/bin/hid-services $T/vbpanel.tar $T/bin/openpanel2 root@localhost:/root/pf/
G 'sh -s' <<'EOT'
chmod 755 /tmp/openpanel /tmp/symaddr /tmp/dadump /tmp/fsprobe /tmp/attrprobe /tmp/csprobe /root/pf/hid-services; cp /root/pf/openpanel2 /tmp/openpanel2; chmod 755 /tmp/openpanel2
mkdir -p /root/pf/vbpanel && tar -C /root/pf/vbpanel -xf /root/pf/vbpanel.tar
J=/usr/libexec/pearos/jobs
mount | grep -q "on $J " || { cp $J/* /root/jobs/; mount -t nullfs /root/jobs $J; }
cp /root/pf/com.apple.appkit.xpc.openAndSavePanelService.plist /root/pf/com.apple.backboard.hid-services.xpc.plist /root/jobs/
EOT
echo prepared
