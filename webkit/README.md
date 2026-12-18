# WebKit probes

What Apple's WebKit (from the cache disk) does on pearOS.  Analysis and results: `docs/development/WEBKIT.md`.

    sh webkit/build.sh /root/webkit-test        # on the lab VM
    ./jsc                                       # JavaScriptCore on the main thread
    ./jsc t                                     # on a second thread
    ./wkview                                    # WKWebView + loadHTMLString
    DYLD_INSERT_LIBRARIES=$PWD/interpose.dylib ./jsc t

`interpose.dylib` is a diagnostic only: it works around one kernel gap and prints the service look-ups.

## Round 1 additions (2026-12-15)

    sh webkit/build.sh /root/webkit-test        # also builds kern, dl
    sh run.sh /root/webkit-test                 # the checks below, on the lab VM
    cc -o scan scan.c                           # FreeBSD program: reads the cache mappings of a Mach-O process (ptrace)
    sh stack.sh [job plists]                    # launchd + notifyd + the stubs of the lab VM, then ./wkview

* `kern` - the kernel gaps WTF hits: `mach_vm_map` with `VM_FLAGS_OVERWRITE` and the inheritance, the bounds of the main thread's stack, `thread_set_exception_ports`, a bad
  access that a handler thread answers (the fault is delivered as `mach_exception_raise_state`), uncaught C++ and Objective-C exceptions (SIGABRT).  `kern nsdata` and `kern nsasync` raise
  the exception of `-[NSData initWithContentsOfURL:]` with a nil URL on the main thread / a dispatch worker.
* `dl ARG...` - `dlopen` of paths and `dladdr` of addresses (`0xADDR`: image and symbol): to read the addresses of a death report.
* `jsc` - four results now (the last one is a WebAssembly out of bounds access that must give a `RuntimeError`).

## Round 2 additions (2026-12-15)

    D=/root/wkt/dout JOBS=/root/wkt/jobs sh wk.sh /root/wkt    # WKWebView + loadHTMLString + evaluateJavaScript with Apple's WebKit and its three XPC services

* `wkmac.m` is the same program for the Mac (`clang -fobjc-arc wkmac.m -framework Cocoa -framework WebKit`): the reference lines.  `wkview` now has a navigation delegate (a class made at run time) and evaluates `6*7` with a block made by hand: no SDK, no Objective-C compiler.  `wk.sh` runs the stack and checks the output; the same
  program written in Objective-C (WKNavigationDelegate, `evaluateJavaScript:`) prints the same lines on the Mac VM.
* Needs on the VM: the files of `macdeps/framework-resources.sh` (XPC bundles, Resources, ShareKit's `SHKServicesOrder.plist`; `Resources` and `XPCServices` at the top of WebKit.framework and WebCore.framework
  as links or copies), `/usr/share/icu/icudt*.dat` (`macdeps/system-resources.sh`), and the three jobs of `d/darwin/webkit/launchd` with `@USER@` replaced.

## Round 2 continued (2026-12-15)

