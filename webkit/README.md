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
