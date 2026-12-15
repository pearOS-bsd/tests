# WebKit probes

What Apple's WebKit (from the cache disk) does on pearOS.  Analysis and results: `docs/development/WEBKIT.md`.

    sh webkit/build.sh /root/webkit-test        # on the lab VM
    ./jsc                                       # JavaScriptCore on the main thread
    ./jsc t                                     # on a second thread
    ./wkview                                    # WKWebView + loadHTMLString
    DYLD_INSERT_LIBRARIES=$PWD/interpose.dylib ./jsc t

`interpose.dylib` is a diagnostic only: it works around one kernel gap and prints the service look-ups.
