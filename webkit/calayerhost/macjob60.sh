#!/bin/bash
# one Mac VM turn: lldb on fidsprobe /dev: arguments and results of the node functions of DesktopServicesPriv
T=$HOME/.pear/tmp/web; P=2268
bash $HOME/.pear/bin/macvm-turn bash $HOME/.pear/bin/macvm-gpu-boot pnvm $P 6144 > $T/macvm-boot60.log 2>&1 &
ok=0
for i in $(seq 1 90); do
  sleep 10
  if ssh -p $P macvm 'echo up' < /dev/null > /dev/null 2>&1; then ok=1; break; fi
done
[ $ok = 1 ] || { echo "no ssh"; exit 1; }
sleep 40
scp -q -P $P $T/lldbtn2.py $T/lldbtn2.cmds $T/bin/fidsprobe macvm:/tmp/
ssh -p $P macvm 'rm -f /tmp/tn2.log; chmod 755 /tmp/fidsprobe; cd /tmp; (lldb -b -s /tmp/lldbtn2.cmds /tmp/fidsprobe > /tmp/l60.out 2>&1 &); sleep 240; cat /tmp/tn2.log | cut -c1-300; tail -5 /tmp/l60.out' < /dev/null > $T/mac-lldb60.out 2>&1
echo '{"execute":"qmp_capabilities"}{"execute":"quit"}' | socat - UNIX-CONNECT:$HOME/.pear/tmp/pnvm-vm/qmp.sock
sleep 5
echo FINISHED
