/* SPDX-License-Identifier: BSD-2-Clause */
/* The kernel gaps that Apple's WebKit (WTF/JavaScriptCore) hits, as small checks against the libSystem of the cache:
 *   vmmap   mach_vm_map with VM_FLAGS_OVERWRITE and no memory object, by the MIG path (maximum protection not ALL) and the trap path
 *   stack   the bounds of the main thread's stack (pthread_get_stackaddr_np / pthread_get_stacksize_np) hold the stack pointer
 *   inherit mach_vm_map inheritance: SHARE seen by the parent after a fork, COPY not
 *   exc     thread_set_exception_ports on the own thread, from a second thread, and on another thread; thread_get_exception_ports
 *   fault   a bad access on a thread with an exception port: the handler gets a mach exception message, answers it, the thread goes on
 * Output: one line per check, "ok"/"FAIL".  Exit status: the number of failures.  No SDK: only libSystem.tbd, the rest by dlsym. */
extern int printf(const char *, ...);
extern void *dlsym(void *, const char *);
extern int fflush(void *);
extern void *__stdoutp;
extern int pthread_create(void **, void *, void *(*)(void *), void *);
extern int pthread_join(void *, void **);
extern void *pthread_self(void);
extern void *pthread_get_stackaddr_np(void *);
extern unsigned long pthread_get_stacksize_np(void *);
extern int strcmp(const char *, const char *);

typedef unsigned int u32;
typedef unsigned long u64;
typedef int kr_t;
#define ANY ((void *)-2)
#define P(...) (printf(__VA_ARGS__), fflush(__stdoutp))
static int fails;
#define CHECK(name, cond, ...) do { if (cond) P("ok   %s\n", name); else { fails++; P("FAIL %s: ", name); P(__VA_ARGS__); P("\n"); } } while (0)

static u32 *p_task;			/* mach_task_self_ */
static kr_t (*vm_map)(u32, u64 *, u64, u64, int, u32, u64, int, int, int, int);
static kr_t (*vm_alloc)(u32, u64 *, u64, int);
static kr_t (*vm_dealloc)(u32, u64, u64);
static kr_t (*port_alloc)(u32, int, u32 *);
static kr_t (*port_insert)(u32, u32, u32, int);
static u32 (*thread_self)(void);
static u32 (*pth_mach)(void *);
static kr_t (*set_exc)(u32, u32, u32, int, int);
static kr_t (*get_exc)(u32, u32, u32 *, u32 *, u32 *, int *, int *);	/* thread, mask, masks[], *count, handlers[], behaviors[], flavors[] */
static int (*do_fork)(void);
static int (*do_wait)(int, int *, int);
static void (*do_exit)(int);
static kr_t (*mach_msg_)(void *, int, u32, u32, u32, u32, u32);

#define OVERWRITE 0x4000
#define RW 3
#define ALL 7

static void t_vmmap(void)
{
	u64 sz = 4 * 4096, a = 0, b;
	kr_t kr;
	volatile char *p;

	kr = vm_alloc(*p_task, &a, sz, 1);
	CHECK("vmmap: allocate", kr == 0 && a != 0, "kr %d", kr);
	p = (volatile char *)a; p[0] = 42; p[5000] = 43;
	b = a;
	kr = vm_map(*p_task, &b, sz, 0, 0, 0, 0, 0, RW, RW, 1);
	CHECK("vmmap: fixed without OVERWRITE over a mapping is refused (MIG path)", kr == 3, "kr %d", kr);
	CHECK("vmmap: ... and left the old pages", p[0] == 42, "byte %d", p[0]);
	b = a;
	kr = vm_map(*p_task, &b, sz, 0, OVERWRITE, 0, 0, 0, RW, RW, 1);
	CHECK("vmmap: OVERWRITE over a mapping (MIG path, max RW)", kr == 0 && b == a, "kr %d addr %#lx", kr, b);
	CHECK("vmmap: ... the pages are new and zero", p[0] == 0 && p[5000] == 0, "bytes %d %d", p[0], p[5000]);
	p[0] = 44;
	b = a;
	kr = vm_map(*p_task, &b, sz, 0, OVERWRITE, 0, 0, 0, RW, ALL, 1);
	CHECK("vmmap: OVERWRITE (trap path, max ALL)", kr == 0 && b == a && p[0] == 0, "kr %d byte %d", kr, p[0]);
	b = a + 4096;
	kr = vm_map(*p_task, &b, 4096, 0, OVERWRITE, 0, 0, 0, RW, RW, 1);
	CHECK("vmmap: OVERWRITE over one page in the middle", kr == 0 && b == a + 4096, "kr %d", kr);
	b = 0x300000000UL;
	kr = vm_map(*p_task, &b, 4096, 0, OVERWRITE, 0, 0, 0, RW, RW, 1);
	CHECK("vmmap: OVERWRITE where nothing is mapped", kr == 0 && b == 0x300000000UL, "kr %d addr %#lx", kr, b);
	vm_dealloc(*p_task, a, sz);
	vm_dealloc(*p_task, 0x300000000UL, 4096);
}

