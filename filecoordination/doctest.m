/* doctest FILE: what a document based application does to open a text file, step by step, each with its error: the places where TextEdit's
 * "The document could not be opened" can come from.  Mac: clang -fobjc-arc -framework Cocoa -o doctest doctest.m.  Our code (BSD-2-Clause). */
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static void R(const char *name, id res, NSError *e) { printf("%s %s%s%s\n", res ? "ok  " : "FAIL", name, e ? " error " : "", e ? e.description.UTF8String : ""); fflush(stdout); }

int main(int argc, char **argv)
{
	@autoreleasepool {
		[NSApplication sharedApplication];
		NSURL *u = [NSURL fileURLWithPath:@(argv[1])];
		NSError *e = nil;

		R("NSString stringWithContentsOfURL", [NSString stringWithContentsOfURL:u encoding:NSUTF8StringEncoding error:&e], e); e = nil;
		R("NSData dataWithContentsOfURL options", [NSData dataWithContentsOfURL:u options:NSDataReadingMappedIfSafe error:&e], e); e = nil;
		R("NSFileWrapper initWithURL", [[NSFileWrapper alloc] initWithURL:u options:NSFileWrapperReadingImmediate error:&e], e); e = nil;
		R("NSAttributedString initWithURL (unspecified)", [[NSAttributedString alloc] initWithURL:u options:@{} documentAttributes:NULL error:&e], e); e = nil;
		R("NSAttributedString initWithURL (plain text)", [[NSAttributedString alloc] initWithURL:u options:@{NSDocumentTypeDocumentAttribute: NSPlainTextDocumentType} documentAttributes:NULL error:&e], e); e = nil;
		NSTextStorage *ts = [NSTextStorage new];
		BOOL ok = [ts readFromURL:u options:@{NSDocumentTypeDocumentAttribute: NSPlainTextDocumentType} documentAttributes:NULL error:&e];
		R("NSTextStorage readFromURL", ok ? @"yes" : nil, e); e = nil;
		UTType *t = [UTType typeWithFilenameExtension:u.pathExtension];
		printf("%s UTType for extension: %s conforms to public.plain-text: %d\n", t ? "ok  " : "FAIL", t.identifier.UTF8String ?: "nil", [t conformsToType:UTTypePlainText]);
		NSString *uti = nil; [u getResourceValue:&uti forKey:NSURLTypeIdentifierKey error:&e];
		R("NSURLTypeIdentifierKey", uti, e); if (uti) printf("     %s\n", uti.UTF8String); e = nil;
		NSString *name = nil; [u getResourceValue:&name forKey:NSURLLocalizedTypeDescriptionKey error:&e];
		R("NSURLLocalizedTypeDescriptionKey", name, e); if (name) printf("     %s\n", name.UTF8String); e = nil;
		NSURL *app = [[NSWorkspace sharedWorkspace] URLForApplicationToOpenURL:u];
		printf("%s URLForApplicationToOpenURL: %s\n", app ? "ok  " : "FAIL", app.path.UTF8String ?: "nil");

		/* the document controller of an application that has the bundle's types (run as TextEdit's copy to compare) */
		NSDocumentController *dc = [NSDocumentController sharedDocumentController];
		NSString *dt = [dc typeForContentsOfURL:u error:&e];
		R("NSDocumentController typeForContentsOfURL", dt, e); if (dt) printf("     %s\n", dt.UTF8String); e = nil;
		printf("     documentClassNames %s\n", dc.documentClassNames.description.UTF8String);
	}
	return 0;
}
