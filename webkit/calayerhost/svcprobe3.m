/* svcprobe2: dev dylib added (LC_LOAD_DYLIB) to a copy of the panel's view service.  Logs to /tmp/svcprobe2-PID.log:
   every -[NSNib _initWithNibNamed:bundle:options:] (name, bundle, result, the whole exception with its stack), every NSBundle created for the path /tmp (with a stack),
   and a change of +[NSBundle mainBundle] (polled every 2 ms).  If /tmp/svcprobe2.preload exists a plain NSNib of the FinderKit's TagEditorView is made first. */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <unistd.h>
#include <pthread.h>

static FILE *lf(void)
{
	static FILE *f;
	if (!f) { char p[128]; snprintf(p, sizeof(p), "/tmp/svcprobe2-%d.log", getpid()); f = fopen(p, "a"); if (f) setvbuf(f, NULL, _IOLBF, 0); }
	return f;
}
#define L(...) do { FILE *f_ = lf(); if (f_) { fprintf(f_, __VA_ARGS__); fflush(f_); } } while (0)

static id (*gNibInit)(id, SEL, id, id, unsigned long);
static id myNibInit(id self, SEL _cmd, id name, id bundle, unsigned long opts)
{
	L("NSNib init name %s bundle %s opts %lu\n", [[name description] UTF8String] ?: "(nil)", [[bundle description] UTF8String] ?: "(nil)", opts);
	id r = nil;
	@try { r = gNibInit(self, _cmd, name, bundle, opts); }
	@catch (id e) {
		L("NSNib init EXCEPTION %s\n", [[e description] UTF8String]);
		L("  userInfo %s\n  stack %s\n", [[[e userInfo] description] UTF8String] ?: "-", [[[e callStackSymbols] description] UTF8String] ?: "-");
		@throw;
	}
	L("NSNib init -> %p\n", r);
	return r;
}

static id (*gInitPath)(id, SEL, id);
static id myInitPath(id self, SEL _cmd, id p)
{
	if ([p isEqual:@"/tmp"] || [p isEqual:@"/tmp/"]) L("NSBundle initWithPath:/tmp from %s\n", [[[NSThread callStackSymbols] description] UTF8String]);
	return gInitPath(self, _cmd, p);
}
static id (*gInitURL)(id, SEL, id);
static id myInitURL(id self, SEL _cmd, id u)
{
	if ([[u path] hasPrefix:@"/tmp"] && [[[u path] stringByDeletingLastPathComponent] isEqual:@"/"]) L("NSBundle initWithURL:%s from %s\n", [[u description] UTF8String], [[[NSThread callStackSymbols] description] UTF8String]);
	return gInitURL(self, _cmd, u);
}


static long (*gPerm)(id, SEL, void *, id *);
static long myPerm(id self, SEL _cmd, void *perm, id *err)
{
	L("FIDSNode nodePermissions: self %p class %s\n", self, class_getName(object_getClass(self)));
	@try {
		L("  description %s\n", [[self description] UTF8String] ?: "(nil)");
		const char *sels[] = { "name", "fileURL", "url", "path", "displayName", "isValid", "isDirectory", "volumeRefNum", "nodeType", NULL };
		for (int i = 0; sels[i]; i++) {
			SEL sl = sel_registerName(sels[i]);
			if ([self respondsToSelector:sl]) { id v = [self performSelector:sl]; L("  %s = %s\n", sels[i], v ? [[v description] UTF8String] : "(nil/0)"); }
		}
		unsigned n = 0; Ivar *iv = class_copyIvarList(object_getClass(self), &n);
		for (unsigned i = 0; i < n; i++) { const char *t = ivar_getTypeEncoding(iv[i]); L("  ivar %s %s @%td", ivar_getName(iv[i]), t, ivar_getOffset(iv[i])); if (t && t[0] == '@') L(" = %p", (void *)object_getIvar(self, iv[i])); L("\n"); }
		free(iv);
	} @catch (id e) { L("  exception %s\n", [[e description] UTF8String]); }
	return gPerm(self, _cmd, perm, err);
}

static void *poll(void *a)
{
	NSString *last = nil;
	for (int i = 0; i < 4000; i++) {
		@autoreleasepool {
			NSString *d = [[NSBundle mainBundle] description];
			if (![d isEqual:last]) { L("[%d ms] mainBundle now %s\n", i * 2, [d UTF8String]); last = [d copy]; }
		}
		usleep(2000);
	}
	return NULL;
}

__attribute__((constructor)) static void svcprobe2_init(void)
{
	L("constructor pid %d\n", getpid());
	Class nib = objc_getClass("NSNib");
	Method m = class_getInstanceMethod(nib, sel_registerName("_initWithNibNamed:bundle:options:"));
	if (m) { gNibInit = (void *)method_getImplementation(m); method_setImplementation(m, (IMP)myNibInit); } else L("no _initWithNibNamed:bundle:options:\n");
	m = class_getInstanceMethod(objc_getClass("NSBundle"), sel_registerName("initWithPath:"));
	gInitPath = (void *)method_getImplementation(m); method_setImplementation(m, (IMP)myInitPath);
	m = class_getInstanceMethod(objc_getClass("NSBundle"), sel_registerName("initWithURL:"));
	gInitURL = (void *)method_getImplementation(m); method_setImplementation(m, (IMP)myInitURL);
	if (access("/tmp/svcprobe2.preload", F_OK) == 0) {
		@try {
			NSBundle *b = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/FinderKit.framework"];
			id n = [[NSClassFromString(@"NSNib") alloc] initWithNibNamed:@"TagEditorView" bundle:b];
			L("preload NSNib -> %p\n", n);
		} @catch (id e) { L("preload exception %s\n", [[e description] UTF8String]); }
	}
	{ Class fn = objc_getClass("FIDSNode"); Method pm = fn ? class_getInstanceMethod(fn, sel_registerName("nodePermissions:error:")) : NULL;
	  if (pm) { gPerm = (void *)method_getImplementation(pm); method_setImplementation(pm, (IMP)myPerm); } else L("no FIDSNode nodePermissions:error: yet\n"); }
	pthread_t t; pthread_create(&t, NULL, poll, NULL);
}
