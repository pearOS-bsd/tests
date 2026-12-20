/* fidsprobe: the public entry points the open panel's FinderKit uses for the volume node: +[FINode fiNodeFromURL:], then the node's description, class, validity, permissions.
 * Same program on a Mac and on pearOS, outputs diffed.  fidsprobe [url or path ...]   (default: / /tmp and the file-id URL of "/")
 * Build on a Mac: clang -fobjc-arc -o fidsprobe fidsprobe.m -framework Foundation */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <sys/stat.h>
extern void *os_log_set_hook(uint8_t level, void (^hook)(uint8_t type, void *msg));
extern char *os_log_copy_message_string(void *msg);

static void probe(NSURL *u)
{
	printf("URL %s\n", [[u absoluteString] UTF8String]);
	fflush(stdout);
	id n = ((id (*)(id, SEL, id))objc_msgSend)(objc_getClass("FINode"), sel_registerName("fiNodeFromURL:"), u);
	printf("  node %s\n", n ? [[n description] UTF8String] : "(nil)");
	if (!n) return;
	printf("  class %s\n", object_getClassName(n));
	SEL sels[] = { sel_registerName("fileURL"), sel_registerName("shortDescription"), sel_registerName("sanitizedName") };
	for (int i = 0; i < 3; i++)
		if ([n respondsToSelector:sels[i]]) {
			id r = ((id (*)(id, SEL))objc_msgSend)(n, sels[i]);
			printf("  %s = %s\n", sel_getName(sels[i]), r ? [[r description] UTF8String] : "(nil)");
		}
	printf("  isValid %d\n", ((BOOL (*)(id, SEL))objc_msgSend)(n, sel_registerName("isValid")));
	fflush(stdout);
	unsigned int perm = 0xdeadbeef;
	NSError *err = nil;
	BOOL ok = ((BOOL (*)(id, SEL, unsigned int *, NSError **))objc_msgSend)(n, sel_registerName("nodePermissions:error:"), &perm, &err);
	printf("  nodePermissions ok %d perm %#x err %s\n", ok, perm, err ? [[err description] UTF8String] : "-");
	fflush(stdout);
}

int main(int argc, char **argv)
{
	@autoreleasepool {
		dlopen("/System/Library/PrivateFrameworks/DesktopServicesPriv.framework/DesktopServicesPriv", RTLD_NOW);
		os_log_set_hook(0, ^(uint8_t t, void *m) { char *x = os_log_copy_message_string(m); if (x) { printf("oslog[%u]: %s\n", t, x); fflush(stdout); free(x); } });	/* the process's own os_log lines (pearOS has no logd) */
		void *h = dlopen("/System/Library/PrivateFrameworks/DesktopServicesPriv.framework/DesktopServicesPriv", RTLD_NOW);
		void (*open_)(void) = dlsym(h, "NodeContextOpen");
		printf("NodeContextOpen %p\n", open_);
		if (open_ && !getenv("NO_OPEN")) open_();
		struct stat sb;
		stat("/", &sb);
		printf("stat / ino %llu dev %d\n", (unsigned long long)sb.st_ino, (int)sb.st_dev);
		if (argc > 1) {
			for (int i = 1; i < argc; i++)
				probe(argv[i][0] == '/' ? [NSURL fileURLWithPath:@(argv[i])] : [NSURL URLWithString:@(argv[i])]);
		} else {
			probe([NSURL fileURLWithPath:@"/"]);
			probe([NSURL fileURLWithPath:@"/tmp"]);
			NSURL *root = [NSURL fileURLWithPath:@"/"];
			id rid = nil;
			[root getResourceValue:&rid forKey:NSURLFileResourceIdentifierKey error:NULL];
			NSURL *ref = [root fileReferenceURL];
			printf("fileReferenceURL %s\n", ref ? [[ref absoluteString] UTF8String] : "(nil)");
			if (ref) probe(ref);
		}
	}
	return 0;
}
