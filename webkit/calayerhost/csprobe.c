/* csprobe: what csops and SecTask answer for an unsigned program (run on the Mac and on pearOS) */
#include <stdio.h>
#include <stdint.h>
#include <errno.h>
#include <string.h>
#include <unistd.h>
#include <sys/types.h>
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
extern int csops(pid_t pid, unsigned int ops, void *useraddr, size_t usersize);
extern CFTypeRef SecTaskCopyValueForEntitlement(SecTaskRef task, CFStringRef entitlement, CFErrorRef *error);
extern CFDictionaryRef SecTaskCopyValuesForEntitlements(SecTaskRef task, CFArrayRef entitlements, CFErrorRef *error);

int main(void)
{
	unsigned char buf[256];
	uint32_t st = 0xdead;
	int r;
	errno = 0; r = csops(getpid(), 0, &st, sizeof(st));
	printf("csops STATUS r=%d errno=%d flags=0x%x\n", r, errno, st);
	for (int op = 7; op <= 16; op += 9) {
		memset(buf, 0xaa, sizeof(buf));
		errno = 0; r = csops(getpid(), op, buf, 8);
		printf("csops op %d size 8: r=%d errno=%d bytes %02x%02x%02x%02x %02x%02x%02x%02x\n", op, r, errno, buf[0], buf[1], buf[2], buf[3], buf[4], buf[5], buf[6], buf[7]);
		memset(buf, 0xaa, sizeof(buf));
		errno = 0; r = csops(getpid(), op, buf, sizeof(buf));
		printf("csops op %d size 256: r=%d errno=%d bytes %02x%02x%02x%02x %02x%02x%02x%02x\n", op, r, errno, buf[0], buf[1], buf[2], buf[3], buf[4], buf[5], buf[6], buf[7]);
	}
	SecTaskRef t = SecTaskCreateFromSelf(NULL);
	printf("SecTask %p\n", t);
	CFErrorRef err = NULL;
	CFTypeRef v = SecTaskCopyValueForEntitlement(t, CFSTR("com.apple.security.files.user-selected.read-only"), &err);
	printf("SecTaskCopyValueForEntitlement v=%p err=%p\n", v, err);
	if (err) { CFShow(err); CFRelease(err); err = NULL; }
	CFArrayRef keys = CFArrayCreate(NULL, (const void *[]){ CFSTR("com.apple.security.app-sandbox") }, 1, &kCFTypeArrayCallBacks);
	CFDictionaryRef d = SecTaskCopyValuesForEntitlements(t, keys, &err);
	printf("SecTaskCopyValuesForEntitlements d=%p err=%p\n", d, err);
	if (err) CFShow(err);
	if (d) CFShow(d);
	return 0;
}
