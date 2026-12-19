/* fileid FILE: the file-id routes of Darwin that NSFileWrapper's lazy read relies on (file reference URLs /.file/id=VOL.FILEID, fsgetpath(2)).
 * Plain C, declares what it uses; build: sh build-fileid.sh OUTDIR (clang + ld64.lld, no SDK).  Our code (BSD-2-Clause). */
typedef unsigned long size_t;
typedef long ssize_t;
int printf(const char *, ...);
int open(const char *, int, ...);
int close(int);
ssize_t read(int, void *, size_t);
int stat(const char *, void *);
int getattrlist(const char *, void *, void *, size_t, unsigned);
ssize_t fsgetpath(char *, size_t, void *fsid, unsigned long long objid);
int snprintf(char *, size_t, const char *, ...);
extern int *__error(void);
#define errno (*__error())

struct attrlist { unsigned short bitmapcount; unsigned short reserved; unsigned commonattr, volattr, dirattr, fileattr, forkattr; };

int main(int argc, char **argv)
{
	unsigned char st[256] = {0};
	struct attrlist al = { 5, 0, 0x4 | 0x20 | 0x02000000, 0, 0, 0, 0 };	/* ATTR_CMN_FSID | ATTR_CMN_OBJID | ATTR_CMN_FILEID */
	struct { unsigned len; int fsid[2]; unsigned objno, gen; unsigned long long fileid; } __attribute__((packed)) ab = {0};
	char buf[1024], p[128];
	int r, fd;
	long n;

	if (argc < 2) return 2;
	r = stat(argv[1], st);
	printf("stat %s: %d errno %d  st_dev %d st_ino %llu\n", argv[1], r, r ? errno : 0, *(int *)st, *(unsigned long long *)(st + 8));
	r = getattrlist(argv[1], &al, &ab, sizeof ab, 0);
	printf("getattrlist FSID,FILEID: %d errno %d  fsid %d,%d fileid %llu\n", r, r ? errno : 0, ab.fsid[0], ab.fsid[1], ab.fileid);
	n = fsgetpath(buf, sizeof buf, ab.fsid, ab.fileid);
	printf("fsgetpath(fsid, fileid): %ld errno %d  path %s\n", n, n < 0 ? errno : 0, n < 0 ? "-" : buf);
	printf("ATTR_CMN_OBJID: objno %u generation %u\n", ab.objno, ab.gen);
	n = fsgetpath(buf, sizeof buf, ab.fsid, ab.objno);
	printf("fsgetpath(fsid, objno): %ld errno %d  path %s\n", n, n < 0 ? errno : 0, n < 0 ? "-" : buf);
	snprintf(p, sizeof p, "/.file/id=%d.%llu", ab.fsid[0], ab.fileid);
	fd = open(p, 0);
	printf("open %s: %d errno %d\n", p, fd, fd < 0 ? errno : 0);
	if (fd >= 0) { n = read(fd, buf, sizeof buf); printf("  read %ld\n", n); close(fd); }
	snprintf(p, sizeof p, "/.file/id=%d.%llu", *(int *)st, *(unsigned long long *)(st + 8));
	fd = open(p, 0);
	printf("open %s (st_dev, st_ino): %d errno %d\n", p, fd, fd < 0 ? errno : 0);
	if (fd >= 0) { n = read(fd, buf, sizeof buf); printf("  read %ld\n", n); close(fd); }
	return 0;
}
