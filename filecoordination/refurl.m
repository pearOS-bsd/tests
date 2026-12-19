/* refurl FILE: file reference URLs (NSURL fileReferenceURL, /.file/id=...) and what they resolve to; NSFileWrapper's lazy read depends on them.
 * clang -fobjc-arc -framework Foundation.  Our code (BSD-2-Clause). */
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

int main(int argc, char **argv)
{
	@autoreleasepool {
		NSURL *u = [NSURL fileURLWithPath:@(argv[1])];
		struct stat st; stat(argv[1], &st);
		printf("stat: dev %d ino %llu\n", (int)st.st_dev, (unsigned long long)st.st_ino);
		NSURL *ref = [u fileReferenceURL];
		printf("fileReferenceURL: %s\n", ref ? ref.absoluteString.UTF8String : "nil");
		printf("  isFileReferenceURL %d, filePathURL %s\n", ref.isFileReferenceURL, ref.filePathURL.path.UTF8String ?: "nil");
		if (ref) { int fd = open(ref.path.UTF8String, O_RDONLY); printf("  open(ref.path %s) = %d errno %d\n", ref.path.UTF8String, fd, fd < 0 ? errno : 0); if (fd >= 0) close(fd); }
		NSNumber *fid = nil; [u getResourceValue:&fid forKey:NSURLFileResourceIdentifierKey error:NULL];
		NSNumber *vid = nil; [u getResourceValue:&vid forKey:NSURLVolumeIdentifierKey error:NULL];
		printf("NSURLFileResourceIdentifierKey %s, NSURLVolumeIdentifierKey %s\n", fid.description.UTF8String ?: "nil", vid.description.UTF8String ?: "nil");
		NSError *e = nil;
		NSURL *rr = [ref URLByResolvingSymlinksInPath];
		printf("resolved %s\n", rr.path.UTF8String ?: "nil");
		NSData *d = [NSData dataWithContentsOfURL:ref options:0 error:&e];
		printf("NSData through the reference URL: %ld%s%s\n", d ? (long)d.length : -1L, e ? " error " : "", e ? e.description.UTF8String : "");
		NSFileWrapper *w = [[NSFileWrapper alloc] initWithURL:u options:0 error:&e];
		printf("lazy NSFileWrapper: regular %d contents %ld\n", w.isRegularFile, (long)w.regularFileContents.length);
	}
	return 0;
}
