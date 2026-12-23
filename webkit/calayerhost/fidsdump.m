#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
int main(int argc, char **argv)
{
	@autoreleasepool {
		dlopen("/System/Library/PrivateFrameworks/DesktopServicesPriv.framework/DesktopServicesPriv", RTLD_NOW);
		dlopen("/System/Library/PrivateFrameworks/FinderKit.framework/FinderKit", RTLD_NOW);
		const char *pat = argc > 1 ? argv[1] : "FIDSNode";
		unsigned n;
		Class *cl = objc_copyClassList(&n);
		for (unsigned i = 0; i < n; i++) {
			if (!strstr(class_getName(cl[i]), pat)) continue;
			printf("CLASS %s (%s)\n", class_getName(cl[i]), class_getImageName(cl[i]));
			for (int meta = 0; meta < 2; meta++) {
				Class c = meta ? object_getClass(cl[i]) : cl[i];
				unsigned m; Method *ml = class_copyMethodList(c, &m);
				for (unsigned j = 0; j < m; j++) printf("  %c %s\n", meta ? '+' : '-', sel_getName(method_getName(ml[j])));
				free(ml);
			}
		}
	}
	return 0;
}