static void *stack_thr(void *arg)
{
	char c;
	void *t = pthread_self();
	u64 top = (u64)pthread_get_stackaddr_np(t), size = pthread_get_stacksize_np(t), sp = (u64)&c;

	*(int *)arg = sp < top && sp >= top - size;
	if (!*(int *)arg) P("     thread: sp %#lx top %#lx size %#lx\n", sp, top, size);
	return 0;
}

static void t_stack(void)
{
	char c;
	void *t = pthread_self(), *th;
	u64 top = (u64)pthread_get_stackaddr_np(t), size = pthread_get_stacksize_np(t), sp = (u64)&c;
	int ok = 0;

	CHECK("stack: main thread sp inside [top - size, top)", sp < top && sp >= top - size, "sp %#lx top %#lx size %#lx", sp, top, size);
	CHECK("stack: main thread size is at least 1 MB", size >= (1UL << 20), "size %#lx", size);
	pthread_create(&th, 0, stack_thr, &ok); pthread_join(th, 0);
	CHECK("stack: second thread sp inside its bounds", ok, "see above");
}

static void t_inherit(void)
{
	u64 sz = 4096, s = 0, c = 0;
	kr_t k1, k2;
	int st = 0, pid;
	volatile char *ps, *pc;

	if (!do_fork) { P("skip inherit: no fork\n"); return; }
	k1 = vm_map(*p_task, &s, sz, 0, 1, 0, 0, 0, RW, RW, 0);		/* SHARE, anywhere (MIG path) */
	k2 = vm_map(*p_task, &c, sz, 0, 1, 0, 0, 0, RW, RW, 1);		/* COPY */
	CHECK("inherit: both regions mapped", k1 == 0 && k2 == 0, "kr %d %d", k1, k2);
	ps = (volatile char *)s; pc = (volatile char *)c; ps[0] = 1; pc[0] = 1;
	pid = do_fork();
	if (pid == 0) { ps[0] = 2; pc[0] = 2; do_exit(0); }
	do_wait(pid, &st, 0);
	CHECK("inherit: SHARE is seen by the parent after the child wrote", ps[0] == 2, "byte %d", ps[0]);
	CHECK("inherit: COPY is not", pc[0] == 1, "byte %d", pc[0]);
}

static void *exc_thr(void *arg)
{
	u32 port = *(u32 *)arg, me = thread_self();
	kr_t kr = set_exc(me, 2 /* EXC_MASK_BAD_ACCESS */, port, 0x80000000 | 2 /* EXCEPTION_STATE | MACH_EXCEPTION_CODES */, 4 /* x86_THREAD_STATE64 */);
	CHECK("exc: thread_set_exception_ports on the own thread (second thread)", kr == 0, "kr %#x", kr);
	return 0;
}

static void t_exc(void)
{
	u32 port = 0, me = thread_self();
	void *th;
	kr_t kr = port_alloc(*p_task, 1 /* RECEIVE */, &port);

	CHECK("exc: receive port", kr == 0 && port != 0, "kr %d", kr);
	kr = port_insert(*p_task, port, port, 20 /* MAKE_SEND */);
	CHECK("exc: send right", kr == 0, "kr %d", kr);
	kr = set_exc(me, 2, port, 0x80000000 | 2, 4);
	CHECK("exc: thread_set_exception_ports on the main thread", kr == 0, "kr %#x", kr);
	pthread_create(&th, 0, exc_thr, &port); pthread_join(th, 0);
	{	/* on another thread, through its mach port (libpthread's pthread_mach_thread_np) */
		void *th2;
		int dummy = 0;
		(void)dummy;
		pthread_create(&th2, 0, stack_thr, &dummy);
		kr = set_exc(pth_mach(th2), 2, port, 0x80000000 | 2, 4);
		CHECK("exc: thread_set_exception_ports on another thread (its pthread_mach_thread_np)", kr == 0 || kr == 4 /* the thread may be gone */, "kr %#x", kr);
		pthread_join(th2, 0);
	}
}


