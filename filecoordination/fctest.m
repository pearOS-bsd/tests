/* fctest: NSFileCoordinator against com.apple.FileCoordination (the real filecoordinationd on a Mac, or ours on pearOS).
 *   fctest [DIR]            runs the checks, prints "ok NAME" / "FAIL NAME ..." lines, exit status = number of failures
 *   fctest child DIR FILE   (internal) writes DIR/FILE under a coordinated write and exits: a second process
 *   fctest hold DIR FILE    (internal) takes a coordinated write of DIR/FILE, makes DIR/held, keeps it 2 s
 *   fctest publish DIR FILE (internal) publishes a file NSProgress for DIR/FILE for 3 s
 *   fctest dataless FILE    a coordinated read of FILE (a dataless one: the kernel asks filecoordinationd), prints what the accessor and read(2) got
 * Build (Mac: clang -fobjc-arc -framework Foundation -o fctest fctest.m; pearOS: tests/filecoordination/build.sh).
 * Our code (BSD-2-Clause). */
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <unistd.h>

static int failures;
#define CHECK(name, cond, ...) do { if (cond) printf("ok %s\n", name); else { failures++; printf("FAIL %s ", name); printf("" __VA_ARGS__); printf("\n"); } fflush(stdout); } while (0)

@interface Presenter : NSObject <NSFilePresenter>
@property (copy) NSURL *url;
@property (strong) NSOperationQueue *queue;
@property (strong) NSMutableArray *events;
@property (strong) dispatch_semaphore_t sem;
@end
@implementation Presenter
- (instancetype)initWithURL:(NSURL *)u
{
	if ((self = [super init])) {
		_url = u; _queue = [NSOperationQueue new]; _queue.maxConcurrentOperationCount = 1; _events = [NSMutableArray new];
		_sem = dispatch_semaphore_create(0);
	}
	return self;
}
- (NSURL *)presentedItemURL { return _url; }
- (NSOperationQueue *)presentedItemOperationQueue { return _queue; }
- (void)note:(NSString *)s { @synchronized (self) { [_events addObject:s]; } dispatch_semaphore_signal(_sem); }
- (NSArray *)snapshot { @synchronized (self) { return [_events copy]; } }
- (void)presentedItemDidChange { [self note:@"didChange"]; }
- (void)presentedSubitemDidChangeAtURL:(NSURL *)url { [self note:[@"subChange " stringByAppendingString:url.lastPathComponent]]; }
- (void)presentedSubitemDidAppearAtURL:(NSURL *)url { [self note:[@"subAppear " stringByAppendingString:url.lastPathComponent]]; }
- (void)presentedItemDidMoveToURL:(NSURL *)url { [self note:[@"didMove " stringByAppendingString:url.lastPathComponent]]; }
- (void)presentedSubitemAtURL:(NSURL *)old didMoveToURL:(NSURL *)url { [self note:[@"subMove " stringByAppendingString:url.lastPathComponent]]; }
- (void)accommodatePresentedItemDeletionWithCompletionHandler:(void (^)(NSError *))h { [self note:@"accommodateDeletion"]; h(nil); }
- (void)accommodatePresentedSubitemDeletionAtURL:(NSURL *)url completionHandler:(void (^)(NSError *))h { [self note:[@"accommodateSubDeletion " stringByAppendingString:url.lastPathComponent]]; h(nil); }
- (void)relinquishPresentedItemToReader:(void (^)(void (^)(void)))r { [self note:@"relinquishToReader"]; r(^{ [self note:@"reacquireFromReader"]; }); }
- (void)relinquishPresentedItemToWriter:(void (^)(void (^)(void)))w { [self note:@"relinquishToWriter"]; w(^{ [self note:@"reacquireFromWriter"]; }); }
- (void)savePresentedItemChangesWithCompletionHandler:(void (^)(NSError *))h { [self note:@"save"]; h(nil); }
- (BOOL)waitFor:(NSString *)prefix seconds:(int)s
{
	NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s];
	while ([end timeIntervalSinceNow] > 0) {
		for (NSString *e in [self snapshot]) if ([e hasPrefix:prefix]) return YES;
		dispatch_semaphore_wait(_sem, dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC));
	}
	return NO;
}
@end

static NSString *
joined(Presenter *p)
{
	return [[p snapshot] componentsJoinedByString:@", "];
}

