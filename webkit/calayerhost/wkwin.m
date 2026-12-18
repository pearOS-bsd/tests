/* wkwin: a window with a WKWebView that loads an HTML string (no network), to see whether the page
 * is drawn.  The page is a red page with a big blue box.
 *   wkwin [seconds] [url|-] [nowin]
 * with a url the page is loaded from it instead; "nowin": the view is not put into a window.
 * It runs as a real application ([NSApp run]): WebKit draws only for a visible, active view. */
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
@interface WKPreferences (PearPrivate)
+ (NSArray *)_features;
+ (NSArray *)_internalDebugFeatures;
+ (NSArray *)_experimentalFeatures;
- (BOOL)_isEnabledForFeature:(id)f;
- (void)_setEnabled:(BOOL)v forFeature:(id)f;
@end
#import <CoreVideo/CoreVideo.h>
#import <objc/runtime.h>
#include <unistd.h>

extern void *os_log_set_hook(uint8_t level, void (^hook)(uint8_t type, void *msg));
extern char *os_log_copy_message_string(void *msg);
static volatile int g_ticks;
@interface D : NSObject <WKNavigationDelegate>
@property (strong) WKWebView *view;
@end
@implementation D
- (void)webView:(WKWebView *)w didFinishNavigation:(WKNavigation *)n { printf("WK didFinish\n"); fflush(stdout); }
- (void)webView:(WKWebView *)w didCommitNavigation:(WKNavigation *)n { printf("WK didCommit\n"); fflush(stdout); }
- (void)webView:(WKWebView *)w didFailNavigation:(WKNavigation *)n withError:(NSError *)e { printf("WK fail %s\n", e.description.UTF8String); fflush(stdout); }
- (void)webView:(WKWebView *)w didFailProvisionalNavigation:(WKNavigation *)n withError:(NSError *)e { printf("WK failprov %s\n", e.description.UTF8String); fflush(stdout); }
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { printf("WK terminated\n"); fflush(stdout); }
static void dump_layers(CALayer *l, int depth, int *budget)
{
	if (!l || (*budget)-- <= 0) return;
	id c = l.contents;
	printf("WK layer %*s%s %.0fx%.0f at %.0f,%.0f subs %lu contents %s%s\n", depth * 2, "", object_getClassName(l), l.bounds.size.width, l.bounds.size.height, l.position.x, l.position.y, (unsigned long)l.sublayers.count,
	       c ? object_getClassName(c) : "-", [l isKindOfClass:NSClassFromString(@"CALayerHost")] ? " (CALayerHost)" : "");
	for (CALayer *s in l.sublayers) dump_layers(s, depth + 1, budget);
}
- (void)tick:(NSTimer *)t
{
	static int n;
	if (n++ == 2) { int budget = 60; dump_layers(self.view.layer, 0, &budget); fflush(stdout); }
	printf("WK state: loading %d progress %.2f title '%s' visible %d occlusion %lu active %d key %d onActiveSpace %d ticks %d\n", self.view.isLoading, self.view.estimatedProgress, self.view.title.UTF8String ?: "(nil)", self.view.window.isVisible, (unsigned long)self.view.window.occlusionState, NSApp.isActive, self.view.window.isKeyWindow, self.view.window.isOnActiveSpace, g_ticks);
	fflush(stdout);
	/* is the page running its rendering updates?  window.__n counts requestAnimationFrame callbacks: they run in WebContent's rendering update, which the UI process drives from its display link */
	[self.view evaluateJavaScript:@"[document.visibilityState, window.innerWidth + 'x' + window.innerHeight, 'raf ' + window.__n].join(' ')" completionHandler:^(id r, NSError *e) {
		printf("WK js: %s\n", r ? [[r description] UTF8String] : e.description.UTF8String);
		fflush(stdout);
	}];
}
- (void)quit:(NSTimer *)t { [NSApp terminate:nil]; }
@end

/* what WebKit's UI process asks the system before it lets the page render: the screens, the display id of the window, and a display link on it (DisplayLink.cpp) */

