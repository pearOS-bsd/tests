/* EvtTest: a plain AppKit program (Mach-O, the Mac's AppKit) that isolates the event handling bugs of the Cocoa Finder on pearOS:
 *   - a titled window with an NSToolbar (a segmented control with four segments and a search field, as the Finder's toolbar);
 *   - in the content view: an NSSlider, an NSSegmentedControl, an NSButton, an NSTextField, a custom view that logs mouse and key events;
 *   - a main menu whose items have key equivalents (Cmd-W performClose:, Cmd-A, Cmd-D, Cmd-Shift-N, Cmd-Delete);
 *   - every action, every NSEvent seen by a local monitor, the key / main window state and the application's activation go to $ET_LOG (default /tmp/evttest.log).
 * Build on pearOS: sh build-bsd.sh OUTDIR; on a Mac: clang -fobjc-arc -DET_MAC -o EvtTest EvtTest.m -framework Cocoa. */
#ifdef ET_OPEN_HEADERS
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
typedef NS_OPTIONS(NSUInteger, NSEventModifierFlags) { NSEventModifierFlagShift = 1 << 17, NSEventModifierFlagControl = 1 << 18, NSEventModifierFlagOption = 1 << 19, NSEventModifierFlagCommand = 1 << 20 };
typedef NS_OPTIONS(NSUInteger, NSWindowStyleMask) { NSWindowStyleMaskTitled = 1, NSWindowStyleMaskClosable = 2, NSWindowStyleMaskMiniaturizable = 4, NSWindowStyleMaskResizable = 8 };
typedef NS_ENUM(NSInteger, NSBackingStoreType) { NSBackingStoreBuffered = 2 };
typedef NS_ENUM(NSInteger, NSSegmentSwitchTracking) { NSSegmentSwitchTrackingSelectOne = 0, NSSegmentSwitchTrackingSelectAny = 1, NSSegmentSwitchTrackingMomentary = 2 };
typedef NS_ENUM(NSInteger, NSToolbarDisplayMode) { NSToolbarDisplayModeIconOnly = 2 };
extern NSString *const NSToolbarFlexibleSpaceItemIdentifier, *const NSFontAttributeName;
@class NSMenu, NSWindow, NSView, NSEvent, NSToolbar, NSToolbarItem, NSImage;
@interface NSColor : NSObject + (NSColor *)colorWithCalibratedWhite:(CGFloat)w alpha:(CGFloat)a; + (NSColor *)colorWithCalibratedRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a; - (void)set; @end
void NSRectFill(NSRect r);
@interface NSEvent : NSObject @property (readonly) NSPoint locationInWindow; @property (readonly) NSInteger type; @property (readonly) NSUInteger modifierFlags; @property (readonly) NSInteger windowNumber; @property (readonly) NSInteger clickCount;
@property (readonly, copy) NSString *charactersIgnoringModifiers; @property (readonly) unsigned short keyCode;
+ (id)addLocalMonitorForEventsMatchingMask:(unsigned long long)m handler:(NSEvent *(^)(NSEvent *))h; @end
@interface NSMenuItem : NSObject @property (assign) id target; @property SEL action; @property (copy) NSString *title; @property NSEventModifierFlags keyEquivalentModifierMask; @end
@interface NSMenu : NSObject - (instancetype)initWithTitle:(NSString *)t; - (NSMenuItem *)addItemWithTitle:(NSString *)t action:(SEL)a keyEquivalent:(NSString *)k; @end
@class NSMenu; @interface NSMenuItem (S) @property (strong) NSMenu *submenu; @end
@interface NSView : NSObject - (instancetype)initWithFrame:(NSRect)f; @property (readonly) NSRect bounds; - (void)addSubview:(NSView *)v; - (NSPoint)convertPoint:(NSPoint)p fromView:(NSView *)v; @end
@interface NSControl : NSView @property (assign) id target; @property SEL action; @property (copy) NSString *stringValue; @property double doubleValue; @end
@interface NSButton : NSControl @property (copy) NSString *title; @end
@interface NSTextField : NSControl @end
@interface NSSearchField : NSTextField @end
@interface NSSlider : NSControl @property double minValue, maxValue; @end
@interface NSSegmentedControl : NSControl @property NSInteger segmentCount; @property NSInteger selectedSegment; - (void)setLabel:(NSString *)l forSegment:(NSInteger)s; @end
@interface NSToolbarItem : NSObject - (instancetype)initWithItemIdentifier:(NSString *)i; @property (copy) NSString *label; @property (strong) NSView *view; @end
@protocol NSToolbarDelegate <NSObject> - (NSArray<NSString *> *)toolbarDefaultItemIdentifiers:(NSToolbar *)t; - (NSArray<NSString *> *)toolbarAllowedItemIdentifiers:(NSToolbar *)t; - (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSString *)i willBeInsertedIntoToolbar:(BOOL)f; @end
@interface NSToolbar : NSObject - (instancetype)initWithIdentifier:(NSString *)i; @property (assign) id<NSToolbarDelegate> delegate; @property NSToolbarDisplayMode displayMode; @end
@interface NSWindow : NSObject - (instancetype)initWithContentRect:(NSRect)r styleMask:(NSWindowStyleMask)m backing:(NSBackingStoreType)b defer:(BOOL)d; @property (copy) NSString *title; @property (strong) NSView *contentView; @property (strong) NSToolbar *toolbar; @property (assign) id delegate;
@property NSInteger level; @property (readonly) id firstResponder; @property (readonly, getter=isKeyWindow) BOOL keyWindow; @property (readonly, getter=isMainWindow) BOOL mainWindow; - (void)makeKeyAndOrderFront:(id)s; - (void)performClose:(id)s; - (BOOL)makeFirstResponder:(id)r; @end
@interface NSApplication : NSObject + (NSApplication *)sharedApplication; @property (assign) id delegate; @property (strong) NSMenu *mainMenu; @property (readonly, getter=isActive) BOOL active; @property (readonly, strong) NSWindow *keyWindow; - (void)run; - (void)activateIgnoringOtherApps:(BOOL)f; - (BOOL)setActivationPolicy:(NSInteger)p; @end
extern NSApplication *NSApp;
#else
#import <Cocoa/Cocoa.h>
#endif
#include <stdio.h>
#include <signal.h>
#include <execinfo.h>
#include <fcntl.h>
#include <unistd.h>
#include <time.h>
#include <sys/time.h>

