/* svcprobe: loaded into a dev copy of the panel's view service by an added LC_LOAD_DYLIB; a few seconds after the start it logs, from inside the service, the bundle state: main bundle, bundleForClass of the FinderKit classes, nibBundle of a tag editor controller, the identifiers.  /tmp/svcprobe-PID.log */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <mach-o/dyld.h>
#include <unistd.h>
#include <fcntl.h>
#include <dlfcn.h>
#include <stdlib.h>
#include <signal.h>
#include <execinfo.h>

static void probe(const char *tag)
{
	char path[128], cwd[512] = "", exe[1024] = "";
	snprintf(path, sizeof(path), "/tmp/svcprobe-%d.log", getpid());
	FILE *f = fopen(path, "a");
	if (!f) return;
	uint32_t n = sizeof(exe); _NSGetExecutablePath(exe, &n);
	getcwd(cwd, sizeof(cwd));
	fprintf(f, "== %s: exe %s cwd %s\n", tag, exe, cwd);
	@try {
		fprintf(f, "main bundle %s\n", [[[NSBundle mainBundle] description] UTF8String]);
		fprintf(f, "main bundle id %s\n", [[[NSBundle mainBundle] bundleIdentifier] UTF8String] ?: "(nil)");
		const char *names[] = { "FI_TViewController", "FI_TTagEditorController", "NSViewController", NULL };
		for (int i = 0; names[i]; i++) {
			Class c = objc_getClass(names[i]);
			fprintf(f, "%s: class %p image %s bundleForClass %s\n", names[i], (void *)c, c && class_getImageName(c) ? class_getImageName(c) : "(null)", c ? [[[NSBundle bundleForClass:c] description] UTF8String] : "-");
		}
		fprintf(f, "bundleWithIdentifier FinderKit %s\n", [[[NSBundle bundleWithIdentifier:@"com.apple.FinderKit"] description] UTF8String] ?: "(nil)");
		Class t = objc_getClass("FI_TTagEditorController");
		if (t) {
			id o = [[[t alloc] init] autorelease];
			id b = [o performSelector:sel_registerName("nibBundle")];
			fprintf(f, "tag editor nibBundle %s, IMP %p\n", b ? [[b description] UTF8String] : "(nil)", (void *)class_getMethodImplementation(t, sel_registerName("nibBundle")));
		}
		fprintf(f, "all bundles:\n");
		for (NSBundle *b in [NSBundle allBundles]) fprintf(f, "  %s\n", [[b description] UTF8String]);
		fprintf(f, "all frameworks:\n");
		for (NSBundle *b in [NSBundle allFrameworks]) fprintf(f, "  %s\n", [[b description] UTF8String]);
	} @catch (id e) { fprintf(f, "exception %s\n", [[e description] UTF8String]); }
	fclose(f);
}

static void svc_crash(int sig, siginfo_t *si, void *uc)
{
	char path[128];
	void *bt[40];
	int n = backtrace(bt, 40);
	snprintf(path, sizeof(path), "/tmp/svcprobe-%d.log", getpid());
	int fd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0666);
	dprintf(fd, "SIGNAL %d fault address %p\n", sig, si->si_addr);
	backtrace_symbols_fd(bt, n, fd);
	_exit(128 + sig);
}
static void (*gOrigLoadView)(id, SEL);
static void myLoadView(id self, SEL _cmd)
{
	char path[128];
	snprintf(path, sizeof(path), "/tmp/svcprobe-%d.log", getpid());
	FILE *f = fopen(path, "a");
	if (f) {
		Class c = object_getClass(self);
		fprintf(f, "loadView of %s (superclass %s, image %s): nibName %s nibBundle %s, ivar bundle via KVC %s\n", class_getName(c), class_getName(class_getSuperclass(c)), class_getImageName(c) ?: "(null)",
			[[self performSelector:sel_registerName("nibName")] UTF8String] ?: "(nil)", [[[self performSelector:sel_registerName("nibBundle")] description] UTF8String] ?: "(nil)", "-");
		NSBundle *nb = [self performSelector:sel_registerName("nibBundle")];
		NSString *nn = [self performSelector:sel_registerName("nibName")];
		fprintf(f, "pathForResource %s, URLForResource %s, resourcePath %s\n", [[nb pathForResource:nn ofType:@"nib"] UTF8String] ?: "(nil)", [[[nb URLForResource:nn withExtension:@"nib"] description] UTF8String] ?: "(nil)", [[nb resourcePath] UTF8String] ?: "(nil)");
		fprintf(f, "preferred localizations %s, bundle localizations %s\n", [[[NSBundle preferredLocalizationsFromArray:[nb localizations]] description] UTF8String], [[[nb localizations] description] UTF8String]);
		@try { id nib = [[NSClassFromString(@"NSNib") alloc] performSelector:sel_registerName("initWithNibNamed:bundle:") withObject:nn withObject:nb]; fprintf(f, "NSNib initWithNibNamed:bundle: -> %s\n", nib ? "ok" : "nil"); } @catch (id e) { fprintf(f, "NSNib exception %s\n", [[e description] UTF8String]); }
		fclose(f);
	}
	gOrigLoadView(self, _cmd);
}

__attribute__((constructor)) static void svcprobe_init(void)
{
	{
		Method m = class_getInstanceMethod(objc_getClass("NSViewController"), sel_registerName("loadView"));
		gOrigLoadView = (void (*)(id, SEL))method_getImplementation(m);
		method_setImplementation(m, (IMP)myLoadView);
	}
	{ struct sigaction sa; memset(&sa, 0, sizeof(sa)); sa.sa_sigaction = svc_crash; sa.sa_flags = SA_SIGINFO; sigaction(SIGSEGV, &sa, NULL); sigaction(SIGBUS, &sa, NULL); sigaction(SIGILL, &sa, NULL); }
	probe("constructor");
	for (int k = 1; k <= 12; k++) {
		char *tag = NULL; asprintf(&tag, "%d ms", k * 250);
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, k * 250 * NSEC_PER_MSEC), dispatch_get_global_queue(0, 0), ^{ probe(tag); });
	}
}
