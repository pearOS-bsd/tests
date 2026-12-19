/* svcprobe: loaded into a dev copy of the panel's view service by an added LC_LOAD_DYLIB; a few seconds after the start it logs, from inside the service, the bundle state: main bundle, bundleForClass of the FinderKit classes, nibBundle of a tag editor controller, the identifiers.  /tmp/svcprobe-PID.log */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <mach-o/dyld.h>
#include <unistd.h>
#include <fcntl.h>
#include <dlfcn.h>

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

__attribute__((constructor)) static void svcprobe_init(void)
{
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{ probe("2 s"); });
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{ probe("6 s"); });
}