int main(int argc, char **argv)
{
	@autoreleasepool {
		setvbuf(stdout, NULL, _IOLBF, 0);
		if (argc >= 4 && !strcmp(argv[1], "child")) {
			NSURL *f = [[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[2]] isDirectory:YES] URLByAppendingPathComponent:[NSString stringWithUTF8String:argv[3]]];
			NSError *e = nil;
			__block BOOL did = NO;

			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:f options:0 error:&e byAccessor:^(NSURL *u) {
				did = [@"from the child process\n" writeToURL:u atomically:NO encoding:NSUTF8StringEncoding error:NULL];
			}];
			return e || !did ? 1 : 0;
		}
		if (argc >= 4 && !strcmp(argv[1], "hold")) {
			NSString *d = [NSString stringWithUTF8String:argv[2]];
			NSURL *f = [NSURL fileURLWithPath:[d stringByAppendingPathComponent:[NSString stringWithUTF8String:argv[3]]]];

			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:f options:0 error:NULL byAccessor:^(NSURL *u) {
				[@"" writeToFile:[d stringByAppendingPathComponent:@"held"] atomically:NO encoding:NSUTF8StringEncoding error:NULL];
				usleep(2000000);
				[@"held\n" writeToURL:u atomically:NO encoding:NSUTF8StringEncoding error:NULL];
			}];
			return 0;
		}
		if (argc >= 4 && !strcmp(argv[1], "publish")) {
			NSURL *f = [NSURL fileURLWithPath:[[NSString stringWithUTF8String:argv[2]] stringByAppendingPathComponent:[NSString stringWithUTF8String:argv[3]]]];
			NSProgress *p = [[NSProgress alloc] initWithParent:nil userInfo:@{NSProgressFileURLKey: f, NSProgressFileOperationKindKey: NSProgressFileOperationKindDownloading}];

			p.kind = NSProgressKindFile; p.totalUnitCount = 100; p.completedUnitCount = 25;
			[p publish];
			[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:3]];
			[p unpublish];
			[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
			return 0;
		}
		if (argc >= 3 && !strcmp(argv[1], "dataless")) {
			NSError *e = nil;
			__block int ran = 0, got = 0;

			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateReadingItemAtURL:[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[2]]] options:0 error:&e byAccessor:^(NSURL *u) {
				char b[8];
				int fd = open(u.fileSystemRepresentation, O_RDONLY);

				ran = 1;
				got = fd < 0 || read(fd, b, sizeof(b)) < 0 ? errno : 0;
				close(fd);
			}];
			printf("accessor %d read-errno %d error %s %ld\n", ran, got, e ? e.domain.UTF8String : "-", (long)e.code);
			return 0;
		}
		NSString *base = argc > 1 ? [NSString stringWithUTF8String:argv[1]] : [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"fctest.%d", getpid()]];
		NSFileManager *fm = [NSFileManager defaultManager];
		NSError *err = nil;

		[fm removeItemAtPath:base error:NULL];
		[fm createDirectoryAtPath:base withIntermediateDirectories:YES attributes:nil error:NULL];
		NSURL *dir = [NSURL fileURLWithPath:base isDirectory:YES];
		NSURL *a = [dir URLByAppendingPathComponent:@"a.txt"], *b = [dir URLByAppendingPathComponent:@"b.txt"];
		[@"hello\n" writeToURL:a atomically:YES encoding:NSUTF8StringEncoding error:NULL];
		NSFileCoordinator *fc = [[NSFileCoordinator alloc] initWithFilePresenter:nil];

		/* 1 reading */
		err = nil; __block BOOL ran = NO;
		[fc coordinateReadingItemAtURL:a options:0 error:&err byAccessor:^(NSURL *u) { ran = [[NSString stringWithContentsOfURL:u encoding:NSUTF8StringEncoding error:NULL] isEqualToString:@"hello\n"]; }];
		CHECK("read", ran && !err, "ran %d error %s", ran, err.description.UTF8String);

		/* 2 writing */
		err = nil; ran = NO;
		[fc coordinateWritingItemAtURL:a options:0 error:&err byAccessor:^(NSURL *u) { ran = [@"changed\n" writeToURL:u atomically:NO encoding:NSUTF8StringEncoding error:NULL]; }];
		CHECK("write", ran && !err, "ran %d error %s", ran, err.description.UTF8String);

		/* 3 read + write in one claim */
		err = nil; ran = NO;
		[fc coordinateReadingItemAtURL:a options:0 writingItemAtURL:b options:0 error:&err byAccessor:^(NSURL *r, NSURL *w) {
			NSString *s = [NSString stringWithContentsOfURL:r encoding:NSUTF8StringEncoding error:NULL];
			ran = [s writeToURL:w atomically:NO encoding:NSUTF8StringEncoding error:NULL];
		}];
		CHECK("read+write", ran && !err && [fm fileExistsAtPath:b.path], "ran %d error %s", ran, err.description.UTF8String);

		/* 4 move: writing for moving + writing for replacing, the accessor gets both URLs */
		NSURL *c = [dir URLByAppendingPathComponent:@"c.txt"];
		err = nil; ran = NO;
		[fc coordinateWritingItemAtURL:b options:NSFileCoordinatorWritingForMoving writingItemAtURL:c options:NSFileCoordinatorWritingForReplacing error:&err byAccessor:^(NSURL *from, NSURL *to) {
			ran = [fm moveItemAtURL:from toURL:to error:NULL];
			[fc itemAtURL:from didMoveToURL:to];
		}];
		CHECK("move", ran && !err && [fm fileExistsAtPath:c.path] && ![fm fileExistsAtPath:b.path], "ran %d error %s", ran, err.description.UTF8String);

		/* 5 delete */
		err = nil; ran = NO;
		[fc coordinateWritingItemAtURL:c options:NSFileCoordinatorWritingForDeleting error:&err byAccessor:^(NSURL *u) { ran = [fm removeItemAtURL:u error:NULL]; }];
		CHECK("delete", ran && !err && ![fm fileExistsAtPath:c.path], "ran %d error %s", ran, err.description.UTF8String);

		/* 6 nested read inside read of the same coordinator and a directory read */
		err = nil; ran = NO;
		[fc coordinateReadingItemAtURL:dir options:0 error:&err byAccessor:^(NSURL *u) {
			NSError *e2 = nil;
			[fc coordinateReadingItemAtURL:a options:0 error:&e2 byAccessor:^(NSURL *u2) { ran = YES; }];
		}];
		CHECK("nested-read", ran && !err, "ran %d error %s", ran, err.description.UTF8String);

		/* 7 two readers at the same time: no conflict */
		{
			dispatch_semaphore_t in = dispatch_semaphore_create(0), go = dispatch_semaphore_create(0), done = dispatch_semaphore_create(0);
			__block BOOL second = NO;
			dispatch_async(dispatch_get_global_queue(0, 0), ^{
				[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateReadingItemAtURL:a options:0 error:NULL byAccessor:^(NSURL *u) { dispatch_semaphore_signal(in); dispatch_semaphore_wait(go, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC)); }];
				dispatch_semaphore_signal(done);
			});
			dispatch_semaphore_wait(in, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
			[fc coordinateReadingItemAtURL:a options:0 error:NULL byAccessor:^(NSURL *u) { second = YES; }];
			dispatch_semaphore_signal(go);
			dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
			CHECK("concurrent-readers", second, "the second reader waited for the first");
		}

		/* 8 a writer excludes a reader: the reader's accessor runs after the writer's one ended */
		{
			dispatch_semaphore_t in = dispatch_semaphore_create(0), done = dispatch_semaphore_create(0);
			__block int order = 0, writerEnd = 0, readerStart = 0;
			dispatch_async(dispatch_get_global_queue(0, 0), ^{
				[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:a options:0 error:NULL byAccessor:^(NSURL *u) {
					dispatch_semaphore_signal(in); usleep(1500000); writerEnd = ++order;
				}];
				dispatch_semaphore_signal(done);
			});
			dispatch_semaphore_wait(in, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
			[fc coordinateReadingItemAtURL:a options:0 error:NULL byAccessor:^(NSURL *u) { readerStart = ++order; }];
			dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
			CHECK("writer-excludes-reader", writerEnd == 1 && readerStart == 2, "writer ended %d, reader started %d", writerEnd, readerStart);
		}

		/* 9 presenter of the directory: subitem changes by another coordinator in this process */
		{
			Presenter *p = [[Presenter alloc] initWithURL:dir];
			[NSFileCoordinator addFilePresenter:p];
			NSURL *n = [dir URLByAppendingPathComponent:@"n.txt"];
			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:n options:0 error:NULL byAccessor:^(NSURL *u) {
				[@"new\n" writeToURL:u atomically:NO encoding:NSUTF8StringEncoding error:NULL];
			}];
			BOOL got = [p waitFor:@"sub" seconds:5];
			CHECK("presenter-subitem-change", got, "events: %s", joined(p).UTF8String);

			/* 10 the presenter of a file is asked to save and relinquish before another coordinator reads it */
			Presenter *fp = [[Presenter alloc] initWithURL:n];
			[NSFileCoordinator addFilePresenter:fp];
			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateReadingItemAtURL:n options:0 error:NULL byAccessor:^(NSURL *u) {}];
			BOOL rel = [fp waitFor:@"relinquishToReader" seconds:5];
			CHECK("presenter-relinquish-to-reader", rel, "events: %s", joined(fp).UTF8String);
			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:n options:0 error:NULL byAccessor:^(NSURL *u) {}];
			CHECK("presenter-relinquish-to-writer", [fp waitFor:@"relinquishToWriter" seconds:5], "events: %s", joined(fp).UTF8String);

			/* 11 reading with an own presenter: not asked to relinquish to itself */
			NSUInteger before = [fp snapshot].count;
			[[[NSFileCoordinator alloc] initWithFilePresenter:fp] coordinateReadingItemAtURL:n options:0 error:NULL byAccessor:^(NSURL *u) {}];
			usleep(300000);
			CHECK("own-presenter-not-asked", [fp snapshot].count == before, "events: %s", joined(fp).UTF8String);

			/* 12 a second process writes a file in the directory: the presenter hears of it */
			NSUInteger have = [p snapshot].count;
			NSTask *t = [NSTask new];
			t.executableURL = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[0]]];
			t.arguments = @[@"child", base, @"child.txt"];
			{ NSError *le = nil; if (![t launchAndReturnError:&le]) printf("launch: %s\n", le.description.UTF8String); }
			[t waitUntilExit];
			BOOL seen = NO;
			for (int i = 0; i < 25 && !seen; i++) { for (NSString *e in [p snapshot]) if ([e hasSuffix:@"child.txt"]) seen = YES; if (!seen) usleep(200000); }
			CHECK("child-process-write", t.terminationStatus == 0 && [fm fileExistsAtPath:[base stringByAppendingPathComponent:@"child.txt"]], "child status %d", t.terminationStatus);
			CHECK("presenter-hears-other-process", seen && [p snapshot].count > have, "events: %s", joined(p).UTF8String);

			/* 13 deleting: the presenter of the file is asked to accommodate */
			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:n options:NSFileCoordinatorWritingForDeleting error:NULL byAccessor:^(NSURL *u) { [fm removeItemAtURL:u error:NULL]; }];
			CHECK("presenter-accommodate-deletion", [fp waitFor:@"accommodateDeletion" seconds:5], "events: %s", joined(fp).UTF8String);
			[NSFileCoordinator removeFilePresenter:fp];
			[NSFileCoordinator removeFilePresenter:p];
		}

		/* 13a the asynchronous API (NSFileAccessIntent: NSDocument uses it) */
		{
			NSOperationQueue *q = [NSOperationQueue new];
			dispatch_semaphore_t done = dispatch_semaphore_create(0);
			__block NSError *aerr = nil; __block BOOL aran = NO;
			NSFileAccessIntent *ri = [NSFileAccessIntent readingIntentWithURL:a options:0];
			[fc coordinateAccessWithIntents:@[ri] queue:q byAccessor:^(NSError *e) {
				aerr = e; aran = !e && [[NSData dataWithContentsOfURL:ri.URL] length] > 0; dispatch_semaphore_signal(done);
			}];
			dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC));
			CHECK("async-read-intent", aran, "error %s", aerr.description.UTF8String);
			NSFileAccessIntent *wi = [NSFileAccessIntent writingIntentWithURL:a options:NSFileCoordinatorWritingForReplacing];
			aran = NO; aerr = nil;
			[fc coordinateAccessWithIntents:@[wi] queue:q byAccessor:^(NSError *e) {
				aerr = e; aran = !e; dispatch_semaphore_signal(done);
			}];
			dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC));
			CHECK("async-write-intent", aran, "error %s", aerr.description.UTF8String);
		}

		/* 13b reading options and the batch call */
		err = nil; ran = NO;
		[fc coordinateReadingItemAtURL:a options:NSFileCoordinatorReadingWithoutChanges error:&err byAccessor:^(NSURL *u) { ran = YES; }];
		CHECK("read-without-changes", ran && !err, "ran %d error %s", ran, err.description.UTF8String);
		err = nil; ran = NO;
		[fc coordinateReadingItemAtURL:a options:NSFileCoordinatorReadingResolvesSymbolicLink error:&err byAccessor:^(NSURL *u) { ran = YES; }];
		CHECK("read-resolve-symlink", ran && !err, "ran %d error %s", ran, err.description.UTF8String);
		err = nil; ran = NO;
		[fc prepareForReadingItemsAtURLs:@[a] options:0 writingItemsAtURLs:@[a] options:0 error:&err byAccessor:^(void (^done)(void)) { ran = YES; done(); }];
		CHECK("prepare-batch", ran && !err, "ran %d error %s", ran, err.description.UTF8String);

		/* 14 the claim is released if the accessor is slow and a cancel comes: skipped; 15 error for a writer to a missing directory still runs the accessor */
		err = nil; ran = NO;
		NSURL *gone = [[dir URLByAppendingPathComponent:@"nodir"] URLByAppendingPathComponent:@"x.txt"];
		[fc coordinateWritingItemAtURL:gone options:0 error:&err byAccessor:^(NSURL *u) { ran = YES; }];
		CHECK("write-missing-path-runs", ran && !err, "ran %d error %s", ran, err.description.UTF8String);

		/* 16 a presenter of a file hears of a coordinated move, and is asked to save before a reader */
		{
			NSURL *m = [dir URLByAppendingPathComponent:@"m.txt"], *m2 = [dir URLByAppendingPathComponent:@"m2.txt"];
			[@"m\n" writeToURL:m atomically:NO encoding:NSUTF8StringEncoding error:NULL];
			Presenter *mp = [[Presenter alloc] initWithURL:m];
			[NSFileCoordinator addFilePresenter:mp];
			[[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateReadingItemAtURL:m options:0 error:NULL byAccessor:^(NSURL *u) {}];
			CHECK("presenter-asked-to-save", [mp waitFor:@"save" seconds:5], "events: %s", joined(mp).UTF8String);
			NSFileCoordinator *mc = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
			[mc coordinateWritingItemAtURL:m options:NSFileCoordinatorWritingForMoving writingItemAtURL:m2 options:NSFileCoordinatorWritingForReplacing error:NULL byAccessor:^(NSURL *from, NSURL *to) {
				[fm moveItemAtURL:from toURL:to error:NULL];
				[mc itemAtURL:from didMoveToURL:to];
			}];
			CHECK("presenter-hears-move", [mp waitFor:@"didMove m2.txt" seconds:5], "events: %s", joined(mp).UTF8String);
			[NSFileCoordinator removeFilePresenter:mp];
		}

		/* 17 another process holds a write claim: our read waits for it; a cancelled claim ends with NSUserCancelledError */
		{
			NSTask *t = [NSTask new];
			NSString *held = [base stringByAppendingPathComponent:@"held"];
			t.executableURL = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[0]]];
			t.arguments = @[@"hold", base, @"h.txt"];
			{ NSError *le = nil; if (![t launchAndReturnError:&le]) printf("launch: %s\n", le.description.UTF8String); }
			for (int i = 0; i < 100 && ![fm fileExistsAtPath:held]; i++) usleep(50000);
			NSURL *h = [dir URLByAppendingPathComponent:@"h.txt"];
			NSFileCoordinator *cc = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
			dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_global_queue(0, 0), ^{ [cc cancel]; });
			err = nil; ran = NO;
			[cc coordinateReadingItemAtURL:h options:0 error:&err byAccessor:^(NSURL *u) { ran = YES; }];
			CHECK("cancel-waiting-claim", !ran && err.code == NSUserCancelledError, "ran %d error %s", ran, err.description.UTF8String);
			__block NSString *seen = nil;
			err = nil;
			[fc coordinateReadingItemAtURL:h options:0 error:&err byAccessor:^(NSURL *u) { seen = [NSString stringWithContentsOfURL:u encoding:NSUTF8StringEncoding error:NULL]; }];
			CHECK("reader-waits-for-other-process", [seen isEqualToString:@"held\n"] && !err, "read %s error %s", seen.UTF8String, err.description.UTF8String);
			[t waitUntilExit];
		}

		/* 18 NSProgress of another process reaches a subscriber of the file, and goes away with it (com.apple.ProgressReporting) */
		{
			NSURL *g = [dir URLByAppendingPathComponent:@"g.bin"];
			[@"g" writeToURL:g atomically:NO encoding:NSUTF8StringEncoding error:NULL];
			__block double frac = -1; __block BOOL gone = NO;
			id sub = [NSProgress addSubscriberForFileURL:g withPublishingHandler:^NSProgressUnpublishingHandler(NSProgress *p) {
				frac = p.fractionCompleted;
				return ^{ gone = YES; };
			}];
			NSTask *t = [NSTask new];
			t.executableURL = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[0]]];
			t.arguments = @[@"publish", base, @"g.bin"];
			{ NSError *le = nil; if (![t launchAndReturnError:&le]) printf("launch: %s\n", le.description.UTF8String); }
			for (int i = 0; i < 100 && !gone; i++) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
			CHECK("progress-published", frac == 0.25, "fraction %f", frac);
			CHECK("progress-unpublished", gone, "no unpublishing");
			[NSProgress removeSubscriber:sub];
			[t waitUntilExit];
		}

		[fm removeItemAtPath:base error:NULL];
		printf("%d failure(s)\n", failures);
	}
	return failures;
}
