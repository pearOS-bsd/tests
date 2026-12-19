/* svclog: DYLD_INSERT_LIBRARIES shim for a view service on pearOS (no logd): writes the process's own os_log lines to /tmp/svc-<name>.log and the call stack with symbol names when it gets SIGSEGV / SIGBUS / SIGILL / SIGTRAP.
 * Build on a Mac: clang -dynamiclib -fobjc-arc -framework Foundation svclog.m -o svclog.dylib */
#import <Foundation/Foundation.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <execinfo.h>
#include <signal.h>
#include <unistd.h>
#include <fcntl.h>
extern void *os_log_set_hook(uint8_t level, void (^hook)(uint8_t type, void *msg));
extern char *os_log_copy_message_string(void *msg);

static int gfd = -1;

static void svc_crash(int sig, siginfo_t *si, void *uc)
{
	void *bt[40];
	int n = backtrace(bt, 40);
	dprintf(gfd, "SIGNAL %d fault address %p\n", sig, si->si_addr);
	backtrace_symbols_fd(bt, n, gfd);
	_exit(128 + sig);
}

__attribute__((constructor)) static void svclog_init(void)
{
	char path[128];
	snprintf(path, sizeof(path), "/tmp/svc-%d.log", getpid());
	gfd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0666);
	struct sigaction sa; memset(&sa, 0, sizeof(sa)); sa.sa_sigaction = svc_crash; sa.sa_flags = SA_SIGINFO;
	sigaction(SIGSEGV, &sa, NULL); sigaction(SIGBUS, &sa, NULL); sigaction(SIGILL, &sa, NULL); sigaction(SIGTRAP, &sa, NULL);
	os_log_set_hook(2, ^(uint8_t t, void *m) { char *x = os_log_copy_message_string(m); if (x) { dprintf(gfd, "oslog[%u]: %s\n", t, x); free(x); } });
	dprintf(gfd, "svclog started pid %d\n", getpid());
}
