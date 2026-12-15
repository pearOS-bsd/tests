/* SPDX-License-Identifier: BSD-2-Clause */
/* a WKWebView that loads a string; the XPC services it needs are WebKit.GPU, .Networking, .WebContent */
extern int printf(const char *, ...); extern int fflush(void *); extern void *__stdoutp;
extern void *dlopen(const char *, int); extern void *dlsym(void *, const char *); extern char *dlerror(void);
typedef struct { double x, y, w, h; } R;
#define P(...) (printf(__VA_ARGS__), fflush(__stdoutp))
int main(void)
{
	const char *libs[] = { "/usr/lib/libobjc.A.dylib", "/System/Library/Frameworks/Foundation.framework/Foundation",
	    "/System/Library/Frameworks/AppKit.framework/AppKit", "/System/Library/Frameworks/WebKit.framework/Versions/A/WebKit",
	    "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation" };
	for (int i = 0; i < 5; i++) if (!dlopen(libs[i], 2)) P("dlopen %s: %s\n", libs[i], dlerror());
	void *any = (void *)-2;
	void *(*cls)(const char *) = dlsym(any, "objc_getClass"); void *(*sel)(const char *) = dlsym(any, "sel_registerName");
	void *send = dlsym(any, "objc_msgSend");
	void *(*m0)(void *, void *) = send; void *(*mR)(void *, void *, R, void *) = send; void *(*m1)(void *, void *, void *) = send;
	void *(*m2)(void *, void *, void *, void *) = send;
	int (*runloop)(void *, double, int) = dlsym(any, "CFRunLoopRunInMode"); void **mode = dlsym(any, "kCFRunLoopDefaultMode");
	m0(cls("NSApplication"), sel("sharedApplication")); P("NSApplication ok\n");
	void *cfg = m0(m0(cls("WKWebViewConfiguration"), sel("alloc")), sel("init")); P("configuration %p\n", cfg);
	R r = { 0, 0, 400, 300 };
	void *w = mR(m0(cls("WKWebView"), sel("alloc")), sel("initWithFrame:configuration:"), r, cfg); P("WKWebView %p\n", w);
	void *html = m1(cls("NSString"), sel("stringWithUTF8String:"), "<title>pear</title><p>hello");
	void *nav = m2(w, sel("loadHTMLString:baseURL:"), html, 0); P("loadHTMLString -> %p\n", nav);
	for (int i = 0; i < 40; i++) runloop(*mode, 0.25, 0);
	void *t = m0(w, sel("title")); P("title '%s' loading %d progress?\n", t ? (char *)m0(t, sel("UTF8String")) : "(nil)", (int)((long)m0(w, sel("isLoading")) & 1));
	return 0;
}