/* the number of entries of this task's Mach port table (darwinator keeps 1024 per task: a task that leaks ports ends in a failed mach_port_allocate) */
extern unsigned mach_task_self_;
extern int mach_port_names(unsigned task, unsigned **names, unsigned *ncnt, unsigned **types, unsigned *tcnt);
static unsigned port_count(void) { unsigned *n = NULL, *t = NULL, nc = 0, tc = 0; if (mach_port_names(mach_task_self_, &n, &nc, &t, &tc) != 0) return 0; return nc; }

static void L(NSString *fmt, ...)
{
	va_list ap; va_start(ap, fmt); NSString *s = [[NSString alloc] initWithFormat: fmt arguments: ap]; va_end(ap);
	const char *p = getenv("ET_LOG"); FILE *f = fopen(p ? p : "/tmp/evttest.log", "a"); struct timeval tv; gettimeofday(&tv, NULL);
	if (f) { fprintf(f, "%ld.%03d %s\n", (long)tv.tv_sec, (int)(tv.tv_usec / 1000), s.UTF8String); fclose(f); }
}

@interface ETView : NSView @end
@implementation ETView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (void)drawRect: (NSRect)r { [[NSColor colorWithCalibratedWhite: 0.93 alpha: 1] set]; NSRectFill(self.bounds); [[NSColor colorWithCalibratedRed: 0.8 green: 0.9 blue: 0.8 alpha: 1] set]; NSRectFill(NSMakeRect(20, 150, 300, 80)); }
- (void)mouseDown: (NSEvent *)e { L(@"view mouseDown %g,%g clicks %ld", e.locationInWindow.x, e.locationInWindow.y, (long)e.clickCount); }
- (void)mouseDragged: (NSEvent *)e { L(@"view mouseDragged %g,%g", e.locationInWindow.x, e.locationInWindow.y); }
- (void)mouseUp: (NSEvent *)e { L(@"view mouseUp %g,%g", e.locationInWindow.x, e.locationInWindow.y); }
- (void)keyDown: (NSEvent *)e { L(@"view keyDown %@ code %d flags %#lx", e.charactersIgnoringModifiers, e.keyCode, (unsigned long)e.modifierFlags); }
- (BOOL)performKeyEquivalent: (NSEvent *)e { L(@"view performKeyEquivalent %@ flags %#lx", e.charactersIgnoringModifiers, (unsigned long)e.modifierFlags); return NO; }
@end

