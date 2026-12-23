/* svctrace: a dylib for the panel's view service (loaded by an LC_LOAD_DYLIB added to a copy of the service on pearOS, by DYLD_INSERT_LIBRARIES on a Mac).
 * Logs to /tmp/svctrace-PID.log: every NodeCopyFromURL (the URL and whether a node came back) and, at SIGSEGV, the call stack with symbol names. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <signal.h>
#include <execinfo.h>
#include <CoreFoundation/CoreFoundation.h>

static int gfd = -1;

static void say(const char *what, CFTypeRef o)
{
	char buf[1024] = "";
	if (o) {
		CFStringRef d = CFCopyDescription(o);
		if (d) { CFStringGetCString(d, buf, sizeof(buf), kCFStringEncodingUTF8); CFRelease(d); }
	}
	dprintf(gfd, "%s %s\n", what, buf);
}

extern void *NodeCopyFromURL(CFURLRef url, void *a2, void *a3);
extern void *NodeCreateNewVirtualNode(void *a1, void *a2, void *a3);

static void *my_NodeCopyFromURL(CFURLRef url, void *a2, void *a3)
{
	void *r = NodeCopyFromURL(url, a2, a3);
	say(r ? "NodeCopyFromURL ok  " : "NodeCopyFromURL NULL", url);
	return r;
}

static void *my_NodeCreateNewVirtualNode(void *a1, void *a2, void *a3)
{
	void *r = NodeCreateNewVirtualNode(a1, a2, a3);
	dprintf(gfd, "NodeCreateNewVirtualNode -> %p\n", r);
	return r;
}

struct interpose { void *neu; void *old; };
__attribute__((used, section("__DATA,__interpose"))) static struct interpose tbl[] = {
	{ (void *)my_NodeCopyFromURL, (void *)NodeCopyFromURL },
	{ (void *)my_NodeCreateNewVirtualNode, (void *)NodeCreateNewVirtualNode },
};

static void svc_crash(int sig, siginfo_t *si, void *uc)
{
	void *bt[40];
	int n = backtrace(bt, 40);
	dprintf(gfd, "SIGNAL %d fault address %p\n", sig, si->si_addr);
	backtrace_symbols_fd(bt, n, gfd);
	_exit(128 + sig);
}

__attribute__((constructor)) static void svctrace_init(void)
{
	char path[128];
	snprintf(path, sizeof(path), "/tmp/svctrace-%d.log", getpid());
	gfd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0666);
	struct sigaction sa; memset(&sa, 0, sizeof(sa)); sa.sa_sigaction = svc_crash; sa.sa_flags = SA_SIGINFO;
	sigaction(SIGSEGV, &sa, NULL); sigaction(SIGBUS, &sa, NULL);
	dprintf(gfd, "svctrace started pid %d\n", getpid());
}
