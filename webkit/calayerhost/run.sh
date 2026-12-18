#!/bin/sh
# run.sh pair|page: on a pearOS VM (as root).  Starts the programs as the user alex and leaves them on screen for 90 s;
# take the picture with the harness (vncctl.py shot FILE) and check it with check.py.
#   pair: ctxa (remote CAContext, red layer + blue sub-layer) and ctxb (CALayerHost in a window)
#   page: wkwin (WKWebView, loadHTMLString)
# The Mach-O programs are built on a Mac (see README.md) and copied to /tmp.
case "$1" in
pair)
	pkill -x ctxa; pkill -x ctxb
	su alex -c '/tmp/ctxa 120 > /tmp/ctxa.out 2> /tmp/ctxa.err &'
	sleep 8
	ID=$(awk '/CTXID/ {print $2}' /tmp/ctxa.out)
	echo "context id $ID"
	[ -n "$ID" ] || { echo "ctxa printed no id"; exit 1; }
	su alex -c "/tmp/ctxb $ID 100 > /tmp/ctxb.out 2> /tmp/ctxb.err &"
	sleep 15
	cat /tmp/ctxb.out
	;;
page)
	pkill -x wkwin
	su alex -c '/tmp/wkwin 120 > /tmp/wkwin.out 2> /tmp/wkwin.err &'
	sleep 45
	cat /tmp/wkwin.out
	;;
*)
	echo "usage: run.sh pair|page"; exit 2 ;;
esac
