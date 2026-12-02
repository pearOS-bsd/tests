/* MenuTest: a plain AppKit program (Mach-O, the Mac's AppKit) that exercises real NSMenu on pearOS:
 *   - a menu bar (app menu, File with 33 items and key equivalents with every modifier, Edit, View, Go, Window, Help);
 *   - a window whose content view pops up an NSMenu on right click (+popUpContextMenu:withEvent:forView:);
 *   - an NSPopUpButton;
 *   - every action, menuWillOpen and menuDidClose is appended to $MT_LOG (default /tmp/menutest.log).
 * Environment: MT_ACCESSORY=1  the program is not an active regular application (NSApplicationActivationPolicyAccessory, like a widget host);
 *              MT_POP=x,y,s    pop the context menu up by itself at the screen point x,y (top-left origin) s seconds after the start.
 * Build on pearOS: sh build-bsd.sh OUTDIR; on a Mac: clang -fobjc-arc -o MenuTest MenuTest.m -framework Cocoa. */
#ifdef MT_OPEN_HEADERS
/* FreeBSD build: no AppKit header tree is open (the run time has the real AppKit, the Mac's, from the shared cache); the declarations this program uses */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
typedef NS_OPTIONS(NSUInteger, NSEventModifierFlags) { NSEventModifierFlagShift = 1 << 17, NSEventModifierFlagControl = 1 << 18, NSEventModifierFlagOption = 1 << 19, NSEventModifierFlagCommand = 1 << 20 };
typedef NS_OPTIONS(NSUInteger, NSWindowStyleMask) { NSWindowStyleMaskTitled = 1 << 0, NSWindowStyleMaskClosable = 1 << 1 };
typedef NS_ENUM(NSInteger, NSBackingStoreType) { NSBackingStoreBuffered = 2 };
typedef NS_ENUM(NSInteger, NSApplicationActivationPolicy) { NSApplicationActivationPolicyRegular = 0, NSApplicationActivationPolicyAccessory = 1 };
extern NSString *const NSFontAttributeName;
@class NSMenu, NSWindow, NSView, NSEvent, NSScreen;
@interface NSColor : NSObject + (NSColor *)colorWithCalibratedWhite:(CGFloat)w alpha:(CGFloat)a; - (void)set; @end
@interface NSFont : NSObject + (NSFont *)systemFontOfSize:(CGFloat)s; @end
void NSRectFill(NSRect r);
@interface NSString (MTDraw) - (void)drawAtPoint:(NSPoint)p withAttributes:(NSDictionary *)a; @end
@interface NSEvent : NSObject @property (readonly) NSPoint locationInWindow; @end
@interface NSScreen : NSObject + (NSArray *)screens; @property (readonly) NSRect frame; @end
@interface NSMenuItem : NSObject + (NSMenuItem *)separatorItem; @property (assign) id target; @property (strong) NSMenu *submenu; @property SEL action; @property (copy) NSString *title; @property NSEventModifierFlags keyEquivalentModifierMask; @end
@protocol NSMenuDelegate <NSObject> @optional - (void)menuWillOpen:(NSMenu *)m; - (void)menuDidClose:(NSMenu *)m; @end
@protocol NSMenuItemValidation <NSObject> - (BOOL)validateMenuItem:(NSMenuItem *)i; @end
@interface NSMenu : NSObject - (instancetype)initWithTitle:(NSString *)t; - (NSMenuItem *)addItemWithTitle:(NSString *)t action:(SEL)a keyEquivalent:(NSString *)k; - (void)addItem:(NSMenuItem *)i;
@property (readonly, copy) NSArray<NSMenuItem *> *itemArray; @property (copy) NSString *title; @property (assign) id<NSMenuDelegate> delegate; @property BOOL autoenablesItems;
- (BOOL)popUpMenuPositioningItem:(NSMenuItem *)i atLocation:(NSPoint)l inView:(NSView *)v; @end
@interface NSView : NSObject - (instancetype)initWithFrame:(NSRect)f; @property (readonly) NSRect bounds; - (void)addSubview:(NSView *)v; @end
@interface NSControl : NSView @property (assign) id target; @property SEL action; @end
@interface NSPopUpButton : NSControl - (instancetype)initWithFrame:(NSRect)f pullsDown:(BOOL)p; - (void)addItemsWithTitles:(NSArray *)t; @end
@interface NSWindow : NSObject - (instancetype)initWithContentRect:(NSRect)r styleMask:(NSWindowStyleMask)m backing:(NSBackingStoreType)b defer:(BOOL)d; @property (copy) NSString *title; @property (strong) NSView *contentView; - (void)makeKeyAndOrderFront:(id)s; @end
@protocol NSApplicationDelegate <NSObject> @optional - (void)applicationDidFinishLaunching:(NSNotification *)n; @end
@interface NSApplication : NSObject + (NSApplication *)sharedApplication; @property NSApplicationActivationPolicy activationPolicy; @property (assign) id<NSApplicationDelegate> delegate; @property (strong) NSMenu *mainMenu; - (void)run; - (void)activateIgnoringOtherApps:(BOOL)f; - (void)terminate:(id)s; @end
extern NSApplication *NSApp;
#import <CoreText/CoreText.h>
#else
#import <Cocoa/Cocoa.h>
#endif
#include <stdio.h>
#include <time.h>

