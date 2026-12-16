/* SPDX-License-Identifier: BSD-2-Clause */
/* a WKWebView that loads a string; the XPC services it needs are WebKit.GPU, .Networking, .WebContent */
extern int printf(const char *, ...); extern int fflush(void *); extern void *__stdoutp;
extern void *dlopen(const char *, int); extern void *dlsym(void *, const char *); extern char *dlerror(void);
typedef struct { double x, y, w, h; } R;
#define P(...) (printf(__VA_ARGS__), fflush(__stdoutp))
/* the navigation delegate is a class made at run time (objc_allocateClassPair) so that no SDK is needed; the completion handler of evaluateJavaScript is a global block made by hand */
static void *(*g_sel)(const char *);
static const char *g_cstr(void *ns);
static void d_finish(void *self, void *cmd, void *view, void *nav) { (void)self; (void)cmd; (void)nav; P("delegate: didFinishNavigation title '%s'\n", g_cstr(((void *(*)(void *, void *))dlsym((void *)-2, "objc_msgSend"))(view, g_sel("title")))); }
static void d_commit(void *self, void *cmd, void *view, void *nav) { (void)self; (void)cmd; (void)view; (void)nav; P("delegate: didCommitNavigation\n"); }
static void d_fail(void *self, void *cmd, void *view, void *nav, void *err) { (void)self; (void)cmd; (void)view; (void)nav; P("delegate: fail %s\n", g_cstr(((void *(*)(void *, void *))dlsym((void *)-2, "objc_msgSend"))(err, g_sel("description")))); }
static const char *g_cstr(void *ns) { return ns ? (const char *)((void *(*)(void *, void *))dlsym((void *)-2, "objc_msgSend"))(ns, g_sel("UTF8String")) : "(nil)"; }
struct blk { void *isa; int flags, reserved; void (*invoke)(void *, void *, void *); void *desc; };
static struct { unsigned long reserved, size; } blk_desc = { 0, sizeof(struct blk) };
static void js_done(void *blk, void *result, void *err) { (void)blk; P("js result %s error %s\n", result ? g_cstr(((void *(*)(void *, void *))dlsym((void *)-2, "objc_msgSend"))(result, g_sel("description"))) : "(nil)", err ? g_cstr(((void *(*)(void *, void *))dlsym((void *)-2, "objc_msgSend"))(err, g_sel("description"))) : "(nil)"); }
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
	g_sel = sel;
	void *(*allocpair)(void *, const char *, unsigned long) = dlsym(any, "objc_allocateClassPair"); void (*regpair)(void *) = dlsym(any, "objc_registerClassPair");
	int (*addm)(void *, void *, void *, const char *) = dlsym(any, "class_addMethod");
	void *dc = allocpair(cls("NSObject"), "PearNavDelegate", 0);
	addm(dc, sel("webView:didFinishNavigation:"), d_finish, "v@:@@"); addm(dc, sel("webView:didCommitNavigation:"), d_commit, "v@:@@");
	addm(dc, sel("webView:didFailNavigation:withError:"), d_fail, "v@:@@@"); addm(dc, sel("webView:didFailProvisionalNavigation:withError:"), d_fail, "v@:@@@");
	regpair(dc);
	void *del = m0(m0(dc, sel("alloc")), sel("init")); m1(w, sel("setNavigationDelegate:"), del);
	void *html = m1(cls("NSString"), sel("stringWithUTF8String:"), "<title>pear</title><p>hello");
	char *(*genv)(const char *) = dlsym(any, "getenv"); char *url = genv("WKURL");		/* WKURL=http://127.0.0.1:8080/ : loadRequest: instead of loadHTMLString: (the Networking service fetches it) */
	void *nav;
	if (url) {
		void *u = m1(cls("NSURL"), sel("URLWithString:"), m1(cls("NSString"), sel("stringWithUTF8String:"), url));
		nav = m1(w, sel("loadRequest:"), m1(cls("NSURLRequest"), sel("requestWithURL:"), u)); P("loadRequest %s -> %p\n", url, nav);
	} else {
		nav = m2(w, sel("loadHTMLString:baseURL:"), html, 0); P("loadHTMLString -> %p\n", nav);
	}
	for (int i = 0; i < 60; i++) runloop(*mode, 0.25, 0);
	struct blk b = { dlsym(any, "_NSConcreteGlobalBlock"), 1 << 28, 0, js_done, &blk_desc };
	m2(w, sel("evaluateJavaScript:completionHandler:"), m1(cls("NSString"), sel("stringWithUTF8String:"), "6*7"), &b);
	m2(w, sel("evaluateJavaScript:completionHandler:"), m1(cls("NSString"), sel("stringWithUTF8String:"), "document.title + ':' + document.body.innerText + ':' + typeof fetch + ':' + [1,2,3].map(x => x * 2).join()"), &b);
	for (int i = 0; i < 40; i++) runloop(*mode, 0.25, 0);
	void *t = m0(w, sel("title")); P("title '%s' loading %d progress?\n", t ? (char *)m0(t, sel("UTF8String")) : "(nil)", (int)((long)m0(w, sel("isLoading")) & 1));
	return 0;
}
