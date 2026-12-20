#!/bin/bash
# one Mac VM turn: the getattrlist / stat / statfs calls of fidsprobe /dev (a nil node on a Mac), by dtrace -c
T=$HOME/.pear/tmp/web; P=2268
bash $HOME/.pear/bin/macvm-turn bash $HOME/.pear/bin/macvm-gpu-boot pnvm $P 6144 > $T/macvm-boot58.log 2>&1 &
ok=0
for i in $(seq 1 90); do
  sleep 10
  if ssh -p $P macvm 'echo up' < /dev/null > /dev/null 2>&1; then ok=1; break; fi
done
[ $ok = 1 ] || { echo "no ssh"; exit 1; }
sleep 40
scp -q -P $P $T/bin/fidsprobe $T/mdev.d macvm:/tmp/
ssh -p $P macvm 'chmod 755 /tmp/fidsprobe; echo pear | sudo -S -p "" dtrace -q -s /tmp/mdev.d -c "/tmp/fidsprobe /dev" 2>&1 | head -150' < /dev/null > $T/mac-dev-dtrace.out 2>&1
echo '{"execute":"qmp_capabilities"}{"execute":"quit"}' | socat - UNIX-CONNECT:$HOME/.pear/tmp/pnvm-vm/qmp.sock
sleep 5
echo FINISHED
