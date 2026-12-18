/* bsprobe: what the BoardServices (BSXPC) side of the window server's remote view events looks like, read by the Objective-C runtime on a Mac:
 * the protocols and classes with "RemoteViewEvent" in their names with their methods, and the class methods of BSServiceInterface / BSServiceConnectionListenerConfiguration.
 *   clang -fobjc-arc -framework Foundation bsprobe.m -o bsprobe && ./bsprobe */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static void methods(Class c, BOOL meta)
{
	unsigned n = 0;
	Method *m = class_copyMethodList(meta ? object_getClass(c) : c, &n);
	for (unsigned i = 0; i < n; i++) printf("    %c%s  %s\n", meta ? '+' : '-', sel_getName(method_getName(m[i])), method_getTypeEncoding(m[i]));
	free(m);
}

int main(void)
{
	@autoreleasepool {
		dlopen("/System/Library/PrivateFrameworks/BoardServices.framework/BoardServices", RTLD_NOW);
		dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW);
		dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_NOW);
		unsigned n = 0;
		Protocol *__unsafe_unretained *ps = objc_copyProtocolList(&n);
		for (unsigned i = 0; i < n; i++) {
			const char *name = protocol_getName(ps[i]);
			if (!strstr(name, "RemoteViewEvent")) continue;
			printf("PROTOCOL %s\n", name);
			for (int req = 1; req >= 0; req--) {
				unsigned k = 0;
				struct objc_method_description *d = protocol_copyMethodDescriptionList(ps[i], req, YES, &k);
				for (unsigned j = 0; j < k; j++) printf("    -%s  %s\n", sel_getName(d[j].name), d[j].types);
				free(d);
			}
		}
		free(ps);
		n = 0;
		Class *cs = objc_copyClassList(&n);
		for (unsigned i = 0; i < n; i++) {
			const char *name = class_getName(cs[i]);
			if (strstr(name, "RemoteViewEvent")) { printf("CLASS %s\n", name); methods(cs[i], NO); methods(cs[i], YES); }
		}
		free(cs);
		dlopen("/System/Library/PrivateFrameworks/WindowManagement.framework/WindowManagement", RTLD_NOW);
		{ unsigned k = 0; Class *all = objc_copyClassList(&k); for (unsigned i = 0; i < k; i++) { Class sup = class_getSuperclass(all[i]); const char *sn = sup ? class_getName(sup) : ""; if (!strcmp(sn, "BSServiceDomainSpecification") || !strcmp(sn, "BSServiceSpecification")) { printf("SUBCLASS %s of %s\n", class_getName(all[i]), sn); methods(all[i], YES); methods(all[i], NO); } } free(all); }
		for (NSString *cn in @[@"BSServiceDomainSpecification", @"BSServiceSpecification", @"BSServiceManager", @"BSServiceInterface", @"BSServiceConnectionListenerConfiguration", @"BSServiceDomain", @"BSServiceConnectionConfiguration", @"BKSHIDServices"]) {
			Class c = NSClassFromString(cn);
			printf("CLASS %s %p\n", cn.UTF8String, c);
			if (c) { methods(c, YES); methods(c, NO); }
		}
	}
	return 0;
}
