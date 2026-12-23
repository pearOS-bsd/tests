/* symaddr ADDR...: the name dladdr gives for addresses of the dyld cache (same addresses in every process of pearOS) */
#include <stdio.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <CoreFoundation/CoreFoundation.h>

int main(int argc, char **argv)
{
	dlopen("/System/Library/PrivateFrameworks/DesktopServicesPriv.framework/DesktopServicesPriv", RTLD_NOW);
	dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_NOW);
	for (int i = 1; i < argc; i++) {
		void *a = (void *)strtoull(argv[i], NULL, 16);
		Dl_info d;
		if (dladdr(a, &d)) printf("%s %s + %ld  (%s)\n", argv[i], d.dli_sname ? d.dli_sname : "?", d.dli_sname ? (long)((char *)a - (char *)d.dli_saddr) : 0, d.dli_fname);
		else printf("%s ?\n", argv[i]);
	}
	return 0;
}
