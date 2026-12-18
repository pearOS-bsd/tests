#!/bin/sh
# httpload.sh [URL] [SECONDS]: on a pearOS VM (as root, the stack up, the WebKit bundles installed, /tmp/wkwin built on a Mac).
# One load of URL (default http://127.0.0.1:8080/) in wkwin as the user alex; prints one summary: what the navigation delegate saw
# (didCommit / didFinish / failed), how the Networking process ended (launchd's exit status: 0xb = SIGSEGV) and the death line of darwinator.
# A server: /tmp/httpd 8080 PAGE.html LOG (httpd.c, built on FreeBSD).  Exit status 0 when the page finished.
URL=${1:-http://127.0.0.1:8080/}; WAIT=${2:-30}
sysctl kern.darwinator.entitlements=1 > /dev/null
dmesg -c > /dev/null
L0=$(grep -c "exited" /var/log/launchd-stack.log)
pkill -x wkwin; sleep 1
rm -f /tmp/wkwin.out
su alex -c "/tmp/wkwin $WAIT $URL > /tmp/wkwin.out 2> /dev/null &"
sleep $((WAIT + 6))
c=$(grep -c "WK didCommit" /tmp/wkwin.out); f=$(grep -c "WK didFinish" /tmp/wkwin.out); e=$(grep -c "WK failprov\|WK fail " /tmp/wkwin.out)
echo "wkwin: $c commit, $f finish, $e failed"
grep "exited" /var/log/launchd-stack.log | tail -n +$((L0 + 1)) | grep "Networking" | cut -c1-120
dmesg | grep -A1 "died of signal" | cut -c1-330
[ "$f" -ge 1 ]
