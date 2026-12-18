/* SPDX-License-Identifier: BSD-2-Clause */
/* dltest: does a CVDisplayLink tick?  WebKit's UI process drives the page's rendering updates from a
 * CVDisplayLink (DisplayLink.cpp); when it never fires, the WebContent process never commits its layers
 * and the page stays blank although the load finished.  No SDK: only libSystem (libSystem.tbd), the
 * frameworks are dlopen'ed.  Prints "ticks N in S seconds".  Build: sh ../build.sh (adds dltest). */
extern int printf(const char *, ...); extern int fflush(void *); extern void *__stdoutp;
extern void *dlopen(const char *, int); extern void *dlsym(void *, const char *); extern char *dlerror(void);
static unsigned (*sleep_)(unsigned);
#define P(...) (printf(__VA_ARGS__), fflush(__stdoutp))
static volatile int ticks;
static int cb(void *link, const void *now, const void *out, unsigned long long flags, unsigned long long *fo, void *ctx) { ticks++; return 0; }
int main(int argc, char **argv)
{
	void *cv = dlopen("/System/Library/Frameworks/CoreVideo.framework/CoreVideo", 2);
	void *cg = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", 2);
	if (!cv || !cg) { P("dlopen failed: %s\n", dlerror()); return 1; }
	unsigned (*mainid)(void) = dlsym(cg, "CGMainDisplayID");
	int (*create)(unsigned, void **) = dlsym(cv, "CVDisplayLinkCreateWithCGDisplay");
	int (*setcb)(void *, void *, void *) = dlsym(cv, "CVDisplayLinkSetOutputCallback");
	int (*start)(void *) = dlsym(cv, "CVDisplayLinkStart");
	int (*stop)(void *) = dlsym(cv, "CVDisplayLinkStop");
	double (*period)(void *) = dlsym(cv, "CVDisplayLinkGetActualOutputVideoRefreshPeriod");
	if (!mainid || !create || !setcb || !start) { P("missing symbols\n"); return 1; }
	unsigned id = mainid(); P("main display id %u\n", id);
	if (argc > 1) { id = 0; for (char *s = argv[1]; *s >= 48 && *s <= 57; s++) id = id * 10 + (unsigned)(*s - 48); P("using display id %u\n", id); }
	void *link = 0; int r = create(id, &link); P("CVDisplayLinkCreateWithCGDisplay -> %d link %p\n", r, link);
	if (r || !link) return 1;
	r = setcb(link, (void *)cb, 0); P("SetOutputCallback -> %d\n", r);
	r = start(link); P("Start -> %d\n", r);
	sleep_ = dlsym((void *)-2, "sleep"); sleep_(3);
	P("ticks %d in 3 seconds, period %f\n", ticks, period ? period(link) : -1.0);
	stop(link);
	return ticks > 0 ? 0 : 1;
}
