/* bsdomains: what BoardServices' BSServiceManager knows, read on a Mac with the Objective-C runtime: the domains of a plain process, the ivars of the manager, and whether
 * a domain named on the command line is there.  Also the methods of the manager's categories (class_copyMethodList of the class and of every class that has "BSServiceManager" in
 * its name).   clang -fobjc-arc -framework Foundation bsdomains.m -o bsdomains && ./bsdomains [DOMAIN...] */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static void dump(Class c)
{
	unsigned n = 0;
	Method *m = class_copyMethodList(c, &n);
	for (unsigned i = 0; i < n; i++) printf("  -%s  %s\n", sel_getName(method_getName(m[i])), method_getTypeEncoding(m[i]));
	free(m);
	m = class_copyMethodList(object_getClass(c), &n);
	for (unsigned i = 0; i < n; i++) printf("  +%s  %s\n", sel_getName(method_getName(m[i])), method_getTypeEncoding(m[i]));
	free(m);
	Ivar *iv = class_copyIvarList(c, &n);
	for (unsigned i = 0; i < n; i++) printf("  ivar %s %s\n", ivar_getName(iv[i]), ivar_getTypeEncoding(iv[i]));
	free(iv);
}

int main(int argc, char **argv)
{
	@autoreleasepool {
		dlopen("/System/Library/PrivateFrameworks/BoardServices.framework/BoardServices", RTLD_NOW);
		dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_NOW);
		dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW);
		Class mc = NSClassFromString(@"BSServiceManager");
		printf("BSServiceManager %p\n", mc);
		dump(mc);
		unsigned n = 0;
		Class *cs = objc_copyClassList(&n);
		for (unsigned i = 0; i < n; i++) {
			const char *nm = class_getName(cs[i]);
			if (strstr(nm, "BSServiceDomain") || strstr(nm, "BSServiceManager")) { if (cs[i] != mc) { printf("CLASS %s\n", nm); dump(cs[i]); } }
		}
		free(cs);
		id mgr = [mc performSelector:NSSelectorFromString(@"sharedInstance")];
		printf("manager %s\n", [[mgr description] UTF8String]);
		for (NSString *k in @[@"bootstrapDomains", @"dynamicDomains", @"viewServiceDomains"]) {
			@try { printf("%s = %s\n", k.UTF8String, [[[mgr valueForKey:k] description] UTF8String]); } @catch (id e) { printf("%s: %s\n", k.UTF8String, [[e description] UTF8String]); }
		}
		for (int i = 1; i < argc; i++) {
			id d = [mgr performSelector:NSSelectorFromString(@"domainForIdentifier:") withObject:@(argv[i])];
			printf("domainForIdentifier %s -> %s\n", argv[i], [[d description] UTF8String]);
			d = [mgr performSelector:NSSelectorFromString(@"domainForMachName:") withObject:@(argv[i])];
			printf("domainForMachName %s -> %s\n", argv[i], [[d description] UTF8String]);
		}
	}
	return 0;
}
