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

## Round 3 (2026-12-15)

* `kern` (49 checks): `t_necp` = `necp_open`, `necp_client_action` ADD / COPY_RESULT / COPY_INTERFACE / REMOVE, and `connectx` + `EVFILT_SOCK` `NOTE_CONNECTED` on a loopback server (10 checks).
* `run.sh` no longer needs `kern` twice: a forked child's port names are numbered above the parent's (darwinator `mach_ipc.c`), 4 of 4 first runs after a `kldload` pass.
* Debug aids in the module: `sysctl kern.darwinator.necp_trace=1` logs every `necp_open` / `necp_client_action`; `=2` also logs every kevent change that is not a Mach port or workloop one.  The kernel message buffer overflows quickly with `kern.darwinator.debug=1` (the `lsd` directory scans), so run a loop that does `dmesg -c >> file`.
