#!/bin/bash
# one Mac VM turn: lldb on the panel's view service right after it starts; log TNode volume-node functions while the panel opens
T=$HOME/.pear/tmp/web; P=2268
bash $HOME/.pear/bin/macvm-turn bash $HOME/.pear/bin/macvm-gpu-boot pnvm $P 6144 > $T/macvm-boot56.log 2>&1 &
ok=0
for i in $(seq 1 90); do
  sleep 10
  if ssh -p $P macvm 'echo up' < /dev/null > /dev/null 2>&1; then ok=1; break; fi
done
[ $ok = 1 ] || { echo "no ssh"; exit 1; }
sleep 40
scp -q -P $P $T/lldbtn.py $T/lldbtn.cmds macvm:/tmp/
scp -q -P $P $T/bin/openpanel2 macvm:/tmp/openpanel2
ssh -p $P macvm 'rm -f /tmp/tn.log; chmod 755 /tmp/openpanel2; (PANEL_DIR=/tmp /tmp/openpanel2 70 > /tmp/op.out 2>&1 &); PID=; while [ -z "$PID" ]; do PID=$(pgrep -f "[c]om.apple.appkit.xpc.openAndSavePanelService.xpc/Contents" | head -1); done; echo service pid $PID; sleep 2; (lldb -b -s /tmp/lldbtn.cmds -p $PID > /tmp/lldb56.out 2>&1 &); sleep 70; pkill lldb; sleep 2; wc -l /tmp/tn.log /tmp/lldb56.out; head -20 /tmp/op.out' < /dev/null
scp -q -P $P macvm:/tmp/tn.log $T/mac-tn.log
scp -q -P $P macvm:/tmp/lldb56.out $T/mac-lldb56.out
echo '{"execute":"qmp_capabilities"}{"execute":"quit"}' | socat - UNIX-CONNECT:$HOME/.pear/tmp/pnvm-vm/qmp.sock
sleep 5
echo FINISHED
