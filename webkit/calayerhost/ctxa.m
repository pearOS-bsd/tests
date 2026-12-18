/* ctxa: process A of the remote-layer test.  Makes a remote CAContext (what WebContent / GPU
 * processes of WebKit do: LayerHostingContext::createForExternalHostingProcess), puts a coloured
 * layer into it, prints the context id and keeps the context alive.
 *   ctxa [seconds] [r g b]
 * Private QuartzCore API, declared here (no Apple header is copied). */
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include <stdio.h>
#include <stdlib.h>

@interface CAContext : NSObject
+ (instancetype)remoteContextWithOptions:(NSDictionary *)options;
@property (readonly) uint32_t contextId;
@property (retain) CALayer *layer;
@end

int main(int argc, char **argv)
{
	@autoreleasepool {
		double secs = argc > 1 ? atof(argv[1]) : 120;
		double r = argc > 4 ? atof(argv[2]) : 1, g = argc > 4 ? atof(argv[3]) : 0, b = argc > 4 ? atof(argv[4]) : 0;
		CAContext *ctx = [CAContext remoteContextWithOptions:@{}];
		if (!ctx) { fprintf(stderr, "ctxa: no context\n"); return 1; }
		CALayer *root = [CALayer layer];
		root.bounds = CGRectMake(0, 0, 300, 200);
		root.position = CGPointMake(150, 100);
		CGColorRef red = CGColorCreateGenericRGB(r, g, b, 1);
		root.backgroundColor = red;
		CALayer *sub = [CALayer layer];
		sub.frame = CGRectMake(20, 20, 100, 60);
		CGColorRef blue = CGColorCreateGenericRGB(0, 0, 1, 1);
		sub.backgroundColor = blue;
		[root addSublayer:sub];
		ctx.layer = root;
		[CATransaction flush];
		printf("CTXID %u\n", ctx.contextId);
		fflush(stdout);
		[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:secs]];
		(void)ctx;
	}
	return 0;
}
