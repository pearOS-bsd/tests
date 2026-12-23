/* dadump: the DiskArbitration descriptions of the boot and data volumes and of every BSD name given (run on the Mac and on pearOS) */
#include <stdio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <DiskArbitration/DiskArbitration.h>

static void show(const char *what, DADiskRef d)
{
	printf("=== %s: %s\n", what, d ? "disk" : "NULL");
	if (!d) return;
	CFDictionaryRef desc = DADiskCopyDescription(d);
	if (desc) { CFShow(desc); CFRelease(desc); } else printf("no description\n");
	fflush(stdout);
}

int main(int argc, char **argv)
{
	DASessionRef s = DASessionCreate(NULL);
	const char *paths[] = { "/", "/System/Volumes/Data", "/Users", NULL };
	for (int i = 0; paths[i]; i++) {
		CFURLRef u = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)paths[i], strlen(paths[i]), true);
		DADiskRef d = DADiskCreateFromVolumePath(NULL, s, u);
		show(paths[i], d);
	}
	for (int i = 1; i < argc; i++) { DADiskRef d = DADiskCreateFromBSDName(NULL, s, argv[i]); show(argv[i], d); }
	return 0;
}
