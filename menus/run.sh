#!/bin/sh
# run.sh: end-to-end check of real NSMenu on pearOS (run it as root IN the pearOS guest with the desktop up; MenuTest.app from build-bsd.sh in $APP, default /tmp/MenuTest.app).
#   1. a context menu popped up by a program that is not the active application (MT_ACCESSORY=1, like the widget host of Notification Center) is placed at the point it was asked for, at level 101, in front;
#   2. a click on one of its items runs the action and closes the menu;
#   3. the same with the program as a regular application and a right click (wsclick ... 2);
#   4. Escape closes an open menu.
# Screenshots of the open menus: /tmp/menus-accessory.ppm, /tmp/menus-rightclick.ppm (wsshot).
# Prints "ok ..." / "FAIL ..." per check; exit status 1 when one failed.  Needs wswins, wsclick, wskey (WindowServer's tools) and WS_SOCKET.
APP=${APP:-/tmp/MenuTest.app}; LOG=${MT_LOG:-/tmp/menutest.log}; WS_SOCKET=${WS_SOCKET:-/var/run/WindowServer.sock}; export WS_SOCKET MT_LOG=$LOG
U=${MT_USER:-alex}; fail=0
ok()   { echo "ok   $*"; }
bad()  { echo "FAIL $*"; fail=1; }
waitlog() { i=0; while [ $i -lt "${2:-40}" ]; do grep -q "$1" $LOG 2>/dev/null && return 0; sleep 1; i=$((i + 1)); done; return 1; }
start() { pkill -x MenuTest 2>/dev/null; sleep 1; rm -f $LOG; env "$@" su $U -c "cd /tmp; WS_SOCKET=$WS_SOCKET WSD_OPSET=26 MT_LOG=$LOG $* nohup $APP/Contents/MacOS/MenuTest >/tmp/mt.out 2>&1 &"; waitlog launched 180 || { bad "MenuTest did not start"; exit 1; }; }
menuwin() { wswins | awk '$5 == "level" && $6 == 101 && $0 ~ /bounds/ { print }' | tail -1; }

# 1. the pop-up of a program that is not the active one: asked for 500,400 (top left origin)
start MT_ACCESSORY=1 MT_POP=500,400,3
waitlog "menuWillOpen Context" 90 && ok "accessory program: menuWillOpen" || bad "accessory program: menu did not open"
sleep 2; wsshot /tmp/menus-accessory.ppm >/dev/null 2>&1
w=$(wswins | grep "level 101" | grep "bounds 5[0-9][0-9],[34][0-9][0-9] "); [ -n "$w" ] && ok "accessory program: menu window at the asked place, level 101 ($w)" || { bad "accessory program: no level 101 window near 500,400"; wswins | grep -v "0,780 20x20" | tail -12; }
# the items: the first row is 20 points below the top of the window (rows of 24)
x=$(echo "$w" | sed 's/.*bounds \([0-9]*\),.*/\1/'); y=$(echo "$w" | sed 's/.*bounds [0-9]*,\([0-9]*\) .*/\1/')
if [ -n "$x" ]; then wsclick $((x + 30)) $((y + 90)) s0 >/dev/null 2>&1; sleep 1; wsclick $((x + 40)) $((y + 100)) >/dev/null 2>&1; waitlog "action: " 10 && ok "accessory program: a click on an item runs its action ($(grep 'action:' $LOG | tail -1 | cut -d' ' -f2-))" || bad "accessory program: the click ran no action"
  waitlog "menuDidClose Context" 10 && ok "accessory program: the menu closed" || bad "accessory program: the menu stayed open"; fi
pkill -x MenuTest

# 2. a regular application, right click in its window (the window is at 200,272 480x328)
start MT_X=1
wsclick 400 430 >/dev/null 2>&1; sleep 1
wsclick 400 430 2 >/dev/null 2>&1
waitlog "menuWillOpen Context" 60 && ok "right click: menuWillOpen" || bad "right click: the menu did not open"
sleep 2; wsshot /tmp/menus-rightclick.ppm >/dev/null 2>&1
w=$(wswins | grep "level 101" | grep "bounds [34][0-9][0-9],4[0-9][0-9] "); [ -n "$w" ] && ok "right click: menu window under the pointer, level 101 ($w)" || { bad "right click: no level 101 window near 400,430"; wswins | grep -v "0,780 20x20" | tail -12; }
wskey 53 >/dev/null 2>&1       # Escape
waitlog "menuDidClose Context" 10 && ok "Escape closes the menu" || bad "Escape did not close the menu"
pkill -x MenuTest
exit $fail