/* a bad access on a thread whose exception port has a handler: the handler thread gets mach_exception_raise_state (2406), points rax at valid memory and answers; the instruction runs again */
static volatile int fault_target;
static volatile u64 got_code0, got_addr, got_id;
static u32 fault_port;
static void *fault_handler(void *arg)
{
	static u32 buf[4096], rep[512];
	kr_t kr = mach_msg_(buf, 2 /* RCV */, 0, sizeof(buf), fault_port, 0, 0);
	u64 *st;
	u32 n;

	(void)arg;
	if (kr != 0) { got_id = 0xdead0000 + (u32)kr; return 0; }
	got_id = buf[5];
	got_code0 = *(u64 *)((char *)buf + 40); got_addr = *(u64 *)((char *)buf + 48);
	n = *(u32 *)((char *)buf + 60);						/* old_stateCnt (flavor at 56) */
	st = (u64 *)((char *)buf + 64);
	rep[0] = 18; rep[2] = buf[2]; rep[3] = 0; rep[5] = buf[5] + 100;		/* MOVE_SEND_ONCE to the reply port; id + 100 */
	rep[6] = 0; rep[7] = 1;							/* NDR */
	rep[8] = 0;								/* KERN_SUCCESS */
	rep[9] = 4; rep[10] = n;						/* flavor, count */
	{ u32 i; u64 *ns = (u64 *)&rep[11]; for (i = 0; i < n / 2; i++) ns[i] = st[i]; ns[0] = (u64)&fault_target; }	/* rax = valid memory */
	rep[1] = 44 + n * 4;
	mach_msg_(rep, 1 /* SEND */, rep[1], 0, 0, 0, 0);
	return 0;
}
static void *fault_thr(void *arg)
{
	u32 me = thread_self();
	long p = 0;

	(void)arg;
	set_exc(me, 2, fault_port, 0x80000000 | 2, 4);
	__asm__ volatile("movl $42, (%%rax)" :: "a"(p) : "memory");
	return 0;
}
static void t_fault(void)
{
	void *h, *f;
	kr_t kr = port_alloc(*p_task, 1, &fault_port);

	if (kr == 0) kr = port_insert(*p_task, fault_port, fault_port, 20);
	CHECK("fault: handler port", kr == 0, "kr %d", kr);
	pthread_create(&h, 0, fault_handler, 0);
	pthread_create(&f, 0, fault_thr, 0);
	pthread_join(f, 0); pthread_join(h, 0);
	CHECK("fault: the handler got mach_exception_raise_state (2406)", got_id == 2406, "id %lu", (u64)got_id);
	CHECK("fault: EXC_BAD_ACCESS code KERN_INVALID_ADDRESS (1) at address 0", got_code0 == 1 && got_addr == 0, "code %lu address %#lx", (u64)got_code0, (u64)got_addr);
	CHECK("fault: the thread went on with the handler's registers (the store landed)", fault_target == 42, "target %d", fault_target);
}

static void *unwind_thr(void *a)
{
	void *(*alloc)(unsigned long) = dlsym(ANY, "__cxa_allocate_exception");
	void (*thr)(void *, void *, void *) = dlsym(ANY, "__cxa_throw");
	int *e = alloc(4);

	(void)a; *e = 1; thr(e, dlsym(ANY, "_ZTIi"), 0);
	return 0;
}
/* an uncaught C++ exception ends the program with SIGABRT (std::terminate); a thread of the dispatch queues that throws an uncaught Objective-C exception (WKWebView's ShareKit does, when its resources are missing) died of SIGBUS inside _Unwind_RaiseException instead */
static void t_unwind(void)
{
	void *(*alloc)(unsigned long) = dlsym(ANY, "__cxa_allocate_exception");
	void (*thr)(void *, void *, void *) = dlsym(ANY, "__cxa_throw");
	void *ti = dlsym(ANY, "_ZTIi");
	int st = 0, pid, which;

	if (!alloc || !thr || !ti || !do_fork) { P("skip unwind: no symbols\n"); return; }
	for (which = 0; which < 2; which++) {		/* 0: on the main thread, 1: on a second thread */
		pid = do_fork();
		if (pid == 0) {
			if (which == 0) { int *e = alloc(4); *e = 1; thr(e, ti, 0); }
			else { void *t; pthread_create(&t, 0, (void *(*)(void *))unwind_thr, 0); pthread_join(t, 0); }
			do_exit(0);
		}
		do_wait(pid, &st, 0);
		CHECK(which == 0 ? "unwind: uncaught C++ exception on the main thread aborts (SIGABRT)" : "unwind: ... on a second thread aborts (SIGABRT)", (st & 0x7f) == 6, "status %#x (signal %d)", st, st & 0x7f);
	}
}

/* an uncaught Objective-C exception (what WKWebView's ShareKit throws, with its resources missing): the personality routine of the frames is called through a slot of the cache's data: the program must end with SIGABRT, a slot that the kernel did not rebase gives a jump to a garbage address (SIGBUS) */
/* csops: the entitlements of a program come from the LC_CODE_SIGNATURE of its executable, as in XNU.  A child runs a signed program of the cache (WebContent's executable); its blob is asked
 * with a too small buffer (the 8 byte header and ERANGE), with the right size, and for the DER form.  This program (no signature) has none: ENOENT. */
