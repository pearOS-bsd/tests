/* SPDX-License-Identifier: BSD-2-Clause */
/* test only (DYLD_INSERT_LIBRARIES): sends mach_vm_map(OVERWRITE) down the trap path of darwinator and prints the service look-ups */
typedef unsigned long long u64;
extern int mach_vm_map(unsigned, u64 *, u64, u64, int, unsigned, u64, int, int, int, unsigned);
extern int printf(const char *, ...);
static int my_map(unsigned t, u64 *a, u64 sz, u64 mask, int flags, unsigned obj, u64 off, int copy, int cur, int max, unsigned inh)
{
	if (obj == 0 && (flags & 0x4000)) {
		int direct = mach_vm_map(t, a, sz, mask, flags, obj, off, copy, cur, max, inh);
		if (direct == 0) return 0;
		int r = mach_vm_map(t, a, sz, mask, flags, obj, off, copy, cur, 7, 1);
		printf("interpose: mach_vm_map flags %#x max %d -> %d, with max ALL -> %d\n", flags, max, direct, r);
		return r;
	}
	return mach_vm_map(t, a, sz, mask, flags, obj, off, copy, cur, max, inh);
}
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *n, *o; } ip = { (const void *)my_map, (const void *)mach_vm_map };
extern void *xpc_connection_create(const char *, void *);
extern void *xpc_connection_create_mach_service(const char *, void *, u64);
extern int bootstrap_look_up2(unsigned, const char *, unsigned *, int, u64);
extern int bootstrap_look_up3(unsigned, const char *, unsigned *, int, unsigned *, u64);
extern int fflush(void *); extern void *__stdoutp;
static void *my_cc(const char *n, void *q) { printf("LOOKUP xpc_connection_create %s\n", n ? n : "(anon)"); fflush(__stdoutp); return xpc_connection_create(n, q); }
static void *my_cm(const char *n, void *q, u64 f) { printf("LOOKUP xpc mach_service %s flags %llu\n", n, f); fflush(__stdoutp); return xpc_connection_create_mach_service(n, q, f); }
static int my_l2(unsigned b, const char *n, unsigned *p, int pid, u64 f) { int r = bootstrap_look_up2(b, n, p, pid, f); printf("LOOKUP bootstrap %s -> %d\n", n, r); fflush(__stdoutp); return r; }
static int my_l3(unsigned b, const char *n, unsigned *p, int pid, unsigned *u, u64 f) { int r = bootstrap_look_up3(b, n, p, pid, u, f); printf("LOOKUP bootstrap3 %s -> %d\n", n, r); fflush(__stdoutp); return r; }
#define IP(a, b) __attribute__((used, section("__DATA,__interpose"))) static struct { const void *n, *o; } ip_##b = { (const void *)a, (const void *)b };
IP(my_cc, xpc_connection_create) IP(my_cm, xpc_connection_create_mach_service) IP(my_l2, bootstrap_look_up2) IP(my_l3, bootstrap_look_up3)
