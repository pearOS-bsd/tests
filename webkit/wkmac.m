#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
@interface D : NSObject <WKNavigationDelegate> @end
@implementation D
- (void)webView:(WKWebView *)w didFinishNavigation:(WKNavigation *)n { printf("didFinish title '%s'\n", w.title.UTF8String); fflush(stdout); }
- (void)webView:(WKWebView *)w didFailNavigation:(WKNavigation *)n withError:(NSError *)e { printf("fail %s\n", e.description.UTF8String); }
- (void)webView:(WKWebView *)w didFailProvisionalNavigation:(WKNavigation *)n withError:(NSError *)e { printf("failprov %s\n", e.description.UTF8String); }
@end
int main(void) { @autoreleasepool {
	[NSApplication sharedApplication]; puts("NSApplication ok");
	WKWebViewConfiguration *c = [[WKWebViewConfiguration alloc] init];
	WKWebView *w = [[WKWebView alloc] initWithFrame:NSMakeRect(0,0,400,300) configuration:c]; printf("WKWebView %p\n", w);
	D *d = [D new]; w.navigationDelegate = d;
	id nav = [w loadHTMLString:@"<title>pear</title><p>hello" baseURL:nil]; printf("loadHTMLString -> %p\n", nav);
	for (int i = 0; i < 40; i++) [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
	printf("title '%s' loading %d\n", w.title ? w.title.UTF8String : "(nil)", w.isLoading);
	[w evaluateJavaScript:@"6*7" completionHandler:^(id r, NSError *e){ printf("js %s %s\n", [[r description] UTF8String], e ? [[e description] UTF8String] : ""); fflush(stdout); }];
	for (int i = 0; i < 20; i++) [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
} return 0; }
