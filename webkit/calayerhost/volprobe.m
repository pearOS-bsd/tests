/* volprobe: the public volume APIs that FinderKit / DesktopServices use for the volume list; the output is diffed between a Mac and pearOS.  cc -fno-objc-arc -framework Foundation -framework CoreServices -framework DiskArbitration */
#import <Foundation/Foundation.h>
#import <CoreServices/CoreServices.h>
#import <DiskArbitration/DiskArbitration.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <stdio.h>

static void props(NSString *path)
{
	NSURL *u = [NSURL fileURLWithPath:path];
	printf("== URL %s\n", [path UTF8String]);
	NSArray *keys = @[ NSURLVolumeURLKey, NSURLVolumeNameKey, NSURLVolumeLocalizedNameKey, NSURLVolumeIdentifierKey, NSURLVolumeUUIDStringKey, NSURLVolumeIsLocalKey, NSURLVolumeIsRootFileSystemKey,
		NSURLVolumeIsBrowsableKey, NSURLVolumeIsInternalKey, NSURLVolumeIsEjectableKey, NSURLVolumeIsRemovableKey, NSURLVolumeSupportsPersistentIDsKey, NSURLVolumeSupportsVolumeSizesKey,
		NSURLVolumeIsReadOnlyKey, NSURLVolumeMountFromLocationKey, NSURLVolumeTypeNameKey, NSURLVolumeSubtypeKey, NSURLVolumeTotalCapacityKey, NSURLVolumeSupportsRootDirectoryDatesKey,
		NSURLVolumeSupportsHardLinksKey, NSURLVolumeSupportsCaseSensitiveNamesKey, NSURLFileResourceIdentifierKey, NSURLFileResourceTypeKey, NSURLIsVolumeKey, NSURLIsHiddenKey,
		NSURLParentDirectoryURLKey, NSURLCanonicalPathKey, NSURLIsPackageKey, NSURLFileSecurityKey, NSURLVolumeCreationDateKey, NSURLFileIdentifierKey ];
	for (NSString *k in keys) {
		id v = nil; NSError *e = nil;
		BOOL ok = [u getResourceValue:&v forKey:k error:&e];
		printf("  %-42s %s %s\n", [k UTF8String], ok ? "ok " : "ERR", v ? [[v description] UTF8String] : (e ? [[e description] UTF8String] : "(nil)"));
	}
}

int main(void)
{
	@autoreleasepool {
		struct statfs *fs; int n = getfsstat(NULL, 0, MNT_NOWAIT);
		fs = malloc(sizeof(*fs) * (n + 1)); n = getfsstat(fs, sizeof(*fs) * (n + 1), MNT_NOWAIT);
		printf("== getfsstat %d\n", n);
		for (int i = 0; i < n; i++) printf("  %s on %s type %s fsid %08x %08x flags %x owner %d\n", fs[i].f_mntfromname, fs[i].f_mntonname, fs[i].f_fstypename, fs[i].f_fsid.val[0], fs[i].f_fsid.val[1], fs[i].f_flags, fs[i].f_owner);
		printf("== mountedVolumeURLs\n");
		for (NSURL *u in [[NSFileManager defaultManager] mountedVolumeURLsIncludingResourceValuesForKeys:@[ NSURLVolumeNameKey, NSURLVolumeIsBrowsableKey ] options:0]) printf("  %s\n", [[u description] UTF8String]);
		printf("== mountedVolumeURLs skip hidden\n");
		for (NSURL *u in [[NSFileManager defaultManager] mountedVolumeURLsIncludingResourceValuesForKeys:nil options:NSVolumeEnumerationSkipHiddenVolumes]) printf("  %s\n", [[u description] UTF8String]);
		props(@"/"); props(@"/System/Volumes/Data"); props(@"/Users"); props(@"/Applications");
		printf("== FSGetVolumeInfo\n");
		for (FSVolumeRefNum i = 1; i < 8; i++) {
			HFSUniStr255 name; FSVolumeInfo info; FSRef root;
			OSStatus s = FSGetVolumeInfo(kFSInvalidVolumeRefNum, i, NULL, kFSVolInfoGettableInfo, &info, &name, &root);
			if (s != 0) { printf("  index %d: %d\n", (int)i, (int)s); continue; }
			NSString *nm = [NSString stringWithCharacters:name.unicode length:name.length];
			UInt8 pth[1024] = ""; FSRefMakePath(&root, pth, sizeof(pth));
			printf("  index %d: ok name '%s' vRef %d path %s signature %04x fsid %04x filesystemID %u flags %x totalBytes %llu\n", (int)i, [nm UTF8String], (int)info.driveNumber, (char *)pth, info.signature, info.filesystemID, info.filesystemID, (unsigned)info.flags, (unsigned long long)info.totalBytes);
		}
		{
			FSRef r; OSStatus s = FSPathMakeRef((const UInt8 *)"/", &r, NULL);
			FSCatalogInfo ci; s = s ?: FSGetCatalogInfo(&r, kFSCatInfoVolume | kFSCatInfoNodeID | kFSCatInfoParentDirID | kFSCatInfoNodeFlags, &ci, NULL, NULL, NULL);
			printf("== FSGetCatalogInfo / : %d vol %d nodeID %u parent %u flags %x\n", (int)s, (int)ci.volume, (unsigned)ci.nodeID, (unsigned)ci.parentDirID, ci.nodeFlags);
			CFStringRef did = NULL; (void)did;
		}
		printf("== DiskArbitration\n");
		DASessionRef ses = DASessionCreate(NULL);
		for (NSString *p in @[ @"/", @"/System/Volumes/Data" ]) {
			NSURL *u = [NSURL fileURLWithPath:p];
			DADiskRef d = DADiskCreateFromVolumePath(NULL, ses, (CFURLRef)u);
			printf("  %s: disk %s\n", [p UTF8String], d ? DADiskGetBSDName(d) : "(null)");
			if (d) {
				NSDictionary *desc = (NSDictionary *)DADiskCopyDescription(d);
				for (NSString *k in [[desc allKeys] sortedArrayUsingSelector:@selector(compare:)]) printf("    %-28s %s\n", [k UTF8String], [[[desc objectForKey:k] description] UTF8String]);
			}
		}
		printf("== LSSharedFileList volumes\n");
		/* (the list is not asked for: its daemon is not on pearOS) */
	}
	return 0;
}
