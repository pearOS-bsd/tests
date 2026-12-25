#!/bin/sh
# on the pearOS VM: jobadd.sh PLIST: put a job plist into a writable copy of the jobs directory (nullfs over the read-only one) and restart the stack
J=/usr/libexec/pearos/jobs
if ! mount | grep -q "on $J "; then
	rm -rf /root/jobs; mkdir -p /root/jobs; cp $J/* /root/jobs/
	mount -t nullfs /root/jobs $J
fi
cp "$1" /root/jobs/
/usr/libexec/pearos/boot/wsbsd_macstack onestop > /dev/null 2>&1
(/usr/libexec/pearos/boot/wsbsd_macstack onestart > /root/pf/ms.log 2>&1 < /dev/null &)
sleep 50
pgrep -x launchd
ls /root/jobs | grep -i dnssd\\\|mdns