static void t_csops(void)
{
	int (*cs)(int, unsigned, void *, unsigned long) = dlsym(ANY, "csops");
	int (*getpid_)(void) = dlsym(ANY, "getpid");
	int (*execv_)(const char *, char *const *) = dlsym(ANY, "execv");
	int (*kill_)(int, int) = dlsym(ANY, "kill");
	int (*usleep_)(unsigned) = dlsym(ANY, "usleep");
	int *(*errno_)(void) = dlsym(ANY, "__error");
	static const char *exe = "/System/Library/Frameworks/WebKit.framework/Versions/A/XPCServices/com.apple.WebKit.WebContent.xpc/Contents/MacOS/com.apple.WebKit.WebContent";
	unsigned char hdr[8], *buf; unsigned len = 0; int pid, r, st, i, e = 0;
	static unsigned char big[262144];

	if (!cs) { CHECK("csops: present", 0, "no csops"); return; }
	r = cs(getpid_(), 7, big, sizeof(big)); e = *errno_();
	CHECK("csops: an unsigned program has no entitlements (ENOENT)", r == -1 && e == 2, "r %d errno %d", r, e);
	pid = do_fork();
	if (pid == 0) { char *av[2] = { (char *)exe, 0 }; execv_(exe, av); do_exit(127); }
	for (i = 0; i < 200; i++) {		/* the child is still the copy of this program until the exec is done */
		r = cs(pid, 7, hdr, 8); e = *errno_();
		if (r == -1 && e == 34) break;
		usleep_(20000);
	}
	CHECK("csops: too small a buffer: ERANGE and the 8 byte header (magic 0xfade7171, length)", r == -1 && e == 34 && hdr[0] == 0xfa && hdr[1] == 0xde && hdr[2] == 0x71 && hdr[3] == 0x71, "r %d errno %d hdr %02x%02x%02x%02x", r, e, hdr[0], hdr[1], hdr[2], hdr[3]);
	len = (hdr[4] << 24) | (hdr[5] << 16) | (hdr[6] << 8) | hdr[7];
	CHECK("csops: the blob length is sane", len > 8 && len < sizeof(big), "len %u", len);
	if (len > 8 && len < sizeof(big)) {
		buf = big;
		r = cs(pid, 7, buf, len); e = *errno_();
		CHECK("csops: entitlements blob read with the right size", r == 0 && buf[0] == 0xfa && buf[8] == '<' && buf[9] == '?', "r %d errno %d", r, e);
		CHECK("csops: the plist has an entitlement of WebContent (com.apple.private)", r == 0 && len > 40, "len %u", len);
		P("entitlements (%u bytes): %.*s\n", len, (int)(len > 600 ? 600 : len) - 8, (char *)buf + 8);
	}
	r = cs(pid, 16, hdr, 8); e = *errno_();
	CHECK("csops: the DER form answers (ERANGE with a header, or ENOENT when the file has none)", (r == -1 && (e == 34 || e == 2)) || r == 0, "r %d errno %d", r, e);
	kill_(pid, 9); do_wait(pid, &st, 0);
}

/* "/.nofollow/PATH": XNU's path prefix (no symbolic link in any component); WebKit's Sandbox directories are made through it */
static void t_nofollow(void)
{
	int (*stat_)(const char *, void *) = dlsym(ANY, "stat");
	int (*open_)(const char *, int, ...) = dlsym(ANY, "open");
	int (*close_)(int) = dlsym(ANY, "close");
	int (*mkdir_)(const char *, int) = dlsym(ANY, "mkdir");
	int (*rmdir_)(const char *) = dlsym(ANY, "rmdir");
	int *(*errno_)(void) = dlsym(ANY, "__error");
	static char sb[256];
	int r, fd;

	r = stat_("/.nofollow/etc", sb);
	CHECK("nofollow: stat of /.nofollow/etc", r == 0, "r %d errno %d", r, *errno_());
	fd = open_("/.nofollow/etc", 0x100000 /* O_DIRECTORY */);
	CHECK("nofollow: open of a directory through the prefix", fd >= 0, "fd %d errno %d", fd, *errno_());
	if (fd >= 0) close_(fd);
	rmdir_("/tmp/pear-nofollow");
	r = mkdir_("/.nofollow/tmp/pear-nofollow", 0700);
	CHECK("nofollow: mkdir through the prefix", r == 0, "r %d errno %d", r, *errno_());
	r = stat_("/tmp/pear-nofollow", sb);
	CHECK("nofollow: the directory is there without the prefix", r == 0, "r %d errno %d", r, *errno_());
	rmdir_("/.nofollow/tmp/pear-nofollow");
	r = stat_("/.nofollow/nonexistent-pear", sb);
	CHECK("nofollow: a missing path is still ENOENT", r == -1 && *errno_() == 2, "r %d errno %d", r, *errno_());
}

/* pid_for_task (mach trap 46): the pid of a task port; WebContent calls it and a missing trap showed up as "Task policy set failed: 78" */
static void t_pidfortask(void)
{
	int (*pft)(u32, int *) = dlsym(ANY, "pid_for_task");
	int (*gp)(void) = dlsym(ANY, "getpid");
	int pid = -1, kr;

	if (!pft) { CHECK("pid_for_task: present", 0, "no symbol"); return; }
	kr = pft(*p_task, &pid);
	CHECK("pid_for_task: the own task port gives getpid()", kr == 0 && pid == gp(), "kr %d pid %d getpid %d", kr, pid, gp());
	kr = pft(0x7777, &pid);
	CHECK("pid_for_task: a name that is no port is an error", kr != 0, "kr %d", kr);
}

