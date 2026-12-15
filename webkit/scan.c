/* SPDX-License-Identifier: BSD-2-Clause */
/* FreeBSD program (not Mach-O): scan PID SLIDE [VALUE] (the slide of the cache: the start of its first mapping in procstat -v minus 0x7ff800000000; hex): reads the writable mappings of the shared cache in the process PID (ptrace) and lists the words that still have the chain bits of
 * slide info version 2 (bits 40-55 set, a cache offset in the low 40 bits) or, with a value, the words equal to it.  For finding what the kernel did not rebase.
 *   cc -o scan scan.c */
#include <sys/types.h>
#include <sys/ptrace.h>
#include <sys/wait.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>

static const uint64_t rg[][2] = { { 0x7ff840000000ULL, 0x3520000 }, { 0x7ff843520000ULL, 0xde8000 }, { 0x7ff940000000ULL, 0x331c000 }, { 0x7ff94331c000ULL, 0x1520000 },
    { 0x7ffa40000000ULL, 0x2af8000 }, { 0x7ffa42af8000ULL, 0x1714000 }, { 0x7ffb40000000ULL, 0x2c88000 }, { 0x7ffb42c88000ULL, 0x1e28000 }, { 0x7ffc40000000ULL, 0x26f8000 },
    { 0x7ffc426f8000ULL, 0x1788000 }, { 0x7ffd40000000ULL, 0x1f90000 }, { 0x7ffd41f90000ULL, 0x1f0c000 }, { 0x7ffe40000000ULL, 0x3514000 }, { 0x7ffe43514000ULL, 0x1ce0000 } };

int main(int argc, char **argv)
{
	pid_t pid = argc > 1 ? atoi(argv[1]) : 0;
	uint64_t slide = argc > 2 ? strtoull(argv[2], 0, 16) : 0, want = argc > 3 ? strtoull(argv[3], 0, 16) : 0, nmatch = 0, nwords = 0;
	static uint64_t buf[1 << 17];
	size_t r;

	if (pid == 0 || ptrace(PT_ATTACH, pid, 0, 0) != 0) { perror("attach"); return 1; }
	waitpid(pid, 0, 0);
	for (r = 0; r < sizeof(rg) / sizeof(rg[0]); r++) {
		uint64_t a;

		for (a = rg[r][0] + slide; a < rg[r][0] + slide + rg[r][1]; a += sizeof(buf)) {
			struct ptrace_io_desc io = { .piod_op = PIOD_READ_D, .piod_offs = (void *)a, .piod_addr = buf, .piod_len = sizeof(buf) };
			size_t k, n;

			if (ptrace(PT_IO, pid, (caddr_t)&io, 0) != 0) continue;
			n = io.piod_len / 8;
			for (k = 0; k < n; k++) {
				uint64_t v = buf[k];

				nwords++;
				if (want ? v == want : ((v >> 56) == 0 && ((v >> 40) & 0xffff) != 0 && (v & 0xffffffffffULL) != 0 && (v & 0xffffffffffULL) < 0x30000000ULL && ((v >> 40) & 0xffff) < 0x400))
					if (nmatch++ < 40) printf("%#llx: %#llx\n", (unsigned long long)(a + k * 8), (unsigned long long)v);
			}
		}
	}
	printf("%llu words, %llu matches\n", (unsigned long long)nwords, (unsigned long long)nmatch);
	ptrace(PT_DETACH, pid, (caddr_t)1, 0);
	return 0;
}
