/* xpclog: measuring tool.  DYLD_INSERT_LIBRARIES on a Mac: prints (to /tmp/cah/xpclog.txt) every XPC request whose dictionary has an rbs_selector (RunningBoardServices) and the reply it
 * gets, whole.  Used to capture what the Mac's runningboardd answers when WebKit's UI process takes the assertions of its processes (WebProcess Foreground Assertion ...). */
#include <xpc/xpc.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void put(const char *tag, xpc_object_t o)
{
	char *d = xpc_copy_description(o);
	FILE *f = fopen("/tmp/cah/xpclog.txt", "a");
	if (f) { fprintf(f, "%s %s\n", tag, d ? d : "(null)"); fclose(f); }
	free(d);
}

static xpc_object_t my_sync(xpc_connection_t c, xpc_object_t m)
{
	int rbs = xpc_get_type(m) == XPC_TYPE_DICTIONARY && xpc_dictionary_get_string(m, "rbs_selector");
	if (rbs) put("RBS-REQUEST", m);
	xpc_object_t r = xpc_connection_send_message_with_reply_sync(c, m);
	if (rbs) put("RBS-REPLY", r);
	return r;
}

static void my_async(xpc_connection_t c, xpc_object_t m, dispatch_queue_t q, xpc_handler_t h)
{
	int rbs = xpc_get_type(m) == XPC_TYPE_DICTIONARY && xpc_dictionary_get_string(m, "rbs_selector");
	if (rbs) put("RBS-REQUEST(async)", m);
	xpc_connection_send_message_with_reply(c, m, q, ^(xpc_object_t r) { if (rbs) put("RBS-REPLY(async)", r); if (h) h(r); });
}

__attribute__((used)) static struct { const void *n, *o; } ip[] __attribute__((section("__DATA,__interpose"))) = {
	{ (const void *)my_sync, (const void *)xpc_connection_send_message_with_reply_sync },
	{ (const void *)my_async, (const void *)xpc_connection_send_message_with_reply },
};
