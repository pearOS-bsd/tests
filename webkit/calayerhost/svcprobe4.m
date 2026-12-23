/* svcprobe4: dev dylib added (LC_LOAD_DYLIB, addlib.py) to a copy of the panel's view service: every os_log line of the process goes to /tmp/svcos-PID.log
 * (pearOS has no logd).  Build on a Mac: clang -dynamiclib -fobjc-arc -framework Foundation -o svcprobe4.dylib svcprobe4.m */
#import <Foundation/Foundation.h>
#include <unistd.h>
extern void *os_log_set_hook(uint8_t level, void (^hook)(uint8_t type, void *msg));
extern char *os_log_copy_message_string(void *msg);

__attribute__((constructor)) static void init(void)
{
	char p[128];
	snprintf(p, sizeof(p), "/tmp/svcos-%d.log", getpid());
	FILE *f = fopen(p, "a");
	if (!f) return;
	setvbuf(f, NULL, _IOLBF, 0);
	os_log_set_hook(0, ^(uint8_t t, void *m) { char *x = os_log_copy_message_string(m); if (x) { fprintf(f, "[%u] %s\n", t, x); fflush(f); free(x); } });
}
