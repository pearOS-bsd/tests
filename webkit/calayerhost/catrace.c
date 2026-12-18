/* catrace: measuring tool.  Interposes mach_msg and prints every message whose id is in the
 * CoreAnimation render server range (0x9c00..0x9e00, QuartzCore's MIG subsystem): "SEND/RECV id
 * size bits remote local" and the first 160 bytes of the body.  Run a program with
 *   DYLD_INSERT_LIBRARIES=./libcatrace.dylib prog   (output on stderr).
 * Used to see the protocol between a remote CAContext, the render server and a CALayerHost. */
#include <mach/mach.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <stdlib.h>

static int logfd = -1;
/* opened before a service's sandbox is applied: the descriptor stays valid afterwards */
__attribute__((constructor)) static void catrace_open(void)
{
	logfd = open(getenv("CATRACE_FILE") ? getenv("CATRACE_FILE") : "/tmp/catrace.log", O_WRONLY | O_APPEND | O_CREAT, 0666);
}

static void dump(const char *what, mach_msg_header_t *m, unsigned len)
{
	char l[1200];
	int n = snprintf(l, sizeof l, "CATRACE %s [%s %d] id %#x size %u bits %#x remote %u local %u:", what, getprogname(), getpid(), (unsigned)m->msgh_id, m->msgh_size, m->msgh_bits, m->msgh_remote_port, m->msgh_local_port);
	for (unsigned i = 24; i < len && i < 24 + 160 && n < 1150; i++) n += snprintf(l + n, sizeof l - n, " %02x", ((unsigned char *)m)[i]);
	l[n++] = '\n';
	/* services started by launchd have no stderr: every process appends to the file named by CATRACE_FILE (default /tmp/catrace.log) as well */
	int fd = logfd;
	if (fd >= 0) write(fd, l, n);
	else write(2, l, n);
}

static mach_msg_return_t my_mach_msg(mach_msg_header_t *m, mach_msg_option_t o, mach_msg_size_t s, mach_msg_size_t r, mach_port_t rn, mach_msg_timeout_t t, mach_port_t n)
{
	if ((o & MACH_SEND_MSG) && m && (unsigned)m->msgh_id >= 0x9c00 && (unsigned)m->msgh_id < 0x9e00) dump("SEND", m, s);	/* the send size: a MIG request has msgh_size 0 until the kernel fills it */
	mach_msg_return_t kr = mach_msg(m, o, s, r, rn, t, n);
	if ((o & MACH_RCV_MSG) && kr == MACH_MSG_SUCCESS && m && (unsigned)m->msgh_id >= 0x9c00 && (unsigned)m->msgh_id < 0x9e00) dump("RECV", m, m->msgh_size);
	return kr;
}

__attribute__((used)) static struct { const void *new, *old; } interposers[] __attribute__((section("__DATA,__interpose"))) = {
	{ (const void *)my_mach_msg, (const void *)mach_msg },
};