static void L(NSString *fmt, ...)
{
	va_list ap; va_start(ap, fmt); NSString *s = [[NSString alloc] initWithFormat: fmt arguments: ap]; va_end(ap);
	const char *p = getenv("MT_LOG"); FILE *f = fopen(p ? p : "/tmp/menutest.log", "a");
	if (f) { fprintf(f, "%ld %s\n", (long)time(NULL), s.UTF8String); fclose(f); }
}

@interface MTApp : NSObject <NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation> @end
@interface MTView : NSView @property (strong) NSMenu *ctx; @end

@implementation MTView
- (BOOL)isFlipped { return YES; }
/* the key equivalent glyphs in several fonts (the Mac's menus show the symbols of the modifier keys): a line per font, with the font's name, to see which one has them */
- (void)drawRect: (NSRect)r { [[NSColor colorWithCalibratedWhite: 0.93 alpha: 1] set]; NSRectFill(self.bounds);
	[@"MenuTest: right click for a context menu" drawAtPoint: NSMakePoint(12, 12) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13] }];
	NSString *keys = @"\u2318N \u21E7\u2325\u2303\u232B\u21A9";
	int types[] = { 2, 12, 14, 11, 13 }; double y = 110;
	for (int i = 0; i < 5; i++) {
		CTFontRef f = CTFontCreateUIFontForLanguage(types[i], 13, NULL); if (!f) continue;
		NSString *nm = (__bridge_transfer NSString *)CTFontCopyPostScriptName(f);
		[[NSString stringWithFormat: @"type %d (%@): %@", types[i], nm, keys] drawAtPoint: NSMakePoint(12, y) withAttributes: @{ NSFontAttributeName: (__bridge id)f }]; y += 22;
		L(@"font type %d is %@", types[i], nm);
	}
	for (NSString *n in @[ @"SF Pro", @"Helvetica", @"Apple Symbols", @"Menlo" ]) {
		CTFontRef f = CTFontCreateWithName((__bridge CFStringRef)n, 13, NULL); if (!f) continue;
		NSString *nm = (__bridge_transfer NSString *)CTFontCopyPostScriptName(f);
		[[NSString stringWithFormat: @"%@ (%@): %@", n, nm, keys] drawAtPoint: NSMakePoint(12, y) withAttributes: @{ NSFontAttributeName: (__bridge id)f }]; y += 22;
	} }
- (NSMenu *)menuForEvent: (NSEvent *)e { L(@"menuForEvent"); return self.ctx; }
- (void)mouseDown: (NSEvent *)e { L(@"mouseDown %g,%g", e.locationInWindow.x, e.locationInWindow.y); }
@end

