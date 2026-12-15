/* SPDX-License-Identifier: BSD-2-Clause */
/* getaddrinfo as a Mac program calls it (libSystem, no header): gai NAME [NAME...] prints the addresses of each name; exit status = the number of names that did not resolve.
 * Where the answer comes from (mDNSResponder, /etc/hosts, DNS) is the system's business: the same program runs on a Mac. */
extern int printf(const char *, ...); extern int fflush(void *); extern void *__stdoutp; extern void *dlsym(void *, const char *);
struct ai { int flags, family, socktype, protocol; unsigned addrlen; char *canon; unsigned char *addr; struct ai *next; };
int main(int argc, char **argv)
{
	int (*gai)(const char *, const char *, const void *, struct ai **) = dlsym((void *)-2, "getaddrinfo");
	const char *(*gs)(int) = dlsym((void *)-2, "gai_strerror");
	int i, bad = 0;

	if (!gai) { printf("no getaddrinfo\n"); return 99; }
	for (i = 1; i < argc; i++) {
		struct ai hint = { 0, 0, 1 /* SOCK_STREAM */, 0, 0, 0, 0, 0 }, *r = 0, *p;
		int e = gai(argv[i], "8080", &hint, &r);

		if (e || !r) { printf("%s: error %d %s\n", argv[i], e, gs ? gs(e) : ""); bad++; continue; }
		for (p = r; p; p = p->next) {
			if (p->family == 2) printf("%s: inet %d.%d.%d.%d port %d\n", argv[i], p->addr[4], p->addr[5], p->addr[6], p->addr[7], p->addr[2] << 8 | p->addr[3]);
			else if (p->family == 30) printf("%s: inet6 last bytes %d %d (%u bytes)\n", argv[i], p->addr[22], p->addr[23], p->addrlen);
			else printf("%s: family %d\n", argv[i], p->family);
		}
	}
	fflush(__stdoutp);
	return bad;
}
