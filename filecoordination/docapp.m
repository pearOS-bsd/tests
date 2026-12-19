/* docapp FILE: an NSDocument application that prints what happens when it is asked to open FILE, with the whole error chain.  Meant to be put
 * into a copy of TextEdit.app (the program replaced, Info.plist kept: its document types, NSDocumentClass = Document) to see where
 * "The document could not be opened" comes from.  Mac: clang -fobjc-arc -framework Cocoa -o docapp docapp.m.  Our code (BSD-2-Clause). */
#import <Cocoa/Cocoa.h>

static void
chain(NSError *e, int depth)
{
	for (; e; e = e.userInfo[NSUnderlyingErrorKey], depth++)
		printf("%*serror domain %s code %ld desc %s reason %s\n", depth * 2, "", e.domain.UTF8String, (long)e.code, e.localizedDescription.UTF8String ?: "-", e.localizedFailureReason.UTF8String ?: "-");
	fflush(stdout);
}

@interface Document : NSDocument
@end
@implementation Document
+ (BOOL)autosavesInPlace { return YES; }
- (BOOL)readFromURL:(NSURL *)u ofType:(NSString *)t error:(NSError **)e
{
	printf("Document readFromURL %s ofType %s\n", u.path.UTF8String, t.UTF8String); fflush(stdout);
	BOOL r = [super readFromURL:u ofType:t error:e];
	printf("  super returned %d\n", r);
	return r;
}
+ (BOOL)canConcurrentlyReadDocumentsOfType:(NSString *)t { return getenv("DOCAPP_WRAPPER") != NULL; }
/* as TextEdit (apps/textedit-mac) reads: a file wrapper, then NSAttributedString from its data (DOCAPP_WRAPPER=1) */
- (BOOL)readFromFileWrapper:(NSFileWrapper *)w ofType:(NSString *)t error:(NSError **)e
{
	if (!getenv("DOCAPP_WRAPPER")) return [super readFromFileWrapper:w ofType:t error:e];
	NSData *d = w.regularFileContents;
	printf("Document readFromFileWrapper regular %d contents %lu bytes thread %s\n", w.isRegularFile, (unsigned long)d.length, NSThread.isMainThread ? "main" : "other");
	NSError *err = nil; NSDictionary *attrs = nil;
	NSAttributedString *a = [[NSAttributedString alloc] initWithData:d options:@{NSDocumentTypeDocumentAttribute: NSPlainTextDocumentType} documentAttributes:&attrs error:&err];
	printf("  NSAttributedString initWithData: %s\n", a ? "ok" : "nil"); chain(err, 2);
	if (!a) { if (e) *e = err; return NO; }
	return YES;
}
- (BOOL)readFromData:(NSData *)d ofType:(NSString *)t error:(NSError **)e { printf("Document readFromData %lu bytes\n", (unsigned long)d.length); return YES; }
@end

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end
@implementation AppDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	NSURL *u = [NSURL fileURLWithPath:[NSString stringWithUTF8String:getenv("DOCAPP_FILE") ?: "/tmp/openme.txt"]];
	NSDocumentController *dc = [NSDocumentController sharedDocumentController];
	NSError *e = nil;
	printf("documentClassNames %s\n", dc.documentClassNames.description.UTF8String);
	NSString *t = [dc typeForContentsOfURL:u error:&e];
	printf("typeForContentsOfURL %s\n", t.UTF8String ?: "nil"); chain(e, 1);
	e = nil;
	NSDocument *d = [dc makeDocumentWithContentsOfURL:u ofType:t error:&e];
	printf("makeDocumentWithContentsOfURL %s\n", d ? "ok" : "nil"); chain(e, 1);
	[dc openDocumentWithContentsOfURL:u display:NO completionHandler:^(NSDocument *doc, BOOL was, NSError *err) {
		printf("openDocumentWithContentsOfURL %s already %d\n", doc ? "ok" : "nil", was); chain(err, 1);
		exit(doc ? 0 : 1);
	}];
}
@end

int main(int argc, char **argv)
{
	@autoreleasepool {
		freopen(getenv("DOCAPP_LOG") ?: "/tmp/docapp.log", "w", stdout);	/* started by Launch Services: stdout goes nowhere */
		setvbuf(stdout, NULL, _IOLBF, 0);
		NSApplication *app = [NSApplication sharedApplication];
		if (argc > 1) setenv("DOCAPP_FILE", argv[1], 1);
		AppDelegate *d = [AppDelegate new];
		app.delegate = d;
		[app run];
	}
	return 0;
}