* `kern` now also checks `csops` entitlements (a child execs WebContent's signed executable), the `/.nofollow/` prefix and `pid_for_task` (39 checks).  
* The first-run hang of `kern` after a `kldload` is fixed (round 3, see below).  `kern` has 49 checks.
* `WKURL=1 sh wk.sh` (any value) loads a page over HTTP: `wk.sh` starts a python web server on 127.0.0.1:8080 with a page that has a name no earlier run used, `wkview` does `loadRequest:`, and the checks are: navigation returned, commit, finish, title and body of the served page, and the request in the server log (5 checks).  Without `WKURL` the 8 checks of the string load run.

## Remote layers and the page in a window (2026-12-18, `calayerhost/`)

Programs for the Mac (built there with Apple's SDK, `clang -fobjc-arc -framework Cocoa -framework QuartzCore ...`, then copied to the pearOS VM; CI builds them on a macOS runner):

* `ctxa` / `ctxb`: the smallest pair.  `ctxa` makes a remote CAContext (`+[CAContext remoteContextWithOptions:]`) with a red layer (blue sub-layer) and prints its `contextId`; `ctxb ID` shows it in a window through a `CALayerHost`.  `run.sh pair` starts them on the VM, `check.py SHOT.png pair` checks the picture (the layers inside the window, and no second copy of the context elsewhere: pearOS drew one at the bottom left before `SkyLight` `feat/remote-layer-host`).
* `wkwin [seconds] [url|-] [nowin]`: a `WKWebView` in a window (a real `[NSApp run]` application: WebKit draws only for a visible, active view).  It prints the navigation delegate calls, the screens, the occlusion state, a display link's ticks, the layer tree of the view and a `requestAnimationFrame` counter read through JavaScript (60 a second on the Mac; once per 5 s on pearOS before the fixes of round 5).  Environment: `WKDELAY=n`, `WKOSLOG=1` (the process prints its own os_log lines: pearOS has no logd), `WKFEATURE=Key=0`, `WKLISTFEATURES=1` (WebKit's feature keys).  `run.sh page`, `check.py SHOT.png page`.
* `catrace.c` (DYLD_INSERT_LIBRARIES): every CARenderServer message (ids 0x9c00..0x9e00) a process sends or receives, with its first bytes.  `xpclog.c`: every RunningBoard XPC request (`rbs_selector`) and its reply.  Both are measuring tools for the Mac.

Probes that build on FreeBSD like the others: `thr` (thread names: `pthread_mach_thread_np` of the main thread is `0x103`, and another thread's `thread_suspend` through that name must not park the caller), `dltest [display]` (does a `CVDisplayLink` tick).  `DYLD_INSERT_LIBRARIES` does not work for programs that load frameworks from the cache on pearOS: dyld falls back to the disk ("slice is not valid mach-o").

## Round 3 (2026-12-15)

* `kern` (49 checks): `t_necp` = `necp_open`, `necp_client_action` ADD / COPY_RESULT / COPY_INTERFACE / REMOVE, and `connectx` + `EVFILT_SOCK` `NOTE_CONNECTED` on a loopback server (10 checks).
* `run.sh` no longer needs `kern` twice: a forked child's port names are numbered above the parent's (darwinator `mach_ipc.c`), 4 of 4 first runs after a `kldload` pass.
* Debug aids in the module: `sysctl kern.darwinator.necp_trace=1` logs every `necp_open` / `necp_client_action`; `=2` also logs every kevent change that is not a Mach port or workloop one.  The kernel message buffer overflows quickly with `kern.darwinator.debug=1` (the `lsd` directory scans), so run a loop that does `dmesg -c >> file`.

## A page over the network (2026-12-18, `calayerhost/`)

* `httpd.c` (FreeBSD program, `cc -o httpd httpd.c`): `httpd PORT FILE [LOG]`, every connection in its own child (WebKit's Networking process opens an idle preconnect first; a server that handles one connection at a time hangs on it).  The ISO's python and perl have no standard library.
* `httpload.sh [URL] [SECONDS]`: one load of URL in `wkwin`, prints the delegate calls, the Networking process's exit status (0xb = SIGSEGV) and darwinator's death line; exit 0 when the page finished.  `wkwin http://127.0.0.1:8080/` fails without darwinator `fix/necp-add-flow`.
* `jobadd.sh PLIST`: puts a launchd job plist (`com.apple.mDNSResponder.plist` of `d/darwin/mdnsresponder`, `com.apple.trustd*.plist` of `Security/launchd`) into a nullfs copy of the read-only `/usr/libexec/pearos/jobs` and restarts the stack.  `kern` checks `necp ADD_FLOW` / `REMOVE_FLOW` (`sh build.sh OUT` on Linux with clang + ld64.lld, run `OUT/kern` on the VM).
