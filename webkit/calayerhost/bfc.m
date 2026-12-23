/* bfc: +[NSBundle bundleForClass:] and class_getImageName of cache classes (run on the Mac and on pearOS) */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>

int main(void)
{
	@autoreleasepool {
		dlopen("/System/Library/PrivateFrameworks/FinderKit.framework/FinderKit", RTLD_NOW);
		dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_NOW);
		const char *names[] = { "FI_TViewController", "NSViewController", "NSString", "FI_TTagEditorController", "FITagEditorView", NULL };
		for (int i = 0; names[i]; i++) {
			Class c = objc_getClass(names[i]);
			const char *img = c ? class_getImageName(c) : NULL;
			NSBundle *b = c ? [NSBundle bundleForClass:c] : nil;
			printf("%s: class %p image %s bundle %s\n", names[i], (void *)c, img ? img : "(null)", b ? [[b description] UTF8String] : "(nil)");
		}
		printf("main bundle %s\n", [[[NSBundle mainBundle] description] UTF8String]);
		{
			Class fc = objc_getClass("FI_TTagEditorController");
			id o = [[fc alloc] init];
			SEL nb = sel_registerName("nibBundle");
			printf("FI_TViewController responds to nibBundle %d, IMP %p, NSViewController's %p\n", (int)[o respondsToSelector:nb], (void *)class_getMethodImplementation(fc, nb), (void *)class_getMethodImplementation(objc_getClass("NSViewController"), nb));
			id r = [o performSelector:nb];
			printf("nibName %s\n", [[o performSelector:sel_registerName("nibName")] UTF8String]); printf("nibBundle -> %s\n", r ? [[r description] UTF8String] : "(nil)");
		}
		const char *ids[] ={ "com.apple.FinderKit", "com.apple.AppKit", "com.apple.Foundation", "com.apple.finder", NULL };
		for (int i = 0; ids[i]; i++) {
			NSBundle *b = [NSBundle bundleWithIdentifier:[NSString stringWithUTF8String:ids[i]]];
			printf("bundleWithIdentifier %s: %s\n", ids[i], b ? [[b description] UTF8String] : "(nil)");
		}
		NSBundle *fk = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/FinderKit.framework"];
		printf("FinderKit by path: %s, nib path %s\n", fk ? [[fk description] UTF8String] : "(nil)", [[fk pathForResource:@"TagEditorView" ofType:@"nib"] UTF8String] ?: "(nil)");
		Dl_info d;
		if (dladdr((void *)objc_getClass("FI_TViewController"), &d)) printf("dladdr of the class object: %s\n", d.dli_fname);
		void *h = dlopen("/System/Library/PrivateFrameworks/FinderKit.framework/FinderKit", RTLD_NOW);
		printf("dlopen FinderKit %p\n", h);
		void *s = dlsym(h, "FinderKitVersionString");
		if (s && dladdr(s, &d)) printf("dladdr FinderKitVersionString: %s\n", d.dli_fname);
	}
	return 0;
}
