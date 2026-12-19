/* attrdump: the getattrlist calls Foundation's mountedVolumeURLs makes (masks recorded with dtrace on pearOS), printed as hex: diff Mac against pearOS */
#include <stdio.h>
#include <string.h>
#include <errno.h>
#include <sys/attr.h>
#include <unistd.h>
static struct { const char *p; unsigned cmn, vol, opts; } T[] = {
	{ "/", 0, 0x20000, 0 }, { "/System/Volumes/Data", 0, 0xc0020000, 0x20 }, { "/System/Volumes/Data", 0, 0xc0000000, 0x20 }, { "/System/Volumes/Data", 0, 0x80040000, 0x20 },
	{ "/System/Volumes", 0, 0xc0020000, 0x20 }, { "/System/Volumes", 0, 0x80040000, 0x20 }, { "/System/Volumes/Data", 0x601aa, 0x80034036, 0x25 }, { "/System/Volumes/Data", 0x2000000, 0, 0x21 },
	{ "/", 0, 0x80002000, 0x20 }, { "/", 0x200, 0, 0x21 }, { "/", 0x80000004, 0x8078d001, 0x201 }, { "/System/Volumes/Data", 0, 0x80000614, 0x20 }, { "/System", 0x2b, 0, 1 },
	{ "/", 0, 0x80060000, 0 }, { "/", 0x6, 0, 0 }, { "/", 0x80000004, 0x40000000, 0x20 }, { "/", 0, 0xc0020000, 0x20 },
};
int main(void)
{
	for (unsigned i = 0; i < sizeof(T) / sizeof(T[0]); i++) {
		struct attrlist al; unsigned char buf[2048];
		memset(&al, 0, sizeof(al)); al.bitmapcount = ATTR_BIT_MAP_COUNT; al.commonattr = T[i].cmn; al.volattr = T[i].vol;
		memset(buf, 0xAA, sizeof(buf));
		int r = getattrlist(T[i].p, &al, buf, sizeof(buf), T[i].opts);
		unsigned len = *(unsigned *)buf;
		printf("%s cmn %x vol %x opts %x -> %d errno %d len %u:", T[i].p, T[i].cmn, T[i].vol, T[i].opts, r, r ? errno : 0, r ? 0 : len);
		if (r == 0) for (unsigned k = 4; k < len && k < 200; k++) printf(" %02x", buf[k]);
		printf("\n");
	}
	return 0;
}
