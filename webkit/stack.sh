#!/bin/sh
# Minimal user-space stack for the WebKit probes on the lab VM: our launchd with notifyd and stubs for the font and system services
# (the binaries are the output of d/darwin/build.sh in $D).  Usage: sh stack.sh [extra job plists or "program args" strings]
D=${D:-/root/cur/dout}; J=/usr/libexec/pearos/jobs
[ -r /tmp/webkit-stack-launchd.pid ] && kill -9 $(cat /tmp/webkit-stack-launchd.pid) 2>/dev/null; sleep 1
sysctl kern.darwinator.dyld=1 kern.darwinator.two_volumes=2 >/dev/null
(cd /tmp; nohup $D/launchd/launchd $D/notifyd/notifyd "$@" \
    "$D/lsd-stub/out/lsd-stub com.apple.fonts com.apple.backlightd com.apple.pasteboard.1" \
    "$D/lsd-stub/out/lsd-stub com.apple.windowmanager.external com.apple.widget-observation com.apple.pluginkit.pkd com.apple.extensionkit.pkd" \
    "$D/svc-stub/out/svc-stub com.apple.CoreServices.coreservicesd" "$D/svc-stub/out/svc-stub com.apple.SystemConfiguration.configd" \
    "$D/svc-stub/out/svc-stub com.apple.PowerManagement.control" >/tmp/ld.log 2>&1 & echo $! >/tmp/webkit-stack-launchd.pid)
sleep 5
