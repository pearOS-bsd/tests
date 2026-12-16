/* SPDX-License-Identifier: BSD-2-Clause */
/* dl ARG...: dlopen each path and print the result and dlerror (does dyld take images of the cache that have no file on disk?); an argument 0xADDRESS prints the image and the symbol it is in (dladdr) */
extern int printf(const char *, ...);
extern void *dlopen(const char *, int);
extern char *dlerror(void);
extern int fflush(void *);
extern unsigned long strtoul(const char *, char **, int);
struct dli { const char *fname; void *fbase; const char *sname; void *saddr; };
extern int dladdr(const void *, struct dli *);
extern void *__stdoutp;
int main(int argc, char **argv)
{
	int i;

	for (i = 1; i < argc; i++) {
		if (argv[i][0] == '0' && argv[i][1] == 'x') {		/* an address: the image and the symbol it is in */
			struct dli d = { 0, 0, 0, 0 };
			unsigned long a = strtoul(argv[i], 0, 16);

			if (dladdr((void *)a, &d)) printf("%s: %s + %#lx, %s + %#lx\n", argv[i], d.fname, a - (unsigned long)d.fbase, d.sname ? d.sname : "?", d.saddr ? a - (unsigned long)d.saddr : 0);
			else printf("%s: no image\n", argv[i]);
			{ const unsigned char *b = (const unsigned char *)a; int k; printf("  bytes at -16:"); for (k = -16; k < 24; k++) printf("%s%02x", k == 0 ? " | " : " ", b[k]); printf("\n"); }
			fflush(__stdoutp);
			continue;
		}
		void *h = dlopen(argv[i], 2);

		printf("%s: %p %s\n", argv[i], h, h ? "" : dlerror());
		fflush(__stdoutp);
	}
	return 0;
}