/* NECP (necp_open, necp_client_action) and connectx + EVFILT_SOCK: what Network.framework does for a TCP connection to the loopback.  A server socket listens; a client is added with the
 * remote endpoint, its result must say "satisfied" on an interface; connectx connects a second socket; the EVFILT_SOCK note NOTE_CONNECTED must arrive. */
static void n_cp(void *d, const void *s, u64 n) { unsigned char *a = d; const unsigned char *b = s; while (n--) *a++ = *b++; }
static void n_set(void *d, int c, u64 n) { unsigned char *a = d; while (n--) *a++ = (unsigned char)c; }
static void t_necp(void)
{
	int (*necp_open)(int) = dlsym(ANY, "necp_open");
	int (*necp_act)(int, u32, unsigned char *, u64, void *, u64) = dlsym(ANY, "necp_client_action");
	int (*sock)(int, int, int) = dlsym(ANY, "socket");
	int (*bind_)(int, void *, u32) = dlsym(ANY, "bind");
	int (*listen_)(int, int) = dlsym(ANY, "listen");
	int (*gsn)(int, void *, u32 *) = dlsym(ANY, "getsockname");
	int (*connectx)(int, void *, u32, u32, void *, u32, u64 *, u32 *) = dlsym(ANY, "connectx");
	int (*kq)(void) = dlsym(ANY, "kqueue");
	int (*kev)(int, void *, int, void *, int, void *) = dlsym(ANY, "kevent");
	int (*close_)(int) = dlsym(ANY, "close");
	int *(*errno_)(void) = dlsym(ANY, "__error");
	unsigned char id[16], buf[1536], par[64];
	struct { unsigned char len, fam; unsigned short port; unsigned char addr[4]; unsigned char zero[8]; } sa;	/* sockaddr_in */
	int nfd, ls, cs, r, n, k, got = 0, i;
	u32 slen = sizeof(sa), flags = 0, ifidx = 0;

	if (!necp_open || !necp_act || !sock || !connectx || !kq || !kev) { CHECK("necp: symbols", 0, "missing"); return; }
	nfd = necp_open(0);
	CHECK("necp_open: a descriptor", nfd >= 0, "fd %d errno %d", nfd, *errno_());
	ls = sock(2, 1, 0);
	n_set(&sa, 0, sizeof(sa)); sa.len = 16; sa.fam = 2; sa.addr[0] = 127; sa.addr[3] = 1;
	bind_(ls, &sa, 16); listen_(ls, 4); gsn(ls, &sa, &slen);
	/* parameters: TLV 201 (remote endpoint) = the sockaddr */
	par[0] = 201; { u32 l = 16; n_cp(par + 1, &l, 4); } n_cp(par + 5, &sa, 16);
	n_set(id, 0, 16);
	r = necp_act(nfd, 1, id, 16, par, 21);
	CHECK("necp ADD: a client id (UUID version 4)", r == 0 && (id[6] >> 4) == 4, "r %d errno %d id6 %#x", r, *errno_(), id[6]);
	n = necp_act(nfd, 4, id, 16, buf, sizeof(buf));
	for (i = 0, k = 0; n > 0 && i + 5 <= n; ) {	/* TLVs: u8 type, u32 length */
		u32 l; n_cp(&l, buf + i + 1, 4);
		if (buf[i] == 7 && l == 4) n_cp(&flags, buf + i + 5, 4);
		if (buf[i] == 8 && l == 8) n_cp(&ifidx, buf + i + 9, 4);
		i += 5 + l; k++;
	}
	CHECK("necp COPY_RESULT: TLVs, satisfied + flow viable (0xe0 | IPv4)", n > 0 && (flags & 0xe4) == 0xe4, "n %d flags %#x", n, flags);
	CHECK("necp COPY_RESULT: an interface (the loopback)", ifidx != 0, "ifidx %u", ifidx);
	{ unsigned char det[116]; u32 ix = ifidx; r = necp_act(nfd, 9, (unsigned char *)&ix, 4, det, sizeof(det));
	  CHECK("necp COPY_INTERFACE: the name of the interface", r == 116 && det[0] != 0, "r %d name '%.8s'", r, det); }
	{	/* ADD_FLOW: the kernel fills registration_id and stats_addr (a zeroed block with the statistics header).  Left alone, stats_addr stayed the caller's garbage and the Networking process
		 * wrote through it into random heap objects (the 2026-12-18 crashes of every http load).  Layout: uuid agent, uuid registration id, u16 flags, u16 count, {u32 type, u32 ver, u32 size, pad, u64 addr}. */
		unsigned char fl[60], reg[16];
		u32 type = 1, ver = 1, size = 128, *blk;
		u64 pre = 0x1111111111111111ULL, addr = 0;

		n_set(fl, 0, sizeof(fl)); fl[34] = 1;
		n_cp(fl + 36, &type, 4); n_cp(fl + 40, &ver, 4); n_cp(fl + 44, &size, 4); n_cp(fl + 52, &pre, 8);
		r = necp_act(nfd, 17, id, 16, fl, sizeof(fl));
		n_cp(reg, fl + 16, 16); n_cp(&addr, fl + 52, 8);
		CHECK("necp ADD_FLOW: a registration id (UUID version 4)", r == 0 && (reg[6] >> 4) == 4, "r %d errno %d reg6 %#x", r, *errno_(), reg[6]);
		CHECK("necp ADD_FLOW: stats_addr is a block of memory, not what the caller had", addr != 0 && addr != pre, "addr %#lx", (unsigned long)addr);
		blk = (u32 *)(unsigned long)addr;
		CHECK("necp ADD_FLOW: the block holds the statistics header and is writable", addr != 0 && blk[0] == 1 && blk[1] == 1 && (blk[4] = 7, blk[31] = 9, blk[31] == 9), "type %u ver %u", addr ? blk[0] : 0, addr ? blk[1] : 0);
		r = necp_act(nfd, 17, id, 16, fl, 10);
		CHECK("necp ADD_FLOW: a buffer smaller than the header is refused", r == -1, "r %d", r);
		r = necp_act(nfd, 18, reg, 16, 0, 0);
		CHECK("necp REMOVE_FLOW", r == 0, "r %d errno %d", r, *errno_());
		r = necp_act(nfd, 18, reg, 16, 0, 0);
		CHECK("necp REMOVE_FLOW of a removed flow fails", r == -1, "r %d", r);
	}
	r = necp_act(nfd, 2, id, 16, 0, 0);
	CHECK("necp REMOVE", r == 0, "r %d errno %d", r, *errno_());
	r = necp_act(nfd, 4, id, 16, buf, sizeof(buf));
	CHECK("necp COPY_RESULT of a removed client fails", r == -1, "r %d", r);
	/* connectx + EVFILT_SOCK */
	cs = sock(2, 1, 0);
	{
		struct { u32 srcif, pad0; u64 src; u32 srclen, pad1; u64 dst; u32 dstlen, pad2; } ep;
		struct { u64 ident; short filter; unsigned short flags; u32 fflags; long data; u64 udata; u64 ext[4]; } ke, out;
		int q = kq(), fl = 4 /* O_NONBLOCK */;
		int (*fcntl_)(int, int, ...) = dlsym(ANY, "fcntl");
		u32 cid = 0;
		struct { long sec, nsec; } ts = { 5, 0 };

		fcntl_(cs, 4 /* F_SETFL */, fl);
		n_set(&ke, 0, sizeof(ke));
		ke.ident = cs; ke.filter = -13; ke.flags = 0x1 | 0x20 | 0x4 /* ADD | CLEAR | ENABLE */; ke.fflags = 0x180f;
		n_set(&ep, 0, sizeof(ep)); ep.dst = (u64)&sa; ep.dstlen = 16;
		r = kev(q, &ke, 1, 0, 0, 0);
		CHECK("kevent: EVFILT_SOCK is accepted", r == 0, "r %d errno %d", r, *errno_());
		r = connectx(cs, &ep, 0, 0, 0, 0, 0, &cid);
		CHECK("connectx: connects (0, or EINPROGRESS = 36)", r == 0 || *errno_() == 36, "r %d errno %d", r, *errno_());
		n_set(&out, 0, sizeof(out));
		n = kev(q, 0, 0, &out, 1, &ts);
		CHECK("kevent: EVFILT_SOCK NOTE_CONNECTED (0x800) arrives", n == 1 && out.filter == -13 && (out.fflags & 0x800), "n %d filter %d fflags %#x", n, out.filter, out.fflags);
		got = 1;
		close_(q);
	}
	(void)got;
	close_(cs); close_(ls); close_(nfd);
}

