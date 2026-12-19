/* attrprobe PATH...: for each path, getattrlist with every single common / volume / dir / file attribute bit alone: the result, errno and the length of the data (run on the Mac and on pearOS, compare) */
#include <stdio.h>
#include <string.h>
#include <errno.h>
#include <stdint.h>
#include <sys/attr.h>
#include <unistd.h>

static void group(const char *path, const char *gname, int g)
{
	for (int b = 0; b < 32; b++) {
		struct attrlist al;
		char buf[4096];
		memset(&al, 0, sizeof(al));
		al.bitmapcount = ATTR_BIT_MAP_COUNT;
		uint32_t bit = 1u << b;
		if (g == 0) al.commonattr = bit; else if (g == 1) al.volattr = bit | ATTR_VOL_INFO; else if (g == 2) al.dirattr = bit; else al.fileattr = bit;
		if (g == 1 && bit == ATTR_VOL_INFO) continue;
		memset(buf, 0, sizeof(buf));
		errno = 0;
		int r = getattrlist(path, &al, buf, sizeof(buf), 0);
		uint32_t len = r == 0 ? *(uint32_t *)buf : 0;
		if (r != 0 && errno == EINVAL) continue;		/* not a valid bit on this system: same on both */
		printf("%s %s bit 0x%08x: %s errno %d len %u", path, gname, bit, r == 0 ? "ok" : "FAIL", r == 0 ? 0 : errno, len);
		if (r == 0 && len > 4 && len <= 4 + 16) { printf(" data"); for (uint32_t i = 4; i < len; i++) printf(" %02x", (unsigned char)buf[i]); }
		printf("\n");
	}
}

int main(int argc, char **argv)
{
	for (int i = 1; i < argc; i++) {
		group(argv[i], "common", 0);
		group(argv[i], "vol", 1);
		group(argv[i], "dir", 2);
		group(argv[i], "file", 3);
	}
	return 0;
}
