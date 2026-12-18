/* wkwin: a window with a WKWebView that loads an HTML string (no network), to see whether the page
 * is drawn.  The page is a red page with a big blue box.
 *   wkwin [seconds] [url|-] [nowin]
 * with a url the page is loaded from it instead; "nowin": the view is not put into a window.
 * It runs as a real application ([NSApp run]): WebKit draws only for a visible, active view. */
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <CoreVideo/CoreVideo.h>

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
- (void)tick:(NSTimer *)t
{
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
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
		NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 600, 400) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
		w.title = @"wkwin";
		WKWebView *v = [[WKWebView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400) configuration:[[WKWebViewConfiguration alloc] init]];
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
