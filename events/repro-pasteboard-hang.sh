#!/bin/sh
# repro-pasteboard-hang.sh: reproduces the OPEN hang of an AppKit program on pearOS (see docs/development/EVENTS.md, "Open: text input hangs in CFPasteboardCopyData").
# Run as root in the guest with the desktop up and EvtTest.app in $APP (default /tmp/EvtTest.app).  Click into the window, press Cmd-D, click into the text field:
# the main thread of the program stops in  CFPasteboardCopyData <- CacheFMMapData <- InitializeInputSourceCache  (waiting for pboard, which sits idle) and the timer stops ticking.
export WS_SOCKET=${WS_SOCKET:-/var/run/WindowServer.sock}; APP=${APP:-/tmp/EvtTest.app}; LOG=${ET_LOG:-/tmp/evttest.log}; U=${ET_USER:-alex}
pkill -9 -x EvtTest 2>/dev/null; sleep 1; rm -f $LOG
su $U -c "cd /tmp; WS_SOCKET=$WS_SOCKET WSD_OPSET=26 ET_LOG=$LOG ET_LEVEL=30 ET_TICK=1 nohup $APP/Contents/MacOS/EvtTest >/tmp/et.out 2>&1 &"
i=0; while [ $i -lt 120 ] && ! grep -q launched $LOG 2>/dev/null; do sleep 1; i=$((i + 1)); done; sleep 9
wsclick 700 450; sleep 1; wskey +cmd 2 -cmd; sleep 2; wsclick 600 316; sleep 8
n0=$(grep -c " tick " $LOG); sleep 3; n1=$(grep -c " tick " $LOG)
if [ "$n1" -gt "$n0" ]; then echo "ok: the program still ticks"; else echo "HANG: no tick for 3 s"; kill -USR1 $(pgrep -x EvtTest); sleep 2; grep "^[0-9]\{1,2\}   " $LOG | head -12 | cut -c1-110; fi
pkill -9 -x EvtTest