@interface ETApp : NSObject <NSToolbarDelegate> { NSSegmentedControl *tbSeg; NSSearchField *tbSearch; } @end
@implementation ETApp
- (void)tick: (id)t { L(@"tick mode %@ ports %u first responder %@", [[NSRunLoop currentRunLoop] currentMode], port_count(), [[NSApp keyWindow] firstResponder]); }
- (void)seg: (id)s { L(@"ACTION toolbar segmented selected %ld", (long)[s selectedSegment]); }
- (void)search: (id)s { L(@"ACTION toolbar search '%@'", [s stringValue]); }
- (void)slider: (id)s { L(@"ACTION slider %g", [s doubleValue]); }
- (void)seg2: (id)s { L(@"ACTION content segmented selected %ld", (long)[s selectedSegment]); }
- (void)button: (id)s { L(@"ACTION button"); }
- (void)text: (id)s { L(@"ACTION text '%@'", [s stringValue]); }
- (void)menu: (id)s { L(@"MENU %@", [s title]); }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return YES; }
- (void)windowDidBecomeKey: (NSNotification *)n { L(@"window didBecomeKey"); }
- (void)windowDidResignKey: (NSNotification *)n { L(@"window didResignKey"); }
- (void)windowDidBecomeMain: (NSNotification *)n { L(@"window didBecomeMain"); }
- (void)windowWillClose: (NSNotification *)n { L(@"window willClose"); }
- (void)applicationDidBecomeActive: (NSNotification *)n { L(@"app didBecomeActive"); }
- (void)applicationDidResignActive: (NSNotification *)n { L(@"app didResignActive"); }
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"seg", NSToolbarFlexibleSpaceItemIdentifier, @"search" ]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)ident willBeInsertedIntoToolbar: (BOOL)flag
{
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident];
	if ([ident isEqual: @"seg"]) { it.label = @"View"; tbSeg = [[NSSegmentedControl alloc] initWithFrame: NSMakeRect(0, 0, 160, 26)]; tbSeg.segmentCount = 4; for (int i = 0; i < 4; i++) [tbSeg setLabel: [NSString stringWithFormat: @"%c", 'A' + i] forSegment: i]; tbSeg.target = self; tbSeg.action = @selector(seg:); it.view = tbSeg; }
	else { it.label = @"Search"; tbSearch = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 160, 28)]; tbSearch.target = self; tbSearch.action = @selector(search:); it.view = tbSearch; }
	return it;
}
- (NSMenu *)sub: (NSString *)t items: (NSArray *)a
{
	NSMenu *m = [[NSMenu alloc] initWithTitle: t];
	for (NSArray *e in a) { SEL act = [e[3] isEqual: @"close"] ? @selector(performClose:) : @selector(menu:); NSMenuItem *i = [m addItemWithTitle: e[0] action: act keyEquivalent: e[1]]; if (act == @selector(menu:)) i.target = self; i.keyEquivalentModifierMask = [e[2] unsignedIntegerValue]; }
	return m;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n
{
	NSUInteger C = NSEventModifierFlagCommand, S = NSEventModifierFlagShift;
	NSMenu *bar = [[NSMenu alloc] initWithTitle: @""];
	NSArray *spec = @[ @[@"EvtTest", @[ @[@"Quit EvtTest", @"q", @(C), @""] ]], @[@"File", @[ @[@"Close Window", @"w", @(C), @"close"], @[@"New Folder", @"n", @(C | S), @""], @[@"Duplicate", @"d", @(C), @""] ]],
		@[@"Edit", @[ @[@"Select All", @"a", @(C), @""], @[@"Move to Trash", @"\x7f", @(C), @""] ]] ];
	for (NSArray *s in spec) { NSMenuItem *it = [bar addItemWithTitle: s[0] action: NULL keyEquivalent: @""]; it.submenu = [self sub: s[0] items: s[1]]; }
	[NSApp setMainMenu: bar];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 200, 560, 340) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"EvtTest"; w.delegate = self;
	if (getenv("ET_LEVEL")) w.level = atoi(getenv("ET_LEVEL"));	/* above the Dock's window (20), which can cover the whole screen with no event shape */
	ETView *v = [[ETView alloc] initWithFrame: NSMakeRect(0, 0, 560, 340)];
	NSSlider *sl = [[NSSlider alloc] initWithFrame: NSMakeRect(20, 20, 200, 20)]; sl.minValue = 0; sl.maxValue = 100; sl.target = self; sl.action = @selector(slider:); [v addSubview: sl];
	NSSegmentedControl *sg = [[NSSegmentedControl alloc] initWithFrame: NSMakeRect(20, 60, 160, 26)]; sg.segmentCount = 4; for (int i = 0; i < 4; i++) [sg setLabel: [NSString stringWithFormat: @"%d", i + 1] forSegment: i]; sg.target = self; sg.action = @selector(seg2:); [v addSubview: sg];
	NSButton *b = [[NSButton alloc] initWithFrame: NSMakeRect(20, 100, 100, 28)]; b.title = @"Button"; b.target = self; b.action = @selector(button:); [v addSubview: b];
	NSTextField *tf = [[NSTextField alloc] initWithFrame: NSMakeRect(300, 20, 200, 24)]; tf.target = self; tf.action = @selector(text:); [v addSubview: tf];
	w.contentView = v;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"EvtTest"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb;
	[NSEvent addLocalMonitorForEventsMatchingMask: ~0ULL handler: ^NSEvent *(NSEvent *e) { if (e.type != 5 /* mouse moved */) L(@"event type %ld win %ld at %g,%g flags %#lx ports %u", (long)e.type, (long)e.windowNumber, e.locationInWindow.x, e.locationInWindow.y, (unsigned long)e.modifierFlags, port_count()); return e; }];
	[w makeKeyAndOrderFront: nil];
	if (getenv("ET_TICK")) [[NSRunLoop currentRunLoop] addTimer: [NSTimer timerWithTimeInterval: 1 target: self selector: @selector(tick:) userInfo: nil repeats: YES] forMode: NSRunLoopCommonModes];
	[NSApp activateIgnoringOtherApps: YES];
	L(@"launched ports %u", port_count());
}
@end

/* kill -USR1 <pid>: the stack of the main thread goes to $ET_LOG (where a hang sits) */
static void on_usr1(int sig) { void *b[96]; int n = backtrace(b, 96); const char *p = getenv("ET_LOG"); int fd = open(p ? p : "/tmp/evttest.log", O_WRONLY | O_APPEND | O_CREAT, 0666); if (fd >= 0) { backtrace_symbols_fd(b, n, fd); close(fd); } }

int main(void)
{
	signal(SIGUSR1, on_usr1);
	@autoreleasepool {
		[NSApplication sharedApplication]; [NSApp setActivationPolicy: 0]; ETApp *d = [ETApp new]; NSApp.delegate = d;
		[[NSNotificationCenter defaultCenter] addObserver: d selector: @selector(applicationDidBecomeActive:) name: @"NSApplicationDidBecomeActiveNotification" object: nil];
		[[NSNotificationCenter defaultCenter] addObserver: d selector: @selector(applicationDidResignActive:) name: @"NSApplicationDidResignActiveNotification" object: nil];
		[NSApp run];
	}
	return 0;
}
