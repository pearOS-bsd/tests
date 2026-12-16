#!/bin/sh
# WKWebView on pearOS with Apple's WebKit from the cache disk: the stack of stack.sh + the three WebKit services (launchd jobs of d/darwin/webkit/launchd) + ./wkview.
# Run on a FreeBSD VM with the darwinator module loaded, the cache disk's /System plus what macdeps/framework-resources.sh brings (XPCServices, Resources, ShareKit) and /usr/share/icu.
#   D=<d/darwin build output> JOBS=<dir with the three WebKit job plists> sh wk.sh [DIR with wkview, default .]
# Checks (the same program on the Mac prints: didCommit, didFinish, js 42, title 'pear'): exit status = number of failed checks.
D=${D:-/root/cur/dout}; JOBS=${JOBS:-/root/wkt/jobs}; B=${1:-.}; J=/usr/libexec/pearos/jobs; fail=0
rm -f /tmp/com.apple.WebKit.*.log; dmesg -c >/dev/null 2>&1
if [ -n "$WKURL" ]; then		# WKURL=http://127.0.0.1:8080/ : a local web server serves the page and the Networking service fetches it (necp_*, connectx, EVFILT_SOCK of darwinator)
	W=/tmp/wkweb.$$; mkdir -p $W; printf '<title>served</title><p>from http\n' > $W/p$$.html
	WKURL=http://127.0.0.1:8080/p$$.html; export WKURL		# a name that no earlier run used: the cache of the Networking service must not answer
	(cd $W && python3 -m http.server 8080 --bind 127.0.0.1 > $W/log 2>&1 < /dev/null &)
fi
D=$D sh "$B/stack.sh" $J/*.plist $JOBS/*.plist
sleep 2
out=$("$B/wkview" 2>&1 | grep -v '^cfprefsd\|^	"\|^}')
echo "$out"
c() { if echo "$out" | grep -Eq "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi; }
if [ -n "$WKURL" ]; then
	c "loadRequest: returns a navigation" '^loadRequest http.* -> 0x'
	c "the navigation commits" 'delegate: didCommitNavigation'
	c "the navigation finishes (Networking fetched the page over TCP)" 'delegate: didFinishNavigation'
	c "the page is the one that the server sent (title, body)" 'js result served:from http:'
	if grep -q "GET /p$$.html" $W/log; then echo "ok   the web server saw the request"; else echo "FAIL the web server saw no request"; fail=$((fail + 1)); fi
	pkill -f "http.server 8080"; rm -rf $W
	exit $fail
fi
c "WKWebView is created" '^WKWebView 0x'
c "loadHTMLString: returns a navigation" '^loadHTMLString -> 0x'
c "the navigation commits (WebContent and Networking started and talked)" 'delegate: didCommitNavigation'
c "the navigation finishes" 'delegate: didFinishNavigation'
c "JavaScript 6*7 runs in the WebContent process" 'js result 42 error \(nil\)'
c "the DOM is there: title, body text, fetch, an arrow function" 'js result pear:hello:function:2,4,6 error'
c "the title of the page is read back" "^title 'pear' loading 0"
if dmesg | grep -E "com.apple.WebKit.*died of signal" >/dev/null; then echo "FAIL a WebKit service died:"; dmesg | grep -E "com.apple.WebKit.*died of signal" | head -3; fail=$((fail + 1)); else echo "ok   no WebKit service died"; fi
exit $fail
