/* fidsroots: the root nodes of DesktopServicesPriv (+[FINode _allRootInstances]) and their children (iteratorWithOptions: first / next), each child's description and nodePermissions.
 * The last line printed before an exit is the node that crashes.  Same program on a Mac and on pearOS.   fidsroots [options]
 * Build on a Mac: clang -fobjc-arc -o fidsroots fidsroots.m -framework Foundation */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>

static void perm(id n)
{
	unsigned int p = 0xdeadbeef;
	NSError *err = nil;
	BOOL ok = ((BOOL (*)(id, SEL, unsigned int *, NSError **))objc_msgSend)(n, sel_registerName("nodePermissions:error:"), &p, &err);
	printf("      perm ok %d\n", ok);
	fflush(stdout);
}

static void kids(id n, int depth)
{
	id it = ((id (*)(id, SEL, unsigned))objc_msgSend)(n, sel_registerName("iteratorWithOptions:"), 0);
	if (!it) { printf("%*s(no iterator)\n", depth * 2, ""); return; }
	int c = 0;
	for (id k = ((id (*)(id, SEL))objc_msgSend)(it, sel_registerName("first")); k && c < 40; k = ((id (*)(id, SEL))objc_msgSend)(it, sel_registerName("next")), c++) {
		printf("%*s child %s\n", depth * 2, "", [[k description] UTF8String]);
		fflush(stdout);
		perm(k);
	}
}

int main(int argc, char **argv)
{
	@autoreleasepool {
		void *h = dlopen("/System/Library/PrivateFrameworks/DesktopServicesPriv.framework/DesktopServicesPriv", RTLD_NOW);
		void (*open_)(void) = dlsym(h, "NodeContextOpen");
		if (open_) open_();
		NSArray *roots = ((id (*)(id, SEL))objc_msgSend)(objc_getClass("FINode"), sel_registerName("_allRootInstances"));
		printf("roots %lu\n", (unsigned long)[roots count]);
		for (id r in roots) {
			printf("ROOT %s class %s\n", [[r description] UTF8String], object_getClassName(r));
			fflush(stdout);
			if (argc > 1 && strcmp(argv[1], "kids") == 0) kids(r, 1);
		}
	}
	return 0;
}