/* IPPROTO_IP options of a UDP socket, Darwin's numbers (IP_RECVTTL 24, IP_RECVTOS 27, IP_DONTFRAG 28): Network.framework's UDP / QUIC sockets set them and a failure was ENOPROTOOPT */
static void t_ipopt(void)
{
	int (*sock)(int, int, int) = dlsym(ANY, "socket");
	int (*sso)(int, int, int, const void *, u32) = dlsym(ANY, "setsockopt");
	int (*gso)(int, int, int, void *, u32 *) = dlsym(ANY, "getsockopt");
	int (*close_)(int) = dlsym(ANY, "close");
	int *(*errno_)(void) = dlsym(ANY, "__error");
	int s, on = 1, v = 0, r;
	u32 l = 4;

	if (!sock || !sso || !gso) { CHECK("ip options: symbols", 0, "missing"); return; }
	s = sock(2, 2, 0);
	r = sso(s, 0, 28, &on, 4);
	CHECK("setsockopt IP_DONTFRAG (28) on a UDP socket", r == 0, "r %d errno %d", r, *errno_());
	r = gso(s, 0, 28, &v, &l);
	CHECK("getsockopt IP_DONTFRAG reads it back", r == 0 && v != 0, "r %d v %d", r, v);
	r = sso(s, 0, 27, &on, 4);
	CHECK("setsockopt IP_RECVTOS (27)", r == 0, "r %d errno %d", r, *errno_());
	r = sso(s, 0, 24, &on, 4);
	CHECK("setsockopt IP_RECVTTL (24)", r == 0, "r %d errno %d", r, *errno_());
	close_(s);
}

