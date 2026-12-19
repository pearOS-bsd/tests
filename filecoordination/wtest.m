/* wtest FILE: every way Foundation reads a file's contents (NSFileWrapper lazy / immediate, NSData with its options, NSFileHandle, read(2), mmap(2)),
 * to see which one gives 0 bytes on pearOS (NSDocument's default read goes through a lazy NSFileWrapper).  clang -fobjc-arc -framework Foundation.
 * Our code (BSD-2-Clause). */
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

static void P(const char *what, long n, NSError *e) { printf("%-44s %ld%s%s\n", what, n, e ? "  error " : "", e ? e.description.UTF8String : ""); fflush(stdout); }

static void
run(NSURL *u)
{
	NSError *e = nil;
	NSFileWrapperReadingOptions o[] = { 0, NSFileWrapperReadingWithoutMapping, NSFileWrapperReadingImmediate };
	const char *on[] = { "NSFileWrapper options 0", "NSFileWrapper WithoutMapping", "NSFileWrapper Immediate" };
	for (int i = 0; i < 3; i++) {
		NSFileWrapper *w = [[NSFileWrapper alloc] initWithURL:u options:o[i] error:&e];
		P(on[i], (long)w.regularFileContents.length, e); e = nil;
	}
	NSDataReadingOptions d[] = { 0, NSDataReadingMappedIfSafe, NSDataReadingUncached, NSDataReadingMappedAlways };
	const char *dn[] = { "NSData options 0", "NSData MappedIfSafe", "NSData Uncached", "NSData MappedAlways" };
	for (int i = 0; i < 4; i++) { NSData *x = [NSData dataWithContentsOfURL:u options:d[i] error:&e]; P(dn[i], x ? (long)x.length : -1, e); e = nil; }
	P("NSFileManager contentsAtPath", (long)[[NSFileManager defaultManager] contentsAtPath:u.path].length, nil);
	NSFileHandle *h = [NSFileHandle fileHandleForReadingFromURL:u error:&e]; P("NSFileHandle readDataToEndOfFile", h ? (long)[h readDataToEndOfFile].length : -1, e); e = nil;
	int fd = open(u.fileSystemRepresentation, O_RDONLY); struct stat st; fstat(fd, &st); char buf[4096]; long n = read(fd, buf, sizeof buf);
	P("fstat st_size", (long)st.st_size, nil); P("read(2)", n, nil);
	void *m = mmap(NULL, st.st_size ? st.st_size : 1, PROT_READ, MAP_PRIVATE, fd, 0); P("mmap(2) (0 = failed)", m == MAP_FAILED ? 0 : st.st_size, nil);
	close(fd);
}

int main(int argc, char **argv)
{
	@autoreleasepool {
		NSURL *u = [NSURL fileURLWithPath:@(argv[1])];
		printf("-- main thread\n"); run(u);
		printf("-- other thread\n");
		dispatch_semaphore_t s = dispatch_semaphore_create(0);
		dispatch_async(dispatch_get_global_queue(0, 0), ^{ @autoreleasepool { run(u); } dispatch_semaphore_signal(s); });
		dispatch_semaphore_wait(s, DISPATCH_TIME_FOREVER);
		printf("-- inside a coordinated read\n");
		[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateReadingItemAtURL:u options:0 error:NULL byAccessor:^(NSURL *x) { run(x); }];
	}
	return 0;
}
