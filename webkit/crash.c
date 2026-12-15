/* SPDX-License-Identifier: BSD-2-Clause */
/* FreeBSD program: crash PROGRAM [ARGS]: runs a Mach-O program under ptrace and, when it takes a fatal signal, prints the registers and every stack word equal to the value of rax
 * with the 8 words before it (for libunwind's unw_proc_info_t: start_ip, end_ip, lsda, handler ...), then the program is killed.  cc -o crash crash.c */
#include <sys/types.h>
#include <sys/ptrace.h>
#include <sys/wait.h>
#include <machine/reg.h>
#include <signal.h>
#include <stdio.h>
#include <stdint.h>
#include <unistd.h>
#include <stdlib.h>

static const uint64_t rg[][2] = { { 0x7ff840000000ULL, 0x3520000 }, { 0x7ff843520000ULL, 0xde8000 }, { 0x7ff940000000ULL, 0x331c000 }, { 0x7ff94331c000ULL, 0x1520000 },
    { 0x7ffa40000000ULL, 0x2af8000 }, { 0x7ffa42af8000ULL, 0x1714000 }, { 0x7ffb40000000ULL, 0x2c88000 }, { 0x7ffb42c88000ULL, 0x1e28000 }, { 0x7ffc40000000ULL, 0x26f8000 },
    { 0x7ffc426f8000ULL, 0x1788000 }, { 0x7ffd40000000ULL, 0x1f90000 }, { 0x7ffd41f90000ULL, 0x1f0c000 }, { 0x7ffe40000000ULL, 0x3514000 }, { 0x7ffe43514000ULL, 0x1ce0000 } };

int main(int argc, char **argv)
{
	uint64_t slide = strtoull(getenv("SLIDE") ? getenv("SLIDE") : "0", 0, 16);
	pid_t pid;
	int st;

	if (argc < 2) return 2;
	if ((pid = fork()) == 0) { ptrace(PT_TRACE_ME, 0, 0, 0); execv(argv[1], argv + 1); _exit(127); }
	waitpid(pid, &st, 0);
	for (;;) {
		int sig = 0;

		ptrace(PT_CONTINUE, pid, (caddr_t)1, sig);
		if (waitpid(pid, &st, 0) < 0 || WIFEXITED(st) || WIFSIGNALED(st)) break;
		sig = WSTOPSIG(st);
		if (sig == SIGBUS || sig == SIGSEGV || sig == SIGILL || sig == SIGTRAP) {
			struct reg r;
			static uint64_t buf[8192];
			struct ptrace_io_desc io;
			uint64_t base, k;

			ptrace(PT_GETREGS, pid, (caddr_t)&r, 0);
			printf("signal %d rip %#lx rsp %#lx rax %#lx rbx %#lx rcx %#lx rdx %#lx rbp %#lx r14 %#lx\n", sig, (u_long)r.r_rip, (u_long)r.r_rsp, (u_long)r.r_rax, (u_long)r.r_rbx, (u_long)r.r_rcx, (u_long)r.r_rdx, (u_long)r.r_rbp, (u_long)r.r_r14);
			{	/* the code before rip */
				unsigned char code[96]; struct ptrace_io_desc c = { .piod_op = PIOD_READ_D, .piod_offs = (void *)(r.r_rip - 80), .piod_addr = code, .piod_len = 96 }; int q;

				if (ptrace(PT_IO, pid, (caddr_t)&c, 0) == 0) { printf("code before rip:"); for (q = 0; q < 96; q++) printf("%s%02x", q == 80 ? " | " : " ", code[q]); printf("\n"); }
			}
			base = r.r_rsp;
			io = (struct ptrace_io_desc){ .piod_op = PIOD_READ_D, .piod_offs = (void *)base, .piod_addr = buf, .piod_len = sizeof(buf) };
			if (ptrace(PT_IO, pid, (caddr_t)&io, 0) == 0)
				for (k = 0; k < io.piod_len / 8; k++)
					if (buf[k] == r.r_rax && k >= 8) {
						int j;

						printf("rax value at %#lx; words before it:", (u_long)(base + k * 8));
						for (j = 8; j >= 1; j--) printf(" %#lx", (u_long)buf[k - j]);
						printf(" | after:");
						for (j = 1; j <= 7 && k + j < io.piod_len / 8; j++) printf(" %#lx", (u_long)buf[k + j]);
						printf("\n");
					}
			{	/* where is the value of rax in the cache's data (SLIDE: the slide of the cache in hex, env)? */
				static uint64_t cb[1 << 17]; size_t q;

				for (q = 0; q < sizeof(rg) / sizeof(rg[0]); q++) {
					uint64_t a;

					for (a = rg[q][0] + slide; a < rg[q][0] + slide + rg[q][1]; a += sizeof(cb)) {
						struct ptrace_io_desc cio = { .piod_op = PIOD_READ_D, .piod_offs = (void *)a, .piod_addr = cb, .piod_len = sizeof(cb) };
						size_t z;

						if (ptrace(PT_IO, pid, (caddr_t)&cio, 0) != 0) continue;
						for (z = 0; z < cio.piod_len / 8; z++)
							if (cb[z] == r.r_rax) printf("rax value in the cache data at %#lx\n", (u_long)(a + z * 8));
					}
				}
			}
			ptrace(PT_KILL, pid, 0, 0);
			break;
		}
	}
	return 0;
}
