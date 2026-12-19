/* bfc: +[NSBundle bundleForClass:] and class_getImageName of cache classes (run on the Mac and on pearOS) */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>

int main(void)
{
	@autoreleasepool {
		dlopen("/System/Library/PrivateFrameworks/FinderKit.framework/FinderKit", RTLD_NOW);
		dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_NOW);
		const char *names[] = { "FI_TViewController", "NSViewController", "NSString", "FI_TTagEditorViewController", NULL };
		for (int i = 0; names[i]; i++) {
			Class c = objc_getClass(names[i]);
			const char *img = c ? class_getImageName(c) : NULL;
			NSBundle *b = c ? [NSBundle bundleForClass:c] : nil;
			printf("%s: class %p image %s bundle %s\n", names[i], (void *)c, img ? img : "(null)", b ? [[b description] UTF8String] : "(nil)");
		}
		printf("main bundle %s\n", [[[NSBundle mainBundle] description] UTF8String]);
		Dl_info d;
		if (dladdr((void *)objc_getClass("FI_TViewController"), &d)) printf("dladdr of the class object: %s\n", d.dli_fname);
		void *h = dlopen("/System/Library/PrivateFrameworks/FinderKit.framework/FinderKit", RTLD_NOW);
		printf("dlopen FinderKit %p\n", h);
		void *s = dlsym(h, "FinderKitVersionString");
		if (s && dladdr(s, &d)) printf("dladdr FinderKitVersionString: %s\n", d.dli_fname);
	}
	return 0;
}