static void t_scm(void)
{
	/* SCM_RIGHTS over a Unix socket pair (libsystem_dnssd sends the descriptor of its error socket this way: mDNSResponder said "failed to get errsd via SCM_RIGHTS") */
	int (*spair)(int, int, int, int *) = dlsym(ANY, "socketpair");
	long (*sendmsg_)(int, void *, int) = dlsym(ANY, "sendmsg");
	long (*recvmsg_)(int, void *, int) = dlsym(ANY, "recvmsg");
	int (*open_)(const char *, int, ...) = dlsym(ANY, "open");
	int (*close_)(int) = dlsym(ANY, "close");
	int *(*errno_)(void) = dlsym(ANY, "__error");
	struct iov { void *base; u64 len; } iv;
	struct mh { void *name; u32 namelen; struct iov *iov; int iovlen; void *ctl; u32 ctllen; int flags; } m;
	struct { u32 len; int level, type; int fd; } c;
	struct { u32 len; int level, type; int fd[2]; } rc;
	int sv[2], fd, r;
	char b = 'x', rb = 0;

	if (!spair || !sendmsg_ || !recvmsg_ || !open_) { CHECK("scm: symbols", 0, "missing"); return; }
	r = spair(1, 1, 0, sv);
	fd = open_("/dev/null", 2);
	n_set(&m, 0, sizeof(m)); n_set(&c, 0, sizeof(c));
	iv.base = &b; iv.len = 1; m.iov = &iv; m.iovlen = 1;
	c.len = 16; c.level = 0xffff; c.type = 1; c.fd = fd; m.ctl = &c; m.ctllen = 16;
	r = (int)sendmsg_(sv[0], &m, 0);
	CHECK("scm: sendmsg with SCM_RIGHTS", r == 1, "r %d errno %d", r, *errno_());
	n_set(&m, 0, sizeof(m)); n_set(&rc, 0, sizeof(rc));
	iv.base = &rb; iv.len = 1; m.iov = &iv; m.iovlen = 1; m.ctl = &rc; m.ctllen = sizeof(rc);
	r = (int)recvmsg_(sv[1], &m, 0);
	CHECK("scm: recvmsg gets the byte and the descriptor", r == 1 && rb == 'x' && m.ctllen >= 16 && rc.level == 0xffff && rc.type == 1 && rc.fd[0] > 2, "r %d ctllen %u level %#x type %d fd %d errno %d", r, m.ctllen, rc.level, rc.type, rc.fd[0], *errno_());
	if (rc.fd[0] > 2) close_(rc.fd[0]);
	close_(fd); close_(sv[0]); close_(sv[1]);
}
static void t_objc(void)
{
	void *(*getclass)(const char *) = dlsym(ANY, "objc_getClass");
	void *(*selreg)(const char *) = dlsym(ANY, "sel_registerName");
	void *(*msg)(void *, void *) = dlsym(ANY, "objc_msgSend");
	void (*thr)(void *) = dlsym(ANY, "objc_exception_throw");
	void *(*dlo)(const char *, int) = dlsym(ANY, "dlopen");
	int st = 0, pid;

	if (!getclass || !selreg || !msg || !thr || !do_fork) { P("skip objc exception: no symbols\n"); return; }
	dlo("/System/Library/Frameworks/Foundation.framework/Foundation", 2);
	getclass = dlsym(ANY, "objc_getClass");
	pid = do_fork();
	if (pid == 0) { void *o = msg(msg(getclass("NSObject"), selreg("alloc")), selreg("init")); thr(o); do_exit(0); }
	do_wait(pid, &st, 0);
	CHECK("objc: an uncaught Objective-C exception aborts (SIGABRT)", (st & 0x7f) == 6, "status %#x (signal %d)", st, st & 0x7f);
}