static void report_screens(NSWindow *w)
{
	NSArray<NSScreen *> *screens = [NSScreen screens];
	printf("SCREENS count %lu\n", (unsigned long)screens.count);
	for (NSScreen *s in screens) {
		NSNumber *num = s.deviceDescription[@"NSScreenNumber"];
		printf("SCREEN frame %.0f,%.0f %.0fx%.0f visible %.0f,%.0f %.0fx%.0f number %u scale %.1f\n", s.frame.origin.x, s.frame.origin.y, s.frame.size.width, s.frame.size.height,
		       s.visibleFrame.origin.x, s.visibleFrame.origin.y, s.visibleFrame.size.width, s.visibleFrame.size.height, num.unsignedIntValue, s.backingScaleFactor);
	}
	NSNumber *wn = w.screen.deviceDescription[@"NSScreenNumber"];
	printf("WINDOW screen %s number %u, mainDisplay %u\n", w.screen ? "yes" : "NO", wn.unsignedIntValue, CGMainDisplayID());
	CVDisplayLinkRef link = NULL;
	CVReturn r = CVDisplayLinkCreateWithCGDisplay(CGMainDisplayID(), &link);
	printf("CVDisplayLinkCreateWithCGDisplay -> %d\n", r);
	if (r == 0 && link) {
		CVDisplayLinkSetOutputHandler(link, ^CVReturn(CVDisplayLinkRef l, const CVTimeStamp *n, const CVTimeStamp *o, CVOptionFlags f, CVOptionFlags *fo) { g_ticks++; return 0; });
		printf("CVDisplayLinkStart -> %d\n", CVDisplayLinkStart(link));
	}
	fflush(stdout);
}

int main(int argc, char **argv)
{
	@autoreleasepool {
		double secs = argc > 1 ? atof(argv[1]) : 120;
		BOOL nowin = argc > 3 && strcmp(argv[3], "nowin") == 0;
		if (getenv("WKOSLOG")) os_log_set_hook(2, ^(uint8_t t, void *m) { char *x = os_log_copy_message_string(m); if (x) { fprintf(stderr, "oslog[%u]: %s\n", t, x); free(x); } });	/* pearOS has no logd: the UI process prints its own os_log lines (WebKit logs there) */
		if (getenv("WKDELAY")) sleep((unsigned)atoi(getenv("WKDELAY")));	/* time to attach dtrace before the web view exists */
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
		NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 600, 400) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
		w.title = @"wkwin";
		WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
		/* WKFEATURE="Key=0,Key2=1" switches WebKit features (private WKPreferences API); WKLISTFEATURES=1 prints the keys that mention GPU, layer, render or display */
		if (getenv("WKFEATURE") || getenv("WKLISTFEATURES")) {
			NSMutableArray *all = [NSMutableArray array];
			for (NSString *sel in @[@"_features", @"_internalDebugFeatures", @"_experimentalFeatures"]) {
				SEL s = NSSelectorFromString(sel);
				if ([WKPreferences respondsToSelector:s]) [all addObjectsFromArray:[WKPreferences performSelector:s]];
			}
			for (id f in all) {
				NSString *key = [f valueForKey:@"key"];
				if (getenv("WKLISTFEATURES") && ([key rangeOfString:@"GPU" options:NSCaseInsensitiveSearch].length || [key rangeOfString:@"Layer" options:NSCaseInsensitiveSearch].length || [key rangeOfString:@"Render" options:NSCaseInsensitiveSearch].length || [key rangeOfString:@"Display" options:NSCaseInsensitiveSearch].length))
					printf("WK feature %s = %d\n", key.UTF8String, [cfg.preferences _isEnabledForFeature:f]);
				if (getenv("WKFEATURE")) for (NSString *kv in [[NSString stringWithUTF8String:getenv("WKFEATURE")] componentsSeparatedByString:@","]) {
					NSArray *p = [kv componentsSeparatedByString:@"="];
					if (p.count == 2 && [p[0] isEqualToString:key]) { [cfg.preferences _setEnabled:[p[1] intValue] != 0 forFeature:f]; printf("WK feature %s set to %d\n", key.UTF8String, [p[1] intValue]); }
				}
			}
			fflush(stdout);
		}
		WKWebView *v = [[WKWebView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400) configuration:cfg];
		D *d = [[D alloc] init];
		d.view = v;
		v.navigationDelegate = d;
		if (!nowin) {
			w.contentView = v;
			[w makeKeyAndOrderFront:nil];
		}
		if (argc > 2 && strcmp(argv[2], "-") != 0) [v loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:[NSString stringWithUTF8String:argv[2]]]]];
		else [v loadHTMLString:@"<html><body style='background:#d00;margin:0'><script>window.__n=0;(function f(){window.__n++;requestAnimationFrame(f)})();</script><div style='margin:40px;width:300px;height:150px;background:#00f;color:#fff;font:40px sans-serif'>pearOS</div></body></html>" baseURL:nil];
		[NSTimer scheduledTimerWithTimeInterval:5 target:d selector:@selector(tick:) userInfo:nil repeats:YES];
		[NSTimer scheduledTimerWithTimeInterval:secs target:d selector:@selector(quit:) userInfo:nil repeats:NO];
		[NSApp activateIgnoringOtherApps:YES];
		report_screens(w);
		[NSApp run];
		(void)d; (void)w;
	}
	return 0;
}
