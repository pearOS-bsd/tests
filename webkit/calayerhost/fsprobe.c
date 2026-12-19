/* fsprobe: the volumes as a program sees them: getfsstat (f_fsid, f_type, flags, names) and st_dev / getattrlist devid of paths (run on the Mac and on pearOS) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/mount.h>
#include <sys/attr.h>
#include <unistd.h>

static void path(const char *p)
{
	struct stat st; struct statfs sf;
	if (stat(p, &st) != 0) { printf("PATH %s: stat failed\n", p); return; }
	printf("PATH %-22s st_dev 0x%08x ino %llu", p, (unsigned)st.st_dev, (unsigned long long)st.st_ino);
	if (statfs(p, &sf) == 0) printf(" | statfs fsid %08x %08x type %s on %s", (unsigned)sf.f_fsid.val[0], (unsigned)sf.f_fsid.val[1], sf.f_fstypename, sf.f_mntonname);
	struct attrlist al; memset(&al, 0, sizeof(al)); al.bitmapcount = ATTR_BIT_MAP_COUNT; al.commonattr = ATTR_CMN_DEVID | ATTR_CMN_FSID | ATTR_CMN_FILEID;
	struct { uint32_t len; dev_t dev; fsid_t fsid; uint64_t fid; } __attribute__((packed)) buf;
	if (getattrlist(p, &al, &buf, sizeof(buf), 0) == 0) printf(" | attr devid 0x%08x fsid %08x %08x fileid %llu", (unsigned)buf.dev, (unsigned)buf.fsid.val[0], (unsigned)buf.fsid.val[1], (unsigned long long)buf.fid);
	else perror(" getattrlist");
	printf("\n");
}

int main(void)
{
	int n = getfsstat(NULL, 0, MNT_NOWAIT);
	struct statfs *f = calloc(n + 8, sizeof(*f));
	n = getfsstat(f, (n + 8) * sizeof(*f), MNT_NOWAIT);
	printf("getfsstat %d\n", n);
	for (int i = 0; i < n; i++)
		printf("FS %-30s %-8s from %-30s fsid %08x %08x flags 0x%x owner %u bsize %u blocks %llu\n", f[i].f_mntonname, f[i].f_fstypename, f[i].f_mntfromname, (unsigned)f[i].f_fsid.val[0], (unsigned)f[i].f_fsid.val[1], f[i].f_flags, f[i].f_owner, f[i].f_bsize, (unsigned long long)f[i].f_blocks);
	const char *home = getenv("HOME");
	path("/"); path("/Users"); path("/System"); path("/tmp"); path("/private/tmp"); path("/var"); path("/System/Volumes/Data"); path("/Applications");
	if (home) { path(home); char d[512]; snprintf(d, sizeof(d), "%s/Documents", home); path(d); snprintf(d, sizeof(d), "%s/Desktop", home); path(d); }
	return 0;
}
