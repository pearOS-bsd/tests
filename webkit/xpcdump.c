/* SPDX-License-Identifier: BSD-2-Clause */
/* An XPC service that prints what its clients send: xpcdump NAME [reply-key=value ...].  Takes the Mach service NAME from launchd (xpc_connection_create_mach_service with the listener flag),
 * prints xpc_copy_description of every message and answers every message that has a reply with an empty dictionary plus the key=value strings given.  A probe to learn what a client of a
 * system service sends (no SDK: libSystem only, libxpc through dlsym and a hand-made block). */
extern int printf(const char *, ...); extern int fflush(void *); extern void *__stdoutp; extern void *dlsym(void *, const char *);
static void (*free_)(void *);
#define ANY ((void *)-2)
#define P(...) (printf(__VA_ARGS__), fflush(__stdoutp))
struct blk { void *isa; int flags, reserved; void (*invoke)(void *, void *); void *desc; };
static struct { unsigned long reserved, size; } desc = { 0, sizeof(struct blk) };
static char *(*descr)(void *); static void (*seth)(void *, void *); static void (*resume)(void *); static void *(*mkreply)(void *);
static void (*sendm)(void *, void *); static void (*sets)(void *, const char *, const char *); static int (*gettype)(void *);
static struct blk peerblk, listblk; static int nkv; static const char *kv[8][2];
static void on_peer(void *b, void *obj)
{
	char *d = descr(obj); (void)b;
	P("%s\n", d); free_(d);
	if (gettype(obj) == 0 /* never */) return;
	{ void *r = mkreply ? mkreply(obj) : 0; int i; if (r) { for (i = 0; i < nkv; i++) sets(r, kv[i][0], kv[i][1]); sendm(obj, r); } }
}
static void on_listener(void *b, void *conn)
{
	(void)b; P("peer connection %p\n", conn);
	seth(conn, &peerblk); resume(conn);
}
int main(int argc, char **argv)
{
	void *(*create)(const char *, void *, unsigned long) = dlsym(ANY, "xpc_connection_create_mach_service");
	void *isa = dlsym(ANY, "_NSConcreteGlobalBlock"); void *c; int i;
	descr = dlsym(ANY, "xpc_copy_description"); free_ = dlsym(ANY, "free"); seth = dlsym(ANY, "xpc_connection_set_event_handler"); resume = dlsym(ANY, "xpc_connection_resume");
	mkreply = dlsym(ANY, "xpc_dictionary_create_reply"); sendm = dlsym(ANY, "xpc_connection_send_message");
	sets = dlsym(ANY, "xpc_dictionary_set_string"); gettype = dlsym(ANY, "xpc_get_type");
	if (argc < 2 || !create || !isa || !descr || !seth || !resume || !sendm || !sets) { P("usage: xpcdump NAME [key=value...] (or libxpc symbols missing)\n"); return 99; }
	for (i = 2; i < argc && nkv < 8; i++) { char *e = argv[i]; while (*e && *e != '=') e++; if (*e) { *e = 0; kv[nkv][0] = argv[i]; kv[nkv][1] = e + 1; nkv++; } }
	peerblk.isa = isa; peerblk.flags = 1 << 28; peerblk.invoke = on_peer; peerblk.desc = &desc;
	listblk.isa = isa; listblk.flags = 1 << 28; listblk.invoke = on_listener; listblk.desc = &desc;
	c = create(argv[1], 0, 1 /* XPC_CONNECTION_MACH_SERVICE_LISTENER */);
	P("xpcdump: %s listener %p\n", argv[1], c);
	seth(c, &listblk); resume(c);
	{ unsigned (*sl)(unsigned) = dlsym(ANY, "sleep"); for (;;) sl(1000); }
}