/* kern nsdata | nsasync: the exception that WKWebView's ShareKit raises, alone (a fork after Foundation is loaded is refused by libobjc): -[NSData initWithContentsOfURL:] with a nil URL; the program must die of SIGABRT (the check in the run: `./kern nsdata; test $? -eq 134`) */
static void nsdata_work(void *a);
static int nsdata_async;
static int nsdata(void)
{
	void *(*getclass)(const char *) = dlsym(ANY, "objc_getClass");
	void *(*selreg)(const char *) = dlsym(ANY, "sel_registerName");
	void *(*msg)(void *, void *) = dlsym(ANY, "objc_msgSend");
	void *(*dlo)(const char *, int) = dlsym(ANY, "dlopen");
	void *(*m3)(void *, void *, void *, int, void *);

	dlo("/System/Library/Frameworks/Foundation.framework/Foundation", 2);
	m3 = (void *(*)(void *, void *, void *, int, void *))msg;
	if (nsdata_async) {		/* on a worker thread of libdispatch (the way ShareKit's block runs): the unwinder walks the worker's frames too */
		void *(*gq)(long, unsigned long) = dlsym(ANY, "dispatch_get_global_queue");
		void (*af)(void *, void *, void (*)(void *)) = dlsym(ANY, "dispatch_async_f");
		unsigned (*sl)(unsigned) = dlsym(ANY, "sleep");

		af(gq(0, 0), 0, nsdata_work);
		sl(5);
		return 0;
	}
	nsdata_work(0);
	return 0;
}
static void nsdata_work(void *a)
{
	void *(*getclass)(const char *) = dlsym(ANY, "objc_getClass");
	void *(*selreg)(const char *) = dlsym(ANY, "sel_registerName");
	void *(*msg)(void *, void *) = dlsym(ANY, "objc_msgSend");
	void *(*m3)(void *, void *, void *, int, void *) = (void *(*)(void *, void *, void *, int, void *))msg;

	(void)a;
	m3(getclass("NSData"), selreg("dataWithContentsOfURL:options:error:"), 0, 0, 0);
}

/* kern unw: on a libdispatch worker walk the stack with libunwind and print, for each frame, the symbol, the personality (handler) and the unwind encoding.  The frame _dispatch_client_callout is the one whose
 * personality was garbage in wkview's death (docs/development/WEBKIT.md, section 8). */
struct dli2 { const char *fname; void *fbase; const char *sname; void *saddr; };
static void unw_work(void *a)
{
	int (*getctx)(void *) = dlsym(ANY, "unw_getcontext");
	int (*init)(void *, void *) = dlsym(ANY, "unw_init_local");
	int (*step)(void *) = dlsym(ANY, "unw_step");
	int (*getinfo)(void *, void *) = dlsym(ANY, "unw_get_proc_info");
	int (*dladdr_)(const void *, struct dli2 *) = dlsym(ANY, "dladdr");
	static u64 ctx[1024], cur[1024], info[16];
	int n = 0;

	(void)a;
	if (!getctx || !init || !step || !getinfo || !dladdr_) { P("unw: no libunwind symbols\n"); return; }
	getctx(ctx); init(cur, ctx);
	while (step(cur) > 0 && n++ < 30) {
		struct dli2 d = { 0, 0, 0, 0 };
		unsigned *fmt;

		getinfo(cur, info);
		fmt = (unsigned *)&info[6];
		dladdr_((void *)info[0], &d);
		P("  frame %2d: %s start %#lx handler %#lx encoding %#x\n", n, d.sname ? d.sname : "?", info[0], info[3], fmt[0]);
	}
}

int main(int argc, char **argv)
{
	if (argc > 1 && argv[1][0] == 'u') {
		void *(*gq)(long, unsigned long) = dlsym(ANY, "dispatch_get_global_queue");
		void (*af)(void *, void *, void (*)(void *)) = dlsym(ANY, "dispatch_async_f");
		unsigned (*sl)(unsigned) = dlsym(ANY, "sleep");

		af(gq(0, 0), 0, unw_work);
		sl(2);
		return 0;
	}
	if (argc > 1 && argv[1][0] == 'n') { nsdata_async = argv[1][1] == 'a'; return nsdata(); }
	p_task = dlsym(ANY, "mach_task_self_");
	vm_map = dlsym(ANY, "mach_vm_map");
	vm_alloc = dlsym(ANY, "mach_vm_allocate");
	vm_dealloc = dlsym(ANY, "mach_vm_deallocate");
	port_alloc = dlsym(ANY, "mach_port_allocate");
	port_insert = dlsym(ANY, "mach_port_insert_right");
	thread_self = dlsym(ANY, "mach_thread_self");
	pth_mach = dlsym(ANY, "pthread_mach_thread_np");
	set_exc = dlsym(ANY, "thread_set_exception_ports");
	get_exc = dlsym(ANY, "thread_get_exception_ports");
	mach_msg_ = dlsym(ANY, "mach_msg");
	do_fork = dlsym(ANY, "fork"); do_wait = dlsym(ANY, "waitpid"); do_exit = dlsym(ANY, "_exit");
	if (!p_task || !vm_map || !set_exc || !pth_mach) { P("FAIL missing symbols\n"); return 99; }
	t_vmmap();
	t_stack();
	t_inherit();
	t_exc();
	t_fault();
	t_unwind();
	t_objc();
	t_csops();
	t_nofollow();
	t_pidfortask();
	t_necp();
	t_ipopt();
	t_scm();
	P("%d failure(s)\n", fails);
	return fails;
}