@implementation MTApp
- (void)act: (id)sender { L(@"action: %@", [sender title]); }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return ![i.title hasPrefix: @"Off"]; }
- (void)menuWillOpen: (NSMenu *)m { L(@"menuWillOpen %@", m.title); }
- (void)menuDidClose: (NSMenu *)m { L(@"menuDidClose %@", m.title); }
- (NSMenu *)sub: (NSString *)t items: (NSArray *)a
{
	NSMenu *m = [[NSMenu alloc] initWithTitle: t]; m.delegate = self; m.autoenablesItems = YES;
	for (id e in a) {
		if ([e isEqual: @"-"]) { [m addItem: [NSMenuItem separatorItem]]; continue; }
		NSString *key = @""; NSUInteger mask = NSEventModifierFlagCommand; NSString *title = e;
		if ([e isKindOfClass: [NSArray class]]) { title = e[0]; key = e[1]; mask = [e[2] unsignedIntegerValue]; }
		NSMenuItem *i = [m addItemWithTitle: title action: @selector(act:) keyEquivalent: key]; i.target = self; i.keyEquivalentModifierMask = mask;
	}
	return m;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n
{
	NSUInteger C = NSEventModifierFlagCommand, S = NSEventModifierFlagShift, O = NSEventModifierFlagOption, K = NSEventModifierFlagControl;
	NSMenu *bar = [NSMenu new];
	NSArray *file = @[ @[@"New Window", @"n", @(C)], @[@"New Folder", @"n", @(C | S)], @"-", @[@"Open", @"o", @(C)], @[@"Open in New Window", @"o", @(C | K)], @[@"Close All", @"w", @(C | O)],
		@[@"Get Info", @"i", @(C)], @[@"Make Alias", @"a", @(C | K)], @"-", @[@"Quick Look", @"y", @(C)], @[@"Off disabled item", @"d", @(C | S | O | K)], @"Compress", @"Duplicate", @"Rename" ];
	NSMutableArray *long33 = [file mutableCopy]; for (int i = 0; i < 20; i++) [long33 addObject: [NSString stringWithFormat: @"Filler item %d", i + 1]];
	NSArray *spec = @[ @[@"MenuTest", @[ @[@"About MenuTest", @"", @(0)], @"-", @[@"Quit MenuTest", @"q", @(C)] ]], @[@"File", long33], @[@"Edit", @[ @[@"Undo", @"z", @(C)], @[@"Redo", @"z", @(C | S)], @"-", @[@"Cut", @"x", @(C)], @[@"Copy", @"c", @(C)], @[@"Paste", @"v", @(C)] ]],
		@[@"View", @[ @[@"as Icons", @"1", @(C)], @[@"as List", @"2", @(C)], @[@"Show Path Bar", @"p", @(C | O)] ]], @[@"Go", @[ @[@"Back", @"[", @(C)], @[@"Forward", @"]", @(C)] ]],
		@[@"Window", @[ @[@"Minimize", @"m", @(C)], @"Zoom" ]], @[@"Help", @[ @"MenuTest Help" ]] ];
	for (NSArray *s in spec) {
		NSMenuItem *it = [bar addItemWithTitle: s[0] action: NULL keyEquivalent: @""]; NSMenu *m = [self sub: s[0] items: s[1]];
		if ([s[0] isEqual: @"MenuTest"]) for (NSMenuItem *q in m.itemArray) if ([q.title hasPrefix: @"Quit"]) { q.action = @selector(terminate:); q.target = NSApp; }
		it.submenu = m;
	}
	[NSApp setMainMenu: bar];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 200, 480, 300) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"MenuTest"; MTView *v = [[MTView alloc] initWithFrame: NSMakeRect(0, 0, 480, 300)];
	v.ctx = [self sub: @"Context" items: @[ @"Open", @"Move to Trash", @"-", @[@"Get Info", @"i", @(C)], @"Rename", @[@"Quick Look", @"y", @(C)] ]];
	NSPopUpButton *pb = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(20, 60, 160, 26) pullsDown: NO]; [pb addItemsWithTitles: @[@"Red", @"Green", @"Blue"]];
	[pb setTarget: self]; [pb setAction: @selector(act:)]; [v addSubview: pb]; w.contentView = v; [w makeKeyAndOrderFront: nil];
	[NSApp activateIgnoringOtherApps: YES];
	L(@"launched, policy %ld", (long)NSApp.activationPolicy);
	const char *pop = getenv("MT_POP");
	if (pop) {
		int x = 0, y = 0, s = 3; sscanf(pop, "%d,%d,%d", &x, &y, &s);
		NSMenu *ctx = v.ctx; NSScreen *sc = NSScreen.screens.firstObject;
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)s * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
			L(@"popping up at %d,%d", x, y);
			BOOL r = [ctx popUpMenuPositioningItem: nil atLocation: NSMakePoint(x, sc.frame.size.height - y) inView: nil];
			L(@"popUp returned %d", r); });
	}
}
@end

int main(void)
{
	@autoreleasepool {
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy: getenv("MT_ACCESSORY") ? NSApplicationActivationPolicyAccessory : NSApplicationActivationPolicyRegular];
		MTApp *d = [MTApp new]; [NSApp setDelegate: d];
		[NSApp run];
	}
	return 0;
}
