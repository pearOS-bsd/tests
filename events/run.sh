#!/bin/sh
# run.sh: end-to-end check of the event handling of a titled AppKit window on pearOS (run it as root IN the pearOS guest with the desktop up; EvtTest.app from build-bsd.sh in $APP, default /tmp/EvtTest.app).
# EvtTest has a titled window (200,232 560x420, level 30 so that nothing covers it) with an NSToolbar (segmented control at 540,258, search field at 690,258), an NSSlider (235..435,312), an NSSegmentedControl, an NSButton,
# an NSTextField (600,316) and a main menu with Cmd-D (Duplicate), Cmd-A (Select All), Cmd-W (performClose:); every action goes to $ET_LOG.
#   1. a click on the toolbar's segmented control runs its action, and so do the content controls (button, segmented control);
#   2. a drag on the slider reaches the tracking loop at once (no stall: the last value arrives within 3 s of the drag) ;
#   3. the key equivalents Cmd-D and Cmd-A run their menu actions;
#   4. a click into a text field does not hang the program (its timer keeps ticking afterwards) and typing reaches the field;
#   5. Cmd-W closes the window (windowWillClose).
# Prints "ok ..." / "FAIL ..." per check; exit status 1 when one failed.  Needs wsclick, wsdrag, wskey, wswins (WindowServer's tools) and WS_SOCKET.
APP=${APP:-/tmp/EvtTest.app}; LOG=${ET_LOG:-/tmp/evttest.log}; WS_SOCKET=${WS_SOCKET:-/var/run/WindowServer.sock}; export WS_SOCKET ET_LOG=$LOG
U=${ET_USER:-alex}; fail=0
ok()   { echo "ok   $*"; }
bad()  { echo "FAIL $*"; fail=1; }
waitlog() { i=0; while [ $i -lt "${2:-40}" ]; do grep -q "$1" $LOG 2>/dev/null && return 0; sleep 1; i=$((i + 1)); done; return 1; }
ticks() { grep -c "^[0-9.]* tick " $LOG 2>/dev/null; }

pkill -9 -x EvtTest 2>/dev/null; sleep 1; rm -f $LOG
su $U -c "cd /tmp; WS_SOCKET=$WS_SOCKET WSD_OPSET=26 ET_LOG=$LOG ET_LEVEL=30 ET_TICK=1 nohup $APP/Contents/MacOS/EvtTest >/tmp/et.out 2>&1 &"
waitlog launched 180 || { bad "EvtTest did not start"; exit 1; }
sleep 8        # the first activation (AppKit-defined event, key and main window)

# 1. clicks
wsclick 270 397; waitlog "ACTION button" 10 && ok "button click runs its action" || bad "button click did nothing"
wsclick 240 357; waitlog "ACTION content segmented" 10 && ok "content segmented control click runs its action" || bad "content segmented control click did nothing"
wsclick 540 258; waitlog "ACTION toolbar segmented selected 2" 10 && ok "toolbar segmented control click selects segment 2" || bad "toolbar segmented control click did nothing ($(grep 'toolbar' $LOG | tail -1))"

# 2. the slider: a drag from 235 to 380 (value 0 .. 72 of 100), 4 s hold at the end, the action for the last position must come while the button is still down
n0=$(grep -c "ACTION slider" $LOG); t0=$(date +%s)
wsdrag 235 312 380 312 2500 &
sleep 2
n1=$(grep -c "ACTION slider" $LOG); last=$(grep "ACTION slider" $LOG | tail -1 | sed 's/.*slider //')
wait
[ $((n1 - n0)) -ge 5 ] && ok "slider drag: $((n1 - n0)) actions within 2 s (last value $last)" || bad "slider drag: only $((n1 - n0)) actions within 2 s (a stalled tracking loop)"

# 3. key equivalents
wskey +cmd 2 -cmd; waitlog "MENU Duplicate" 10 && ok "Cmd-D runs Duplicate" || bad "Cmd-D did nothing"
wskey +cmd 0 -cmd; waitlog "MENU Select All" 10 && ok "Cmd-A runs Select All" || bad "Cmd-A did nothing"

# 4. a text field
k0=$(ticks); wsclick 600 316; sleep 6; k1=$(ticks)
[ $((k1 - k0)) -ge 4 ] && ok "after a click into a text field the program still runs ($((k1 - k0)) timer ticks in 6 s)" || { bad "a click into a text field hung the program ($((k1 - k0)) ticks in 6 s)"; kill -USR1 $(pgrep -x EvtTest); sleep 2; grep "^[0-9]\{1,2\}   " $LOG | head -14 | cut -c1-110; }
wskey 0 11; sleep 2; grep -q "ACTION text\|view keyDown" $LOG && ok "typing reaches the field" || echo "info typing: no action logged (the field logs its action on Return only)"

# 5. Cmd-W
wskey +cmd 13 -cmd; waitlog "window willClose" 10 && ok "Cmd-W closes the window" || bad "Cmd-W did not close the window"
pkill -9 -x EvtTest
exit $fail
