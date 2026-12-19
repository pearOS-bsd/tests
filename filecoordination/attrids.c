/* attrids FILE: every getattrlist attribute that carries a file id, asked alone and with the options Foundation uses, printed as hex (diff Mac against pearOS).
 * Plain C, build with build-fileid.sh (the same script, ATTRIDS=1).  Our code (BSD-2-Clause). */
typedef unsigned long size_t;
int printf(const char *, ...);
int getattrlist(const char *, void *, void *, size_t, unsigned);
extern int *__error(void);
#define errno (*__error())
struct attrlist { unsigned short bitmapcount; unsigned short reserved; unsigned commonattr, volattr, dirattr, fileattr, forkattr; };

int main(int argc, char **argv)
{
	static const struct { const char *name; unsigned cmn; } A[] = {
		{ "FSID", 0x4 }, { "OBJID", 0x20 }, { "OBJPERMANENTID", 0x40 }, { "PAROBJID", 0x80 }, { "FILEID", 0x02000000 }, { "PARENTID", 0x04000000 },
		{ "DEVID", 0x2 }, { "FSID+OBJPERMANENTID", 0x4 | 0x40 }, { "FSID+FILEID", 0x4 | 0x02000000 },
	};
	static const unsigned O[] = { 0, 0x20, 0x21 };	/* FSOPT_ATTR_CMN_EXTENDED = 0x20, + NOFOLLOW */
	for (unsigned o = 0; o < 3; o++)
		for (unsigned i = 0; i < sizeof A / sizeof A[0]; i++) {
			struct attrlist al = { 5, 0, A[i].cmn, 0, 0, 0, 0 };
			unsigned char b[128] = {0};
			int r = getattrlist(argv[1], &al, b, sizeof b, O[o]);
			printf("%-22s opts %02x -> %d errno %d len %u:", A[i].name, O[o], r, r ? errno : 0, r ? 0 : *(unsigned *)b);
			if (r == 0) for (unsigned k = 4; k < *(unsigned *)b && k < 40; k++) printf(" %02x", b[k]);
			printf("\n");
		}
	return 0;
}
