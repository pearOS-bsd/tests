/* ctxb: process B of the remote-layer test.  Shows the layer of another process's remote
 * CAContext in a window through a CALayerHost (what WebKit's UI process does).
 *   ctxb CONTEXT-ID [seconds]
 * Private QuartzCore API, declared here (no Apple header is copied). */
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>

@interface CALayerHost : CALayer
@property uint32_t contextId;
@property BOOL inheritsSecurity;
@end

int main(int argc, char **argv)
{
	@autoreleasepool {
		if (argc < 2) { fprintf(stderr, "usage: ctxb contextid [seconds]\n"); return 2; }
		uint32_t cid = (uint32_t)strtoul(argv[1], NULL, 0);
		double secs = argc > 2 ? atof(argv[2]) : 120;
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
		NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(200, 200, 400, 300) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
		w.title = @"ctxb";
		NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 400, 300)];
		v.wantsLayer = YES;
		w.contentView = v;
		CALayerHost *h = [CALayerHost layer];
		h.contextId = cid;
		h.bounds = CGRectMake(0, 0, 300, 200);
		h.anchorPoint = CGPointZero;
		h.position = CGPointMake(50, 50);
		[v.layer addSublayer:h];
		[w makeKeyAndOrderFront:nil];
		[NSApp activateIgnoringOtherApps:YES];
		printf("HOSTED %u\n", cid);
		fflush(stdout);
		[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:secs]];
	}
	return 0;
}
