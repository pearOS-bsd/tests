/* openpanel: an NSOpenPanel (or NSSavePanel) from a plain Cocoa program, to see whether the remote panel service (ViewBridge, com.apple.appkit.xpc.openAndSavePanelService) works.
 *   openpanel [seconds] [save]
 * It runs as an application ([NSApp run]), opens the panel non-modally after the launch, prints when the completion handler runs and how many windows the application has before and
 * after, then ends the panel and quits after SECONDS.  Environment: PANEL_DIR=/path for the start directory, PANEL_OSLOG=1 prints the process's own os_log lines (pearOS has no logd).  Build on a Mac: clang -fobjc-arc -framework Cocoa openpanel.m -o openpanel */
#import <Cocoa/Cocoa.h>
#include <unistd.h>
#import <objc/runtime.h>
extern void *os_log_set_hook(uint8_t level, void (^hook)(uint8_t type, void *msg));
extern char *os_log_copy_message_string(void *msg);

@interface D : NSObject <NSApplicationDelegate>
@property (strong) NSSavePanel *panel;
@property (assign) int seconds;
@property (assign) BOOL save;
@end

@implementation D
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	NSDate *t0 = [NSDate date];
	[NSApp activateIgnoringOtherApps:YES];
	self.panel = self.save ? [NSSavePanel savePanel] : [NSOpenPanel openPanel];
	if (getenv("PANEL_DIR")) self.panel.directoryURL = [NSURL fileURLWithPath:@(getenv("PANEL_DIR"))];
	printf("PANEL class %s windows before %lu\n", object_getClassName(self.panel), (unsigned long)NSApp.windows.count);
	fflush(stdout);
	[self.panel beginWithCompletionHandler:^(NSModalResponse r) {
		printf("PANEL completion %ld after %.1f s\n", (long)r, -[t0 timeIntervalSinceNow]);
		fflush(stdout);
	}];
	[NSTimer scheduledTimerWithTimeInterval:3 repeats:YES block:^(NSTimer *t) {
		printf("PANEL state: visible %d windows %lu key %d (%.1f s)\n", self.panel.isVisible, (unsigned long)NSApp.windows.count, self.panel.isKeyWindow, -[t0 timeIntervalSinceNow]);
		fflush(stdout);
	}];
	[NSTimer scheduledTimerWithTimeInterval:self.seconds repeats:NO block:^(NSTimer *t) {
		printf("PANEL end\n");
		fflush(stdout);
		_exit(0);
	}];
}
@end

/* PANEL_ERR=1: the whole user info of every ViewBridge NSError (the os_log line of AppKit is cut at about 1000 characters) goes to /tmp/vberr.txt */
static id (*gOrigErrInit)(id, SEL, NSString *, NSInteger, NSDictionary *);
static id errInit(id self, SEL _cmd, NSString *d, NSInteger c, NSDictionary *u)
{
	id r = gOrigErrInit(self, _cmd, d, c, u);
	if ([d containsString:@"ViewBridge"]) {
		FILE *f = fopen("/tmp/vberr.txt", "a");
		if (f) { fprintf(f, "%s %ld %s\n", [d UTF8String], (long)c, [[u description] UTF8String]); fclose(f); }
	}
	return r;
}

int main(int argc, char **argv)
{
	if (getenv("PANEL_ERR")) {
		Method m = class_getInstanceMethod([NSError class], @selector(initWithDomain:code:userInfo:));
		gOrigErrInit = (id (*)(id, SEL, NSString *, NSInteger, NSDictionary *))method_getImplementation(m);
		method_setImplementation(m, (IMP)errInit);
	}
	@autoreleasepool {
		if (getenv("PANEL_OSLOG")) os_log_set_hook(2, ^(uint8_t t, void *m) { char *x = os_log_copy_message_string(m); if (x) { fprintf(stderr, "oslog[%u]: %s\n", t, x); if (getenv("PANEL_STACK") && strstr(x, "Unable")) fprintf(stderr, "STACK for the line above: %s\n", [[[NSThread callStackSymbols] description] UTF8String]); free(x); } });	/* pearOS has no logd; PANEL_STACK=1 adds the call stack of every "Unable ..." line */
		if (getenv("PANEL_PROTO")) {		/* the class of the Protocol objects (BoardServices checks isKindOfClass: of BSObjCProtocolClass) */
			Protocol *p = objc_getProtocol("NSObject"); Class pc = objc_getClass("Protocol");
			id po = (id)p; Class isa = object_getClass(po); BOOL kind = [po isKindOfClass:pc];
			printf("PROTO NSObject isa %s (%s) Protocol class %s isKindOfClass %d\n", class_getName(isa), isa == pc ? "same" : "different", class_getName(pc), (int)kind);
			fflush(stdout);
		}
		NSApplication *app = [NSApplication sharedApplication];
		D *d = [D new];
		d.seconds = argc > 1 ? atoi(argv[1]) : 30;
		d.save = argc > 2 && strcmp(argv[2], "save") == 0;
		app.delegate = d;
		[app setActivationPolicy:NSApplicationActivationPolicyRegular];
		[app run];
	}
	return 0;
}
